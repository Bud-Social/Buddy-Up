
from django.shortcuts import get_object_or_404
from django.conf import settings
from django.db import models as db_models
from django.utils import timezone
from django.utils.dateparse import parse_date, parse_datetime
from django.db.models import Prefetch, Q
from rest_framework import views, permissions, status, generics
from rest_framework.response import Response

from .models import (
    Profile, BuddyRelationship, FollowRelationship, BlockRelationship,
    AccountabilityPing, BuddySearchProfile, BuddyInterest,
    BuddyMeetup, BuddyMeetupRating, PingMessage, MAX_PING_REPLIES,
)
from .buddy_notifications import notify_buddy_request, notify_buddy_accepted, notify_follow
from .serializers import (
    ProfileSerializer, ProfileUpdateSerializer, OnboardingSerializer,
    PingMessageSerializer, BuddySearchProfileSerializer, optimize_profile_queryset,
)
from .meetup_serializers import (
    BuddyMeetupSerializer, BuddyMeetupCreateSerializer,
    BuddyMeetupRatingInputSerializer,
)
from common.pagination import CursorPagination, PageNumberPagination
from common.utils import absolute_media_url
from common.upload_security import inspect_upload
from common.age_gating import gate_mature_queryset, request_can_access_mature, can_view_content
from apps.moderation.teen_safety import gate_for_teen, is_teen
from apps.ai.client import ai_post
from apps.messaging.blocking import is_blocked_pair


class MyProfileView(generics.RetrieveUpdateAPIView):
    permission_classes = [permissions.IsAuthenticated]

    def get_object(self):
        return self.request.user.profile

    def get_serializer_class(self):
        if self.request.method in ('PUT', 'PATCH'):
            return ProfileUpdateSerializer
        return ProfileSerializer

    def retrieve(self, request, *args, **kwargs):
        instance = self.get_object()
        serializer = self.get_serializer(instance)
        data = dict(serializer.data)
        # A private preference: only the owner's own endpoint returns it.
        data['auto_routines_enabled'] = instance.auto_routines_enabled
        return Response({
            'success': True,
            'data': data,
            'message': 'OK',
            'errors': None,
            'pagination': None,
        })

    def partial_update(self, request, *args, **kwargs):
        instance = self.get_object()
        serializer = self.get_serializer(instance, data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        serializer.save()
        data = dict(ProfileSerializer(instance, context={'request': request}).data)
        data['auto_routines_enabled'] = instance.auto_routines_enabled
        return Response({
            'success': True,
            'data': data,
            'message': 'Profile updated',
            'errors': None,
            'pagination': None,
        })

class UserProfileView(generics.RetrieveAPIView):
    permission_classes = [permissions.AllowAny]
    lookup_field = 'username'
    lookup_url_kwarg = 'username'
    queryset = Profile.objects.all()

    def get_serializer_class(self):
        return ProfileSerializer

    def retrieve(self, request, *args, **kwargs):
        profile = get_object_or_404(
            optimize_profile_queryset(Profile.objects.all()),
            username=self.kwargs['username'],
        )

        blocked = BlockRelationship.objects.filter(
            (Q(blocker=profile) & Q(blocked=request.user.profile if request.user.is_authenticated else None)) |
            (Q(blocker=request.user.profile if request.user.is_authenticated else None) & Q(blocked=profile))
        ).exists() if request.user.is_authenticated else False

        if blocked:
            return Response({
                'success': False, 'data': None,
                'message': 'Profile not available.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_404_NOT_FOUND)

        if profile.privacy_level == 'private' and (
            not request.user.is_authenticated or
            not BuddyRelationship.objects.filter(
                (Q(from_user=request.user.profile, to_user=profile) |
                 Q(from_user=profile, to_user=request.user.profile)),
                status='confirmed'
            ).exists()
        ):
            # Full-shape locked payload: clients can render a locked card
            # without a parser branch — same field set, zeroed values.
            return Response({
                'success': True,
                'data': {
                    'user_id': str(profile.user_id),
                    'username': profile.username,
                    'display_name': profile.display_name,
                    'bio': '',
                    'avatar_url': profile.avatar_url,
                    'cover_url': '',
                    'pronouns': '',
                    'location_city': '',
                    'location_country': '',
                    'role': 'user',
                    'verification_status': profile.verification_status,
                    'privacy_level': 'private',
                    'streak_days': 0,
                    'artifact_balance': {},
                    'external_link': None,
                    'content_rating': 'general',
                    'workout_schedule': None,
                    'preferences': None,
                    'show_active_status': False,
                    'is_anonymous_posting': False,
                    'onboarding_completed': True,
                    'terms_accepted_at': None,
                    'marketing_consent': False,
                    'buddy_count': 0,
                    'following_count': 0,
                    'follower_count': 0,
                    'gym_count': 0,
                    'post_count': 0,
                    'is_buddy': False,
                    'is_following': False,
                    'buddy_status': None,
                    'is_blocked': False,
                    'creator_balance': {},
                    'creator_display_name': '',
                    'created_at': None,
                    'updated_at': None,
                },
                'message': 'This profile is private.',
                'errors': None,
                'pagination': None,
            })

        if profile != (request.user.profile if request.user.is_authenticated else None) and not can_view_content(request, profile):
            return Response({
                'success': False, 'data': None,
                'message': 'Not found.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_404_NOT_FOUND)

        serializer = self.get_serializer(profile, context={'request': request})
        return Response({
            'success': True,
            'data': serializer.data,
            'message': 'OK',
            'errors': None,
            'pagination': None,
        })


class OnboardingView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    CURRENT_TERMS_VERSION = '2026-08-v1'

    def post(self, request):
        serializer = OnboardingSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = dict(serializer.validated_data)

        terms_version = data.pop('terms_version', '')
        marketing_consent = data.pop('marketing_consent', False)
        new_password = data.pop('new_password', '')

        profile = request.user.profile
        user = request.user

        # Profile essentials (validated above); username uniqueness enforced by DB.
        # Nulls (clients serializing untouched optional fields) mean
        # "leave unchanged", never "write NULL into a NOT NULL column".
        profile_fields = [
            f for f in ('display_name', 'username', 'location_city', 'bio')
            if data.get(f) is not None
        ]
        for field in profile_fields:
            setattr(profile, field, data[field])
        try:
            profile.save(update_fields=profile_fields or None)
        except Exception:
            return Response({
                'success': False, 'data': None,
                'message': 'That username is already taken.',
                'errors': {'username': ['Already taken.']}, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        user.preferences = {
            k: v for k, v in data.items()
            if v is not None
            and k not in ('display_name', 'username', 'location_city', 'bio')
        }
        user.save(update_fields=['preferences'])

        from django.utils import timezone
        profile.terms_version = terms_version
        profile.terms_accepted_at = timezone.now()
        profile.marketing_consent = bool(marketing_consent)
        profile.onboarding_completed = True
        profile.save(update_fields=[
            'terms_version', 'terms_accepted_at', 'marketing_consent', 'onboarding_completed',
        ])

        # Record versioned legal consent on the user so ConsentEnforcementMiddleware
        # sees the account as up-to-date. The backend policy versions are the
        # source of truth (the client-sent string is stored for reference only).
        from apps.accounts.policy_versions import CURRENT_POLICY_VERSIONS
        consent_log = dict(user.consent_log or {})
        for key, meta in CURRENT_POLICY_VERSIONS.items():
            consent_log[f'{key}_version'] = meta['version']
        consent_log.update({
            'accepted_terms': True,
            'accepted_privacy': True,
            'accepted_guidelines': True,
            'marketing_consent': bool(marketing_consent),
            'consented_at': timezone.now().isoformat(),
        })
        user.consent_log = consent_log

        # Optional password setup: Google/Apple accounts are provisioned with
        # an unusable password; this lets them also sign in with email + password.
        password_updated = bool(new_password) and not user.has_usable_password()
        if password_updated:
            user.set_password(new_password)

        user.save(update_fields=['consent_log'] + (['password'] if password_updated else []))

        onboarding_plan = None
        try:
            ai_url = f'{settings.AI_SERVICE_URL}/api/v1/onboarding/personalise'
            resp = ai_post(ai_url, json=data, timeout=15)
            resp.raise_for_status()
            onboarding_plan = resp.json()
        except Exception:  # noqa: BLE001 — plan is best-effort; never block entry
            pass

        return Response({
            'success': True,
            'data': {
                'profile': ProfileSerializer(profile, context={'request': request}).data,
                'onboarding_plan': onboarding_plan,
            },
            'message': 'Onboarding complete. Welcome to BuddyUp Fit!',
            'errors': None,
            'pagination': None,
        })


MAX_UPLOAD_SIZE = 50 * 1024 * 1024  # 50 MB
ALLOWED_IMAGE_EXTENSIONS = {'.jpg', '.jpeg', '.png', '.gif', '.webp'}


def _validate_image_file(file):
    if not file:
        return 'No file provided.'

    if file.size > MAX_UPLOAD_SIZE:
        return f'File size exceeds {MAX_UPLOAD_SIZE // (1024*1024)} MB limit.'

    import os
    ext = os.path.splitext(file.name)[1].lower()
    if ext not in ALLOWED_IMAGE_EXTENSIONS:
        return f'File type "{ext}" is not supported. Allowed: {", ".join(sorted(ALLOWED_IMAGE_EXTENSIONS))}.'

    try:
        from PIL import Image
        from io import BytesIO
        Image.open(BytesIO(file.read()))
        file.seek(0)
    except Exception:  # noqa: BLE001
        return 'File is not a valid image or is corrupted.'

    return None


class AvatarUploadView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        file = request.FILES.get('avatar')
        error = _validate_image_file(file)
        if error:
            return Response({
                'success': False, 'data': None,
                'message': error,
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        safe, reason, payload = inspect_upload(file, ALLOWED_IMAGE_EXTENSIONS)
        if not safe:
            return Response({'success': False, 'data': None, 'message': reason,
                             'errors': {'avatar': [reason]}, 'upload_flag': 'unsafe_file', 'pagination': None}, status=400)

        import os
        import uuid
        from django.core.files.storage import default_storage
        from django.core.files.base import ContentFile
        ext = os.path.splitext(file.name)[1].lower() or '.jpg'
        # Unique key per upload: identical URLs across uploads make browsers
        # serve a stale cached avatar (the 'success but no change' bug).
        filename = f'avatars/{request.user.profile.user_id}_{uuid.uuid4().hex[:8]}{ext}'
        saved_name = default_storage.save(filename, ContentFile(payload))
        url = request.build_absolute_uri(default_storage.url(saved_name))

        request.user.profile.avatar_url = url
        request.user.profile.save(update_fields=['avatar_url'])

        return Response({
            'success': True,
            'data': {'avatar_url': url},
            'message': 'Avatar updated.',
            'errors': None,
            'pagination': None,
        }, headers={'Cache-Control': 'no-store'})


class CoverUploadView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        file = request.FILES.get('cover')
        error = _validate_image_file(file)
        if error:
            return Response({
                'success': False, 'data': None,
                'message': error,
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        safe, reason, payload = inspect_upload(file, ALLOWED_IMAGE_EXTENSIONS)
        if not safe:
            return Response({'success': False, 'data': None, 'message': reason,
                             'errors': {'cover': [reason]}, 'upload_flag': 'unsafe_file', 'pagination': None}, status=400)

        import os
        from django.core.files.storage import default_storage
        from django.core.files.base import ContentFile
        ext = os.path.splitext(file.name)[1].lower() or '.jpg'
        filename = f'covers/{request.user.profile.user_id}{ext}'
        saved_name = default_storage.save(filename, ContentFile(payload))
        url = default_storage.url(saved_name)

        request.user.profile.cover_url = url
        request.user.profile.save(update_fields=['cover_url'])

        return Response({
            'success': True,
            'data': {'cover_url': url},
            'message': 'Cover updated.',
            'errors': None,
            'pagination': None,
        })


class SendBuddyRequestView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, username):
        target = get_object_or_404(Profile, username=username)

        if target == request.user.profile:
            return Response({
                'success': False, 'data': None,
                'message': 'You cannot send a buddy request to yourself.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        if is_blocked_pair(request.user.profile, target):
            return Response({
                'success': False, 'data': None,
                'message': 'Unable to send buddy request.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        existing = BuddyRelationship.objects.filter(
            (Q(from_user=request.user.profile, to_user=target) |
             Q(from_user=target, to_user=request.user.profile))
        ).first()

        if existing:
            if existing.status == 'confirmed':
                return Response({
                    'success': False, 'data': None,
                    'message': 'You are already buddies.',
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_400_BAD_REQUEST)
            if existing.status == 'pending':
                if existing.from_user == request.user.profile:
                    return Response({
                        'success': False, 'data': None,
                        'message': 'Buddy request already sent.',
                        'errors': None, 'pagination': None,
                    }, status=status.HTTP_400_BAD_REQUEST)
                existing.status = 'confirmed'
                existing.save(update_fields=['status'])
                notify_buddy_accepted(str(request.user.profile.user_id), str(target.user_id))
                return Response({
                    'success': True, 'data': {'status': 'confirmed'},
                    'message': f'You and @{target.username} are now BuddyUp Fit Buddies! 🎉',
                    'errors': None, 'pagination': None,
                })

        BuddyRelationship.objects.create(
            from_user=request.user.profile,
            to_user=target,
            status='pending',
        )

        notify_buddy_request(str(request.user.profile.user_id), str(target.user_id))

        return Response({
            'success': True, 'data': {'status': 'pending'},
            'message': f'Buddy request sent to @{target.username}.',
            'errors': None, 'pagination': None,
        })

    def delete(self, request, username):
        target = get_object_or_404(Profile, username=username)
        BuddyRelationship.objects.filter(
            (Q(from_user=request.user.profile, to_user=target) |
             Q(from_user=target, to_user=request.user.profile))
        ).delete()
        return Response({
            'success': True, 'data': None,
            'message': 'Buddy removed.',
            'errors': None, 'pagination': None,
        })


class AcceptBuddyRequestView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, username):
        target = get_object_or_404(Profile, username=username)
        buddy_req = get_object_or_404(
            BuddyRelationship,
            from_user=target,
            to_user=request.user.profile,
            status='pending',
        )
        buddy_req.status = 'confirmed'
        buddy_req.save(update_fields=['status'])

        notify_buddy_accepted(str(target.user_id), str(request.user.profile.user_id))

        return Response({
            'success': True, 'data': {'status': 'confirmed'},
            'message': f'You and @{target.username} are now BuddyUp Fit Buddies! 🎉',
            'errors': None, 'pagination': None,
        })


class DeclineBuddyRequestView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, username):
        target = get_object_or_404(Profile, username=username)
        buddy_req = get_object_or_404(
            BuddyRelationship,
            from_user=target,
            to_user=request.user.profile,
            status='pending',
        )
        buddy_req.status = 'declined'
        buddy_req.save(update_fields=['status'])

        return Response({
            'success': True, 'data': None,
            'message': 'Buddy request declined.',
            'errors': None, 'pagination': None,
        })


class FollowUserView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, username):
        target = get_object_or_404(Profile, username=username)
        if target == request.user.profile:
            return Response({
                'success': False, 'data': None,
                'message': 'You cannot follow yourself.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        FollowRelationship.objects.get_or_create(
            follower=request.user.profile,
            followee=target,
        )
        notify_follow(str(request.user.profile.user_id), str(target.user_id))
        return Response({
            'success': True, 'data': None,
            'message': f'Now following @{target.username}.',
            'errors': None, 'pagination': None,
        })

    def delete(self, request, username):
        target = get_object_or_404(Profile, username=username)
        FollowRelationship.objects.filter(
            follower=request.user.profile,
            followee=target,
        ).delete()
        return Response({
            'success': True, 'data': None,
            'message': f'Unfollowed @{target.username}.',
            'errors': None, 'pagination': None,
        })


class BlockUserView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, username):
        target = get_object_or_404(Profile, username=username)
        if target == request.user.profile:
            return Response({
                'success': False, 'data': None,
                'message': 'You cannot block yourself.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        BlockRelationship.objects.get_or_create(
            blocker=request.user.profile,
            blocked=target,
        )
        BuddyRelationship.objects.filter(
            (Q(from_user=request.user.profile, to_user=target) |
             Q(from_user=target, to_user=request.user.profile))
        ).delete()
        FollowRelationship.objects.filter(
            (Q(follower=request.user.profile, followee=target) |
             Q(follower=target, followee=request.user.profile))
        ).delete()
        BuddyInterest.objects.filter(
            (Q(from_user=request.user.profile, to_user=target) |
             Q(from_user=target, to_user=request.user.profile))
        ).delete()

        return Response({
            'success': True, 'data': None,
            'message': f'@ {target.username} blocked.',
            'errors': None, 'pagination': None,
        })

    def delete(self, request, username):
        target = get_object_or_404(Profile, username=username)
        BlockRelationship.objects.filter(
            blocker=request.user.profile,
            blocked=target,
        ).delete()
        return Response({
            'success': True, 'data': None,
            'message': f'@ {target.username} unblocked.',
            'errors': None, 'pagination': None,
        })


class BuddyInterestView(views.APIView):
    """One-way interest ("like") on someone's buddy-search profile.

    POST   /profiles/<username>/interest/  -> toggle on  (idempotent)
    DELETE /profiles/<username>/interest/  -> toggle off (idempotent)

    One-way on purpose: A liking B creates one row; B liking A creates a
    separate row. `liked_me` in the response is the back-signal (has the
    target already liked the requester?).
    """
    permission_classes = [permissions.IsAuthenticated]

    def _resolve(self, request, username):
        """Return (target, error_response). Exactly one is not None."""
        target = get_object_or_404(Profile, username=username)
        me = request.user.profile

        if target == me:
            return None, Response({
                'success': False, 'data': None,
                'message': 'You cannot like yourself.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        if is_blocked_pair(me, target):
            return None, Response({
                'success': False, 'data': None,
                'message': 'Unable to like this profile.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        try:
            sp = target.search_profile
        except BuddySearchProfile.DoesNotExist:
            return None, Response({
                'success': False, 'data': None,
                'message': 'This profile is not open to buddy interests.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        if (sp.visibility or 'public') == 'hidden':
            return None, Response({
                'success': False, 'data': None,
                'message': 'This profile is not open to buddy interests.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        return target, None

    def post(self, request, username):
        target, error = self._resolve(request, username)
        if error:
            return error

        BuddyInterest.objects.get_or_create(
            from_user=request.user.profile, to_user=target,
        )
        liked_me = BuddyInterest.objects.filter(
            from_user=target, to_user=request.user.profile,
        ).exists()

        return Response({
            'success': True,
            'data': {
                'liked': True,
                'username': target.username,
                'liked_me': liked_me,
            },
            'message': f'You are interested in @{target.username}.',
            'errors': None, 'pagination': None,
        })

    def delete(self, request, username):
        target, error = self._resolve(request, username)
        if error:
            return error

        BuddyInterest.objects.filter(
            from_user=request.user.profile, to_user=target,
        ).delete()

        return Response({
            'success': True,
            'data': {'liked': False, 'username': target.username},
            'message': f'Interest in @{target.username} removed.',
            'errors': None, 'pagination': None,
        })


class InterestsListView(views.APIView):
    """Interests for the requester: who liked you, and who you liked."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        me = request.user.profile
        received_ids = BuddyInterest.objects.filter(
            to_user=me,
        ).values_list('from_user_id', flat=True)
        sent_ids = BuddyInterest.objects.filter(
            from_user=me,
        ).values_list('to_user_id', flat=True)

        received = ProfileSerializer(
            Profile.objects.filter(user_id__in=received_ids).order_by('username'),
            many=True, context={'request': request},
        ).data
        sent = ProfileSerializer(
            Profile.objects.filter(user_id__in=sent_ids).order_by('username'),
            many=True, context={'request': request},
        ).data

        return Response({
            'success': True,
            'data': {'received': received, 'sent': sent},
            'message': 'OK', 'errors': None, 'pagination': None,
        })


class BuddiesListView(generics.ListAPIView):
    permission_classes = [permissions.AllowAny]
    serializer_class = ProfileSerializer
    pagination_class = CursorPagination

    def get_queryset(self):
        profile = get_object_or_404(Profile, username=self.kwargs['username'])
        buddy_ids = BuddyRelationship.objects.filter(
            (db_models.Q(from_user=profile) | db_models.Q(to_user=profile)),
            status='confirmed',
        ).values_list(
            db_models.Case(
                db_models.When(from_user=profile, then='to_user_id'),
                default='from_user_id',
            ), flat=True
        )
        return optimize_profile_queryset(
            Profile.objects.filter(user_id__in=buddy_ids).order_by('username')
        )


class FollowersListView(generics.ListAPIView):
    permission_classes = [permissions.AllowAny]
    serializer_class = ProfileSerializer
    pagination_class = CursorPagination

    def get_queryset(self):
        profile = get_object_or_404(Profile, username=self.kwargs['username'])
        follower_ids = FollowRelationship.objects.filter(
            followee=profile
        ).values_list('follower_id', flat=True)
        return optimize_profile_queryset(
            Profile.objects.filter(user_id__in=follower_ids).order_by('username')
        )


class FollowingListView(generics.ListAPIView):
    permission_classes = [permissions.AllowAny]
    serializer_class = ProfileSerializer
    pagination_class = CursorPagination

    def get_queryset(self):
        profile = get_object_or_404(Profile, username=self.kwargs['username'])
        followee_ids = FollowRelationship.objects.filter(
            follower=profile
        ).values_list('followee_id', flat=True)
        return optimize_profile_queryset(
            Profile.objects.filter(user_id__in=followee_ids).order_by('username')
        )


class BlockedUsersView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        blocked_ids = BlockRelationship.objects.filter(
            blocker=request.user.profile
        ).values_list('blocked_id', flat=True)
        blocked = optimize_profile_queryset(
            Profile.objects.filter(user_id__in=blocked_ids).order_by('username')
        )
        paginator = PageNumberPagination()
        page = paginator.paginate_queryset(blocked, request)
        serializer = ProfileSerializer(page, many=True, context={'request': request})
        return Response({
            'success': True,
            'data': serializer.data,
            'message': 'OK',
            'errors': None,
            'pagination': {
                'count': paginator.page.paginator.count,
                'next': paginator.get_next_link(),
                'previous': paginator.get_previous_link(),
            },
        })


class ProfileSearchView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]
    pagination_class = PageNumberPagination

    def get(self, request):
        q = request.query_params.get('q', '')
        role = request.query_params.get('role', '')
        location = request.query_params.get('location', '')

        queryset = Profile.objects.filter(privacy_level='public')

        if q:
            from django.db import models as db_models
            # Word-style FTS misses partial handles ("jmb" vs "jmbngugimbugua"),
            # so always match on icontains and surface exact/prefix hits first.
            queryset = queryset.filter(
                db_models.Q(username__icontains=q) |
                db_models.Q(display_name__icontains=q) |
                db_models.Q(bio__icontains=q)
            ).annotate(
                _starts=db_models.Case(
                    db_models.When(username__istartswith=q, then=db_models.Value(2)),
                    db_models.When(display_name__istartswith=q, then=db_models.Value(1)),
                    default=db_models.Value(0),
                    output_field=db_models.IntegerField(),
                ),
            ).order_by('-_starts', 'username')
        if role:
            queryset = queryset.filter(role=role)
        if location:
            queryset = queryset.filter(
                location_city__icontains=location,
            ) | queryset.filter(location_country__icontains=location)

        queryset = gate_mature_queryset(request, queryset)
        # Teen accounts get the restricted-content pipeline on people search
        # too, so a restricted profile is not reachable by searching for it.
        queryset = gate_for_teen(request, queryset, 'profiles.profile')
        queryset = optimize_profile_queryset(queryset)
        paginator = self.pagination_class()
        page = paginator.paginate_queryset(queryset, request)
        serializer = ProfileSerializer(page, many=True, context={'request': request})

        return Response({
            'success': True,
            'data': serializer.data,
            'message': 'OK',
            'errors': None,
            'pagination': {
                'count': paginator.page.paginator.count,
                'next': paginator.get_next_link(),
                'previous': paginator.get_previous_link(),
            },
        })


class PendingBuddyRequestsView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        from .serializers import ProfileSerializer
        pending_ids = BuddyRelationship.objects.filter(
            to_user=request.user.profile,
            status='pending',
        ).values_list('from_user_id', flat=True)
        profiles = optimize_profile_queryset(
            Profile.objects.filter(user_id__in=pending_ids).order_by('username')
        )
        paginator = PageNumberPagination()
        page = paginator.paginate_queryset(profiles, request)
        serializer = ProfileSerializer(page, many=True, context={'request': request})
        return Response({
            'success': True,
            'data': serializer.data,
            'message': 'OK',
            'errors': None,
            'pagination': {
                'count': paginator.page.paginator.count,
                'next': paginator.get_next_link(),
                'previous': paginator.get_previous_link(),
            },
        })


class BuddySearchView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        q = request.query_params.get('q', '')
        from .serializers import ProfileSerializer

        user_profile = request.user.profile
        confirmed_buddies = BuddyRelationship.objects.filter(
            (db_models.Q(from_user=user_profile) | db_models.Q(to_user=user_profile)),
            status='confirmed',
        ).values_list(
            db_models.Case(db_models.When(from_user=user_profile, then='to_user_id'), default='from_user_id'),
            flat=True,
        )

        queryset = Profile.objects.filter(
            user_id__in=confirmed_buddies,
        )

        if q:
            queryset = queryset.filter(
                db_models.Q(username__icontains=q) | db_models.Q(display_name__icontains=q),
            )

        queryset = optimize_profile_queryset(queryset.order_by('username'))
        paginator = PageNumberPagination()
        page = paginator.paginate_queryset(queryset, request)
        serializer = ProfileSerializer(page, many=True, context={'request': request})
        return Response({
            'success': True,
            'data': serializer.data,
            'message': 'OK',
            'errors': None,
            'pagination': {
                'count': paginator.page.paginator.count,
                'next': paginator.get_next_link(),
                'previous': paginator.get_previous_link(),
            },
        })


class UserSearchProfileView(views.APIView):
    """Public buddy-search card for a profile page (visibility-aware)."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, username):
        from django.shortcuts import get_object_or_404
        target = get_object_or_404(Profile, username=username)
        try:
            sp = target.search_profile
        except BuddySearchProfile.DoesNotExist:
            return Response({
                'success': True, 'data': None,
                'message': 'No search profile.', 'errors': None, 'pagination': None,
            })
        me = request.user.profile
        if (sp.visibility or 'public') == 'hidden' and target != me:
            return Response({
                'success': True, 'data': None,
                'message': 'No search profile.', 'errors': None, 'pagination': None,
            })
        is_buddy = BuddyRelationship.objects.filter(
            (db_models.Q(from_user=me, to_user=target) | db_models.Q(from_user=target, to_user=me)),
            status='confirmed',
        ).exists()
        if (sp.visibility or 'public') == 'buddies' and target != me:
            if not is_buddy:
                return Response({
                    'success': True, 'data': None,
                    'message': 'No search profile.', 'errors': None, 'pagination': None,
                })

        payload = BuddySearchProfileSerializer(sp).data
        # Another user's raw coordinates are never disclosed. Callers get a
        # banded distance_km computed only against coordinates they supply.
        if target != me:
            payload.pop('latitude', None)
            payload.pop('longitude', None)
            # Whether their account holds a date of birth is their business.
            payload.pop('has_birthday', None)

        data = {
            **payload,
            'username': target.username,
            'display_name': target.display_name,
            'avatar_url': target.avatar_url,
            'liked_by_me': BuddyInterest.objects.filter(
                from_user=me, to_user=target,
            ).exists(),
            'liked_me': BuddyInterest.objects.filter(
                from_user=target, to_user=me,
            ).exists(),
            'is_buddy': is_buddy,
            'can_message': self._can_message(me, target),
        }

        # Distance is only ever computed against coordinates the caller
        # supplies; without them we never reveal (or infer) anyone's location.
        caller_lat = self._float_param(request, 'lat')
        caller_lng = self._float_param(request, 'lng')
        if caller_lat is not None and caller_lng is not None:
            from common.geo import haversine_km
            if sp.latitude is not None and sp.longitude is not None:
                try:
                    data['distance_km'] = round(haversine_km(
                        caller_lat, caller_lng, float(sp.latitude), float(sp.longitude),
                    ), 1)
                except (TypeError, ValueError):
                    data['distance_km'] = None
            else:
                data['distance_km'] = None

        return Response({
            'success': True,
            'data': data,
            'message': 'OK', 'errors': None, 'pagination': None,
        })

    def _float_param(self, request, name):
        raw = request.query_params.get(name)
        if raw in (None, ''):
            return None
        try:
            return float(raw)
        except (TypeError, ValueError):
            return None

    def _can_message(self, me, target):
        """Delegate to the messaging rule so both paths stay in sync.

        Imported lazily inside the method: apps.messaging.views imports
        profiles models, so keeping it off the module import path avoids a
        circular import. A broken import raises rather than silently
        reporting can_message=False.
        """
        from apps.messaging.views import _allowed_to_message
        return _allowed_to_message(me, target)


class BuddyMeetupListCreateView(views.APIView):
    """The meetups I am part of, and planning a new one.

    A meetup is with one other person. Once it has happened, each of us
    rates it independently, and the rating reaches the other person a few
    days later.
    """
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        meetups = (
            BuddyMeetup.objects.filter(participants=request.user.profile)
            .prefetch_related('participants', 'ratings__rater')
            .order_by('-created_at')
        )
        serializer = BuddyMeetupSerializer(
            meetups, many=True, context={'viewer': request.user.profile},
        )
        return Response({
            'success': True, 'data': serializer.data,
            'message': 'Meetups.', 'errors': None, 'pagination': None,
        })

    def post(self, request):
        input_serializer = BuddyMeetupCreateSerializer(data=request.data)
        input_serializer.is_valid(raise_exception=True)
        data = input_serializer.validated_data

        partner = Profile.objects.filter(username=data['username']).first()
        if partner is None:
            return Response({
                'success': False, 'data': None,
                'message': 'That person was not found.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_404_NOT_FOUND)
        if partner.user_id == request.user.profile.user_id:
            return Response({
                'success': False, 'data': None,
                'message': 'You cannot plan a meetup with yourself.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        if is_blocked_pair(request.user.profile, partner):
            return Response({
                'success': False, 'data': None,
                'message': 'You cannot plan a meetup with this person.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        meetup = BuddyMeetup.objects.create(
            created_by=request.user.profile,
            scheduled_at=data.get('scheduled_at'),
            place=data.get('place', ''),
            note=data.get('note', ''),
        )
        meetup.participants.set([request.user.profile, partner])

        serializer = BuddyMeetupSerializer(
            meetup, context={'viewer': request.user.profile},
        )
        return Response({
            'success': True, 'data': serializer.data,
            'message': 'Meetup planned.', 'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class BuddyMeetupDetailView(views.APIView):
    """One meetup, with the ratings the viewer may see."""
    permission_classes = [permissions.IsAuthenticated]

    def get_object(self, request, meetup_id):
        return get_object_or_404(
            BuddyMeetup, id=meetup_id, participants=request.user.profile,
        )

    def get(self, request, meetup_id):
        meetup = self.get_object(request, meetup_id)
        serializer = BuddyMeetupSerializer(
            meetup, context={'viewer': request.user.profile},
        )
        return Response({
            'success': True, 'data': serializer.data,
            'message': 'Meetup.', 'errors': None, 'pagination': None,
        })


class BuddyMeetupMarkMetView(views.APIView):
    """Mark a meetup as met — or cancel it.

    Either participant can mark it. Marking it met is what lets the two of
    you rate how it went.
    """
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, meetup_id):
        meetup = get_object_or_404(
            BuddyMeetup, id=meetup_id, participants=request.user.profile,
        )
        action = request.data.get('action') or 'met'
        if action not in ('met', 'cancelled'):
            return Response({
                'success': False, 'data': None,
                'message': "action must be 'met' or 'cancelled'.",
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        if meetup.state == 'met' and action == 'met':
            return Response({
                'success': False, 'data': None,
                'message': 'This meetup was already marked as met.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_409_CONFLICT)

        meetup.state = action
        meetup.met_at = timezone.now() if action == 'met' else None
        meetup.met_by = request.user.profile if action == 'met' else None
        meetup.save(update_fields=['state', 'met_at', 'met_by', 'updated_at'])

        serializer = BuddyMeetupSerializer(
            meetup, context={'viewer': request.user.profile},
        )
        return Response({
            'success': True, 'data': serializer.data,
            'message': 'Meetup updated.', 'errors': None, 'pagination': None,
        })


class BuddyMeetupRatingView(views.APIView):
    """Rate a meetup.

    Each side rates on its own. The rating is recorded straight away but
    only reaches the other person a few days later.
    """
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, meetup_id):
        meetup = get_object_or_404(
            BuddyMeetup, id=meetup_id, participants=request.user.profile,
        )
        if meetup.state != 'met':
            return Response({
                'success': False, 'data': None,
                'message': 'Mark the meetup as met before rating it.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        if any(r.rater_id == request.user.profile.user_id for r in meetup.ratings.all()):
            return Response({
                'success': False, 'data': None,
                'message': 'You have already rated this meetup.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_409_CONFLICT)

        input_serializer = BuddyMeetupRatingInputSerializer(data=request.data)
        input_serializer.is_valid(raise_exception=True)
        data = input_serializer.validated_data

        BuddyMeetupRating.objects.create(
            meetup=meetup,
            rater=request.user.profile,
            score=data['score'],
            note=data.get('note', ''),
        )

        serializer = BuddyMeetupSerializer(
            meetup, context={'viewer': request.user.profile},
        )
        return Response({
            'success': True, 'data': serializer.data,
            'message': 'Thanks — your rating is recorded.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class MySearchProfileView(views.APIView):
    """Upsert + fetch my opt-in buddy-search profile."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        sp, _ = BuddySearchProfile.objects.get_or_create(profile=request.user.profile)
        data = BuddySearchProfileSerializer(sp, context={'request': request}).data
        data['match_count'] = self._match_count(request.user.profile, sp)
        return Response({
            'success': True,
            'data': data,
            'message': 'OK', 'errors': None, 'pagination': None,
        })

    def put(self, request):
        sp, _ = BuddySearchProfile.objects.get_or_create(profile=request.user.profile)
        was_looking = bool(sp.available_now)
        serializer = BuddySearchProfileSerializer(
            sp, data=request.data, partial=True, context={'request': request},
        )
        serializer.is_valid(raise_exception=True)
        obj = serializer.save()
        updates = {}
        if 'latitude' in serializer.validated_data or 'longitude' in serializer.validated_data:
            updates['location_updated_at'] = timezone.now()
        # "Looking now" has no time limit: it stays on until the user turns it
        # off. Clear any legacy expiry when the status is toggled.
        if 'available_now' in serializer.validated_data:
            updates['available_until'] = None
        if updates:
            for k, v in updates.items():
                setattr(obj, k, v)
            obj.save(update_fields=list(updates))
        match_count = self._match_count(request.user.profile, obj)
        # Feature discovery: first time turning "looking now" on with matches
        # nearby, tell the user (not spamming everyone else).
        if obj.available_now and not was_looking and match_count:
            try:
                from apps.notifications.tasks import create_notification
                create_notification.delay(
                    str(request.user.id),
                    'buddy_nearby_available',
                    f'{match_count} buddie(s) nearby looking too 👀',
                    'Open Find a Buddy to say hi.',
                    {'match_count': match_count},
                )
            except Exception:  # noqa: BLE001
                pass
        data = BuddySearchProfileSerializer(obj).data
        data['match_count'] = match_count
        return Response({
            'success': True,
            'data': data,
            'message': 'Search profile saved', 'errors': None, 'pagination': None,
        })

    def _match_count(self, me, obj) -> int:
        """Nearby opted-in profiles sharing an intent (lightweight count)."""
        try:
            from common.geo import NEAR_RADIUS_KM, bbox_deltas
            qs = BuddySearchProfile.objects.exclude(profile=me)
            if obj.latitude is not None and obj.longitude is not None:
                try:
                    lat, lng = float(obj.latitude), float(obj.longitude)
                    radius = obj.search_radius_km or NEAR_RADIUS_KM
                    lat_delta, lng_delta = bbox_deltas(lat, radius)
                    qs = qs.filter(
                        latitude__gte=lat - lat_delta, latitude__lte=lat + lat_delta,
                        longitude__gte=lng - lng_delta, longitude__lte=lng + lng_delta,
                    )
                except (TypeError, ValueError):
                    pass
            my_intents = set(obj.intents or [])
            if not my_intents:
                return 0
            count = 0
            for sp in qs.values_list('intents', flat=True):
                if my_intents & set(sp or []):
                    count += 1
                    if count >= 50:
                        break
            return count
        except Exception:  # noqa: BLE001
            return 0


class NearbyBuddiesView(views.APIView):
    """Find people near you looking for the same thing (radius-only GPS).

    GET /profiles/buddies/nearby/?intent=walk&mode=hybrid&lat=&lng=
        &radius_km=&now=1
    Never exposes other users' coordinates — only banded distance_km.
    """
    permission_classes = [permissions.IsAuthenticated]
    pagination_class = PageNumberPagination

    def get(self, request):
        from common.geo import (
            NEAR_RADIUS_KM, adaptive_message, bbox_deltas,
            count_within_latlng, haversine_km, pick_adaptive_radius,
        )

        intent = (request.query_params.get('intent') or '').strip()
        mode = (request.query_params.get('mode') or '').strip()
        now_only = request.query_params.get('now') in ('1', 'true')
        online_only = request.query_params.get('online') in ('1', 'true')
        has_photo = request.query_params.get('has_photo') in ('1', 'true')
        goal = (request.query_params.get('goal') or '').strip()
        pace = (request.query_params.get('pace') or '').strip()
        sort = (request.query_params.get('sort') or 'nearby').strip()
        if intent and intent not in BuddySearchProfile.INTENT_CHOICES:
            return Response({
                'success': False, 'data': None,
                'message': f'Unknown intent. Choose from {BuddySearchProfile.INTENT_CHOICES}.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        if mode and mode not in BuddySearchProfile.MODE_CHOICES:
            return Response({
                'success': False, 'data': None,
                'message': f'Unknown mode. Choose from {BuddySearchProfile.MODE_CHOICES}.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        lat = lng = None
        try:
            if request.query_params.get('lat') not in (None, ''):
                lat = float(request.query_params.get('lat'))
            if request.query_params.get('lng') not in (None, ''):
                lng = float(request.query_params.get('lng'))
        except (TypeError, ValueError):
            lat = lng = None
        radius_param = request.query_params.get('radius_km', '')
        radius_explicit = str(radius_param).strip() != ''
        try:
            radius_km = float(radius_param or 10)
        except (TypeError, ValueError):
            radius_km = 10
            radius_explicit = False
        radius_km = min(max(radius_km, 1), 200)

        me = request.user.profile
        buddy_ids = set(BuddyRelationship.objects.filter(
            (db_models.Q(from_user=me) | db_models.Q(to_user=me)),
            status='confirmed',
        ).values_list(
            db_models.Case(db_models.When(from_user=me, then='to_user_id'), default='from_user_id'),
            flat=True,
        ))
        blocked_ids = set(BlockRelationship.objects.filter(blocker=me).values_list('blocked_id', flat=True))
        blocked_by_ids = set(BlockRelationship.objects.filter(blocked=me).values_list('blocker_id', flat=True))
        # Two bulk lookups, never per-row: who I liked, and who liked me.
        liked_by_me_ids = set(BuddyInterest.objects.filter(from_user=me).values_list('to_user_id', flat=True))
        liked_me_ids = set(BuddyInterest.objects.filter(to_user=me).values_list('from_user_id', flat=True))

        qs = BuddySearchProfile.objects.select_related('profile').exclude(profile=me)
        if now_only:
            # "Looking now" has no time limit until the user turns it off.
            # Honor only an explicit (legacy) expiry if it is already past.
            qs = qs.filter(available_now=True).exclude(
                available_until__isnull=False, available_until__lte=timezone.now()
            )

        geo_auto = False
        geo_density = None
        geo_count_in_near = None
        if lat is not None and lng is not None and not radius_explicit:
            geo_count_in_near = count_within_latlng(qs, lat, lng, NEAR_RADIUS_KM)
            radius_km, geo_density = pick_adaptive_radius(geo_count_in_near)
            geo_auto = True

        candidates = list(qs)
        results = []
        lat_delta = lng_delta = None
        if lat is not None and lng is not None:
            lat_delta, lng_delta = bbox_deltas(lat, radius_km)
        for sp in candidates:
            if sp.profile_id in buddy_ids or sp.profile_id in blocked_ids or sp.profile_id in blocked_by_ids:
                continue
            if getattr(sp.profile, 'privacy_level', 'public') != 'public':
                continue
            # Search-profile visibility: hidden never listed; buddies-only
            # only for confirmed buddies of the viewer.
            if (sp.visibility or 'public') == 'hidden':
                continue
            if (sp.visibility or 'public') == 'buddies' and sp.profile_id not in buddy_ids:
                continue
            if intent and intent not in (sp.intents or []):
                continue
            if mode and mode not in (sp.modes or []):
                continue
            if goal and goal not in (sp.goals or []):
                continue
            if pace and (sp.pace or '').lower() != pace.lower():
                continue
            if has_photo and not (sp.photos or []):
                continue
            if online_only:
                last = getattr(sp.profile, 'last_seen', None)
                show_active = bool(getattr(sp.profile, 'show_active_status', True))
                if not (show_active and last and (timezone.now() - last).total_seconds() <= 600):
                    continue
            distance = None
            if lat is not None and lng is not None:
                if sp.latitude is None or sp.longitude is None:
                    # Keep discoverable even without coords (ranked after nearby).
                    distance = None
                else:
                    try:
                        slat, slng = float(sp.latitude), float(sp.longitude)
                    except (TypeError, ValueError):
                        slat = slng = None
                    if slat is not None and slng is not None:
                        if lat_delta is not None and (
                            slat < lat - lat_delta or slat > lat + lat_delta
                            or slng < lng - lng_delta or slng > lng + lng_delta
                        ):
                            continue
                        distance = haversine_km(lat, lng, slat, slng)
                        if distance > radius_km:
                            continue
            explanations = []
            if intent:
                explanations.append(f'looking for {intent}')
            show_dist = bool(getattr(sp, 'show_distance', True))
            if distance is not None and show_dist:
                explanations.append(f'{distance:.1f} km away')
            if sp.available_now:
                explanations.append('available now')
            sort_distance = distance if distance is not None else float('inf')
            results.append((sort_distance, sp, distance, explanations, show_dist))

        # Rank: looking now first, then online recently, then nearest/recent.
        now_ts = timezone.now()
        def _online_rank(sp):
            last = getattr(sp.profile, 'last_seen', None)
            show = bool(getattr(sp.profile, 'show_active_status', True))
            if not show or not last:
                return 1
            try:
                return 0 if (now_ts - last).total_seconds() <= 600 else 1
            except Exception:
                return 1
        def _recent_rank(sp):
            for dt in (getattr(sp, 'updated_at', None), getattr(sp.profile, 'last_seen', None)):
                if dt:
                    try:
                        return -dt.timestamp()
                    except Exception:
                        pass
            return 0.0
        if sort == 'recent':
            results.sort(key=lambda r: (0 if r[1].available_now else 1, _recent_rank(r[1]), r[0]))
        elif sort == 'looking':
            results.sort(key=lambda r: (0 if r[1].available_now else 1, r[0], _online_rank(r[1])))
        else:
            results.sort(key=lambda r: (0 if r[1].available_now else 1, _online_rank(r[1]), r[0], _recent_rank(r[1])))
        paginator = self.pagination_class()
        page = paginator.paginate_queryset(results, request)
        items = []
        for _, sp, distance, explanations, show_dist in (page or []):
            last_seen = getattr(sp.profile, 'last_seen', None)
            show_active = bool(getattr(sp.profile, 'show_active_status', True))
            is_online = bool(show_active and last_seen and (now_ts - last_seen).total_seconds() <= 600)
            items.append({
                'profile': ProfileSerializer(sp.profile, context={'request': request}).data,
                'distance_km': round(distance, 1) if (distance is not None and show_dist) else None,
                'display_name': sp.display_name or sp.profile.display_name,
                'intents': sp.intents,
                'custom_intent': sp.custom_intent,
                'modes': sp.modes,
                'bio': sp.bio,
                'goals': sp.goals,
                'age_band': sp.age_band if getattr(sp, 'show_age_range', True) else '',
                'photos': sp.photos,
                'pace': sp.pace,
                'neighbourhood': sp.neighbourhood,
                'available_now': sp.available_now,
                'show_distance': show_dist,
                'is_online': is_online,
                'last_seen': last_seen.isoformat() if (show_active and last_seen) else None,
                'liked_by_me': sp.profile_id in liked_by_me_ids,
                'liked_me': sp.profile_id in liked_me_ids,
                'dietary_preference': sp.dietary_preference if getattr(sp, 'show_dietary_preference', True) else '',
                'religion': sp.religion if getattr(sp, 'show_religion', True) else '',
                'political_leaning': sp.political_leaning if getattr(sp, 'show_political_leaning', True) else '',
                'ethnicity': sp.ethnicity if getattr(sp, 'show_ethnicity', True) else '',
                'explanation': ' · '.join(explanations) if explanations else 'shared interests',
            })

        geo = None
        if lat is not None and lng is not None:
            message = None
            if geo_auto:
                message = adaptive_message(radius_km, geo_density or 'sparse', geo_count_in_near or 0)
            geo = {
                'lat': lat, 'lng': lng, 'radius_km': radius_km, 'auto': geo_auto,
                'density': geo_density, 'count_in_near': geo_count_in_near,
                'message': message,
            }

        return Response({
            'success': True, 'data': items, 'message': 'OK', 'errors': None,
            'geo': geo,
            'pagination': {
                'count': paginator.page.paginator.count,
                'next': paginator.get_next_link(),
                'previous': paginator.get_previous_link(),
            } if paginator.page is not None else {'count': len(items), 'next': None, 'previous': None},
        })


def _ping_user_payload(profile):
    return {
        'username': profile.username,
        'display_name': profile.display_name,
        'avatar_url': profile.avatar_url or '',
    }


def _ping_thread_parts(ping):
    """(stored messages, replies_count, last_sender_id, has_initial_row).

    SendPing writes the initial message as a row; older pings have none, so
    the initial message is synthesized from ping.message/from_user and every
    stored row then counts as a reply. The synthesized initial counts as the
    from_user's turn for alternation either way.
    """
    stored = list(ping.messages.all())
    has_initial = bool(
        stored
        and stored[0].sender_id == ping.from_user_id
        and stored[0].body == ping.message
    )
    replies_count = len(stored) - 1 if has_initial else len(stored)
    last_sender_id = stored[-1].sender_id if stored else ping.from_user_id
    return stored, replies_count, last_sender_id, has_initial


def _ping_message_payload(ping, message=None, is_initial=False):
    if message is None:
        sender_profile = ping.from_user
        body = ping.message
        reply_status = ''
        created_at = ping.created_at
        message_id = None
        is_initial = True
    else:
        sender_profile = message.sender
        body = message.body
        reply_status = message.reply_status
        created_at = message.created_at
        message_id = message.id
    return {
        'id': str(message_id) if message_id is not None else None,
        'ping_id': str(ping.id),
        'sender_id': str(sender_profile.pk),
        'sender': _ping_user_payload(sender_profile),
        'sender_username': sender_profile.username,
        'body': body,
        'message': body,
        'reply_status': reply_status,
        'status': reply_status,
        'is_initial': bool(is_initial),
        'created_at': created_at.isoformat() if created_at else None,
    }


def _serialize_ping(ping, viewer=None):
    stored, replies_count, last_sender_id, has_initial = _ping_thread_parts(ping)
    messages = []
    if not has_initial:
        messages.append(_ping_message_payload(ping))
    for index, stored_message in enumerate(stored):
        messages.append(_ping_message_payload(
            ping, stored_message, is_initial=has_initial and index == 0,
        ))
    thread_full = replies_count >= MAX_PING_REPLIES
    can_reply = bool(
        viewer is not None
        and viewer.pk in (ping.from_user_id, ping.to_user_id)
        and not thread_full
        and last_sender_id != viewer.pk
    )
    return {
        'id': str(ping.id),
        'from_user': _ping_user_payload(ping.from_user),
        'to_user': _ping_user_payload(ping.to_user),
        'message': ping.message,
        'target_type': ping.target_type,
        'target_id': ping.target_id,
        'scheduled_at': ping.scheduled_at.isoformat() if ping.scheduled_at else None,
        'reply_status': ping.reply_status,
        'reply_message': ping.reply_message,
        'responded': bool(ping.responded),
        'responded_at': ping.responded_at.isoformat() if ping.responded_at else None,
        'created_at': ping.created_at.isoformat() if ping.created_at else None,
        'messages': messages,
        'replies_count': replies_count,
        'can_reply': can_reply,
        'thread_full': thread_full,
    }


def _get_ping(ping_id):
    try:
        pk = int(str(ping_id))
    except (TypeError, ValueError):
        return None
    return (
        AccountabilityPing.objects.filter(id=pk)
        .select_related('from_user', 'to_user')
        .prefetch_related(Prefetch('messages', queryset=PingMessage.objects.select_related('sender')))
        .first()
    )


def _ping_conflict(code, message_text):
    return Response({
        'success': False,
        'data': {'code': code},
        'code': code,
        'message': message_text,
        'errors': {'code': [code]},
        'pagination': None,
    }, status=status.HTTP_409_CONFLICT)


def _parse_ping_datetime(raw):
    """Parse an ISO date/datetime string; None when unparsable."""
    if raw is None or (isinstance(raw, str) and not raw.strip()):
        return None
    if hasattr(raw, 'isoformat') and not isinstance(raw, str):
        parsed = raw
    else:
        text = str(raw).strip()
        candidates = [text]
        if text.endswith('Z'):
            candidates.append(text[:-1] + '+00:00')
        parsed = None
        for candidate in candidates:
            parsed = parse_datetime(candidate)
            if parsed is not None:
                break
        if parsed is None:
            as_date = parse_date(text)
            if as_date is not None:
                from datetime import datetime, time as dt_time

                parsed = datetime.combine(as_date, dt_time.min)
        if parsed is None:
            return None
    if timezone.is_naive(parsed):
        parsed = timezone.make_aware(parsed, timezone.get_current_timezone())
    return parsed


def _ping_target_error(target_type, target_id, sender_profile):
    """Existence/access gate for a ping target.

    Returns ``(http_status, message)`` or ``(None, None)`` when the sender
    may ping about this target. The sender is the viewer for access purposes
    (mirroring countdowns' ``_routine_accessible``): owner, accepted
    accountability partner, or a routine/countdown whose visibility allows
    the sender to see it.
    """
    if target_type == 'routine':
        from apps.countdowns.models import Routine, RoutinePartner

        try:
            routine = Routine.objects.get(id=target_id)
        except Exception:  # noqa: BLE001 — bad/missing id is a 404, not a 500
            return status.HTTP_404_NOT_FOUND, 'Target not found.'
        partner = RoutinePartner.objects.filter(
            routine=routine, partner=sender_profile, status='accepted',
        ).exists()
        if routine.user_id == sender_profile.pk or partner or routine.visibility == 'public':
            return None, None
        return status.HTTP_403_FORBIDDEN, 'Not allowed.'
    if target_type == 'countdown':
        from apps.countdowns.models import CountdownPartner, UserCountdown

        try:
            countdown = UserCountdown.objects.get(id=target_id)
        except Exception:  # noqa: BLE001
            return status.HTTP_404_NOT_FOUND, 'Target not found.'
        if countdown.user_id == sender_profile.pk:
            return None, None
        if CountdownPartner.objects.filter(
            countdown=countdown, partner=sender_profile, status='accepted',
        ).exists():
            return None, None
        owner = countdown.user
        if countdown.visibility == 'public':
            return None, None
        is_buddy = BuddyRelationship.objects.filter(
            (db_models.Q(from_user=sender_profile, to_user=owner) |
             db_models.Q(from_user=owner, to_user=sender_profile)),
            status='confirmed',
        ).exists()
        if countdown.visibility == 'buddies' and is_buddy:
            return None, None
        if countdown.visibility == 'followers':
            is_follower = FollowRelationship.objects.filter(
                follower=sender_profile, followee=owner,
            ).exists()
            if is_follower or is_buddy:
                return None, None
        return status.HTTP_403_FORBIDDEN, 'Not allowed.'
    return None, None


class SendPingView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, username):
        target = get_object_or_404(Profile, username=username)
        user_profile = request.user.profile

        target_type = str(request.data.get('target_type') or '').strip().lower()
        valid_target_types = {value for value, _label in AccountabilityPing.TARGET_TYPE_CHOICES}
        if target_type and target_type not in valid_target_types:
            return Response({
                'success': False, 'data': None,
                'message': 'Invalid target_type.',
                'errors': {'target_type': ['Invalid choice.']}, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        target_id = str(request.data.get('target_id') or '').strip()[:64]

        scheduled_raw = None
        for key in ('scheduled_at', 'datetime'):
            if request.data.get(key) not in (None, ''):
                scheduled_raw = request.data.get(key)
                break
        # ``text`` is an alias some clients use: either the message text or
        # (when message is absent and it parses as a datetime) the schedule.
        text_raw = request.data.get('text')
        text_as_datetime = None
        if scheduled_raw is None and text_raw not in (None, ''):
            text_as_datetime = _parse_ping_datetime(text_raw)
            if text_as_datetime is not None and request.data.get('message') is None:
                scheduled_raw = text_raw
        scheduled_at = None
        if scheduled_raw not in (None, ''):
            scheduled_at = _parse_ping_datetime(scheduled_raw)
            if scheduled_at is None:
                return Response({
                    'success': False, 'data': None,
                    'message': 'Invalid scheduled_at.',
                    'errors': {'scheduled_at': ['Invalid datetime.']}, 'pagination': None,
                }, status=status.HTTP_400_BAD_REQUEST)

        is_buddy = BuddyRelationship.objects.filter(
            (db_models.Q(from_user=user_profile, to_user=target) |
             db_models.Q(from_user=target, to_user=user_profile)),
            status='confirmed',
        ).exists()

        if not is_buddy:
            return Response({
                'success': False, 'data': None,
                'message': 'You must be buddies to send a ping.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        error_status, error_message = _ping_target_error(
            target_type, target_id, user_profile,
        )
        if error_status is not None:
            return Response({
                'success': False, 'data': None,
                'message': error_message,
                'errors': None, 'pagination': None,
            }, status=error_status)

        # Throttle per (from, to, target_type, target_id) per day; a general
        # ping ('' or 'general', no target id) is still one per buddy per day.
        today_pings_qs = AccountabilityPing.objects.filter(
            from_user=user_profile,
            to_user=target,
            created_at__date=timezone.now().date(),
        )
        if target_type in ('', 'general'):
            today_pings_qs = today_pings_qs.filter(
                db_models.Q(target_type='') | db_models.Q(target_type='general'),
            )
        else:
            today_pings_qs = today_pings_qs.filter(
                target_type=target_type, target_id=target_id,
            )
        if today_pings_qs.count() >= 1:
            return Response({
                'success': False, 'data': None,
                'message': 'You can only send 1 accountability ping per buddy per day.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_429_TOO_MANY_REQUESTS)

        serializer_data = request.data
        if request.data.get('message') is None and text_raw not in (None, '') and text_as_datetime is None:
            serializer_data = {'message': text_raw}
        input_serializer = PingMessageSerializer(data=serializer_data)
        input_serializer.is_valid(raise_exception=True)
        ping = AccountabilityPing.objects.create(
            from_user=user_profile,
            to_user=target,
            message=input_serializer.validated_data.get('message', "How's your workout going? 💪")[:100],
            target_type=target_type,
            target_id=target_id,
            scheduled_at=scheduled_at,
        )
        # The initial thread message is a real row for new pings; older pings
        # without rows get a synthesized initial in _serialize_ping.
        PingMessage.objects.create(ping=ping, sender=user_profile, body=ping.message)

        from apps.notifications.tasks import create_notification
        create_notification.delay(
            str(target.user_id),
            'accountability_ping',
            f'{user_profile.display_name} pinged you! 💪',
            ping.message[:100],
            {
                'from_user_id': str(user_profile.user_id),
                'from_username': user_profile.username,
                'ping_id': str(ping.id),
                'target_type': ping.target_type,
                'target_id': ping.target_id,
                'scheduled_at': ping.scheduled_at.isoformat() if ping.scheduled_at else None,
                'destination': {'route': '/together'},
            },
        )

        return Response({
            'success': True,
            'data': {
                'ping_id': str(ping.id),
                'id': str(ping.id),
                'target_type': ping.target_type,
                'target_id': ping.target_id,
                'scheduled_at': ping.scheduled_at.isoformat() if ping.scheduled_at else None,
            },
            'message': f'Ping sent to @{target.username}!',
            'errors': None,
            'pagination': None,
        })


class MyPingsView(views.APIView):
    """GET /profiles/me/pings/?direction=received|sent&limit=50"""

    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        me = request.user.profile
        direction = str(request.query_params.get('direction') or 'received').strip().lower()
        try:
            limit = int(request.query_params.get('limit', 50))
        except (TypeError, ValueError):
            limit = 50
        limit = min(max(1, limit), 100)
        if direction == 'sent':
            qs = AccountabilityPing.objects.filter(from_user=me)
        else:
            qs = AccountabilityPing.objects.filter(to_user=me)
        qs = qs.select_related('from_user', 'to_user').prefetch_related(
            Prefetch('messages', queryset=PingMessage.objects.select_related('sender')),
        ).order_by('-created_at')[:limit]
        return Response({
            'success': True,
            'data': [_serialize_ping(ping, viewer=me) for ping in qs],
            'message': 'OK', 'errors': None, 'pagination': None,
        })


class PingRespondView(views.APIView):
    """POST /profiles/pings/<ping_id>/respond/ {status, message?}"""

    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, ping_id):
        ping = _get_ping(ping_id)
        if ping is None:
            return Response({
                'success': False, 'data': None, 'message': 'Ping not found.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_404_NOT_FOUND)
        responder = request.user.profile
        if ping.to_user_id != responder.pk:
            return Response({
                'success': False, 'data': None,
                'message': 'Only the recipient can respond to this ping.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        reply_status = str(
            request.data.get('status') or request.data.get('reply_status') or '',
        ).strip().lower()
        valid_statuses = {value for value, _label in AccountabilityPing.REPLY_STATUS_CHOICES}
        if reply_status not in valid_statuses:
            return Response({
                'success': False, 'data': None,
                'message': 'Invalid status.',
                'errors': {'status': ['Invalid choice.']}, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        reply_message = request.data.get('message')
        if reply_message is None:
            reply_message = request.data.get('reply_message') or ''
        ping.reply_status = reply_status
        ping.reply_message = str(reply_message)[:200]
        ping.responded = True
        ping.responded_at = timezone.now()
        ping.save(update_fields=[
            'reply_status', 'reply_message', 'responded', 'responded_at', 'updated_at',
        ])
        # Compat path: responding also appends a thread message, so the
        # thread view and the legacy fields never disagree.
        created_message = PingMessage.objects.create(
            ping=ping, sender=responder,
            body=ping.reply_message, reply_status=reply_status,
        )

        from apps.notifications.tasks import create_notification

        create_notification.delay(
            str(ping.from_user.user_id),
            'accountability_ping',
            f'{responder.display_name or responder.username} replied to your ping',
            ping.reply_message,
            {
                'event': 'ping_reply',
                'ping_id': str(ping.id),
                'reply_status': reply_status,
            },
        )

        ping.refresh_from_db()
        data = _serialize_ping(ping, viewer=responder)
        data['created_message'] = _ping_message_payload(ping, created_message)
        return Response({
            'success': True,
            'data': data,
            'message': 'Reply sent.', 'errors': None, 'pagination': None,
        })


class PingThreadMessagesView(views.APIView):
    """GET/POST /profiles/pings/<ping_id>/messages/ {body, status?}

    Either participant may post, but senders must alternate (the initial
    ping counts as the from_user's turn) and a thread holds at most
    MAX_PING_REPLIES replies. A receiver's message carrying a status also
    updates the ping's legacy reply_status/responded fields.
    """
    permission_classes = [permissions.IsAuthenticated]

    def _participant_ping(self, request, ping_id):
        ping = _get_ping(ping_id)
        if ping is None:
            return None, Response({
                'success': False, 'data': None, 'message': 'Ping not found.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_404_NOT_FOUND)
        viewer = request.user.profile
        if viewer.pk not in (ping.from_user_id, ping.to_user_id):
            return None, Response({
                'success': False, 'data': None, 'message': 'Not allowed.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)
        return ping, None

    def get(self, request, ping_id):
        ping, error = self._participant_ping(request, ping_id)
        if error is not None:
            return error
        return Response({
            'success': True,
            'data': _serialize_ping(ping, viewer=request.user.profile),
            'message': 'OK', 'errors': None, 'pagination': None,
        })

    def post(self, request, ping_id):
        ping, error = self._participant_ping(request, ping_id)
        if error is not None:
            return error
        viewer = request.user.profile

        body = str(request.data.get('body') or request.data.get('message') or '').strip()
        if not body:
            return Response({
                'success': False, 'data': None, 'message': 'A message body is required.',
                'errors': {'body': ['This field may not be blank.']}, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        reply_status = str(
            request.data.get('status') or request.data.get('reply_status') or '',
        ).strip().lower()
        valid_statuses = {value for value, _label in AccountabilityPing.REPLY_STATUS_CHOICES}
        if reply_status and reply_status not in valid_statuses:
            return Response({
                'success': False, 'data': None, 'message': 'Invalid status.',
                'errors': {'status': ['Invalid choice.']}, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        _stored, replies_count, last_sender_id, _has_initial = _ping_thread_parts(ping)
        if replies_count >= MAX_PING_REPLIES:
            return _ping_conflict('ping_thread_full', 'This ping thread is full.')
        if last_sender_id == viewer.pk:
            return _ping_conflict('ping_turn', 'Wait for the other person to reply.')

        message = PingMessage.objects.create(
            ping=ping, sender=viewer, body=body[:200], reply_status=reply_status,
        )

        if ping.to_user_id == viewer.pk and (reply_status or not ping.responded):
            # Receiver reply compat: keep the root fields clients already
            # read in sync (first receiver reply sets them; later receiver
            # statuses refresh them).
            if reply_status:
                ping.reply_status = reply_status
            ping.reply_message = body[:200]
            ping.responded = True
            ping.responded_at = timezone.now()
            ping.save(update_fields=[
                'reply_status', 'reply_message', 'responded', 'responded_at', 'updated_at',
            ])

        other = ping.from_user if viewer.pk == ping.to_user_id else ping.to_user
        from apps.notifications.tasks import create_notification

        create_notification.delay(
            str(other.user_id),
            'accountability_ping',
            f'{viewer.display_name or viewer.username} replied to your ping',
            body[:200],
            {
                'event': 'ping_message',
                'ping_id': str(ping.id),
                'reply_status': reply_status,
            },
        )

        ping.refresh_from_db()
        data = _serialize_ping(ping, viewer=viewer)
        data['created_message'] = _ping_message_payload(ping, message)
        return Response({
            'success': True, 'data': data,
            'message': 'Message sent.', 'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class ProfileRecommendationsView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def _base_qs(self, profile):
        from .models import RecommendationFeedback

        exclude_ids = {str(profile.user_id)}
        buddy_rel = BuddyRelationship.objects.filter(
            db_models.Q(from_user=profile) | db_models.Q(to_user=profile),
        )
        exclude_ids.update((str(pid) for pid in buddy_rel.values_list('from_user_id', flat=True)))
        exclude_ids.update((str(pid) for pid in buddy_rel.values_list('to_user_id', flat=True)))
        block_rel = BlockRelationship.objects.filter(
            db_models.Q(blocker=profile) | db_models.Q(blocked=profile),
        )
        exclude_ids.update((str(pid) for pid in block_rel.values_list('blocker_id', flat=True)))
        exclude_ids.update((str(pid) for pid in block_rel.values_list('blocked_id', flat=True)))
        exclude_ids.update(RecommendationFeedback.objects.filter(
            viewer=profile,
            feedback__in=('not_interested', 'irrelevant', 'already_connected'),
        ).values_list('target_id', flat=True))
        queryset = Profile.objects.filter(privacy_level='public').exclude(pk__in=list(exclude_ids))
        # A teen is never recommended an arbitrary adult as a buddy: only other
        # non-adults or verified professionals (coaching is a legitimate
        # relationship). Restricted labels still remove anyone reviewed out.
        if is_teen(profile.user):
            queryset = queryset.filter(
                db_models.Q(user__is_adult=False)
                | db_models.Q(role__in=['trainer', 'coach', 'practitioner', 'therapist'])
            )
        return queryset

    @staticmethod
    def _explanation(viewer, candidate, source):
        if (viewer.location_city and candidate.location_city
                and viewer.location_city.casefold() == candidate.location_city.casefold()):
            return {'code': 'same_city', 'text': f'Also training in {candidate.location_city}'}
        if candidate.role in ('trainer', 'practitioner'):
            label = 'trainer' if candidate.role == 'trainer' else 'health practitioner'
            return {'code': f'verified_{candidate.role}', 'text': f'Recommended {label}'}
        if source == 'ai':
            return {'code': 'fitness_match', 'text': 'Matches your fitness profile'}
        return {'code': 'popular_nearby', 'text': 'Popular in the BuddyUp Fit community'}

    def _result(self, request, profile, candidate, source, score=None):
        return {
            'profile': ProfileSerializer(candidate, context={'request': request}).data,
            'match_score': score,
            'explanation': self._explanation(profile, candidate, source),
        }

    def get(self, request):
        profile = request.user.profile
        try:
            limit = max(1, min(int(request.query_params.get('limit', 20)), 20))
        except (TypeError, ValueError):
            limit = 20
        ai_url = f'{settings.AI_SERVICE_URL}/api/v1/embeddings/match'
        matches = []
        try:
            resp = ai_post(
                ai_url,
                json={'profile_id': str(profile.user_id), 'top_k': 20},
                timeout=15,
            )
            resp.raise_for_status()
            matches = resp.json().get('matches', [])
        except Exception:  # noqa: BLE001
            matches = []

        base_qs = gate_for_teen(request, self._base_qs(profile), 'profiles.profile')

        def _interleave(profiles):
            groups = {'trainer': [], 'practitioner': [], 'regular': []}
            for p in profiles:
                key = p.role if p.role in groups else 'regular'
                groups[key].append(p)
            result = []
            while any(groups.values()):
                for key in ('trainer', 'practitioner', 'regular'):
                    if groups[key]:
                        result.append(groups[key].pop(0))
            return result

        if not matches:
            # AI unavailable — fall back to a popularity-ranked browse so the
            # Discover page can still surface recommended users automatically.
            # Interleave regular users with practitioners and trainers for a mix.
            from django.db.models import Count
            popular = list(
                base_qs.annotate(
                    follower_total=Count('followers', distinct=True),
                    post_total=Count('posts', distinct=True),
                ).order_by('-follower_total', '-post_total')[:60]
            )
            popular = _interleave(popular)[:limit]
            self._record_exposures(request, popular, source='fallback')
            return Response({
                'success': True,
                'data': [
                    self._result(request, profile, p, 'fallback')
                    for p in popular
                ],
                'message': 'OK',
                'errors': None,
                'pagination': None,
            })

        matched_ids = [m['profile_id'] for m in matches]

        profiles_qs = base_qs.filter(pk__in=matched_ids).select_related('user')

        profile_map = {str(p.user_id): p for p in profiles_qs}
        score_map = {m['profile_id']: m.get('score') for m in matches}
        ordered_profiles = [
            profile_map[m['profile_id']]
            for m in matches
            if m['profile_id'] in profile_map
        ]
        ordered_profiles = _interleave(ordered_profiles)[:limit]

        # Fill the tail with popularity-ranked public profiles. Without this a
        # brand-new profile (no AI embedding match yet) never appears in the
        # recommendations, so Discover only ever showed matched users.
        if len(ordered_profiles) < limit:
            from django.db.models import Count
            matched_pks = [p.pk for p in ordered_profiles]
            fill_qs = base_qs.exclude(pk__in=matched_pks)
            fill = list(
                fill_qs.annotate(
                    follower_total=Count('followers', distinct=True),
                    post_total=Count('posts', distinct=True),
                ).order_by('-follower_total', '-post_total')[:60]
            )
            fill = _interleave(fill)[: limit - len(ordered_profiles)]
            ordered_profiles = _interleave([*ordered_profiles, *fill])[:limit]

        self._record_exposures(request, ordered_profiles, source='ai')

        return Response({
            'success': True,
            'data': [
                self._result(request, profile, p, 'ai', score_map.get(str(p.user_id)))
                for p in ordered_profiles
            ],
            'message': 'OK',
            'errors': None,
            'pagination': None,
        })

    @staticmethod
    def _record_exposures(request, profiles, source):
        """Durable recommendation-exposure history (best-effort, never fatal)."""
        import uuid as uuid_mod
        try:
            from apps.analytics.models import AnalyticsEvent
            from apps.analytics.event_ingest import build_event_rows
            batch_id = str(uuid_mod.uuid4())
            events = [
                {
                    'event_name': 'recommendation.item_impression',
                    'object_type': 'profile',
                    'object_id': str(p.user_id),
                    'properties': {'batch_id': batch_id, 'rank': rank, 'source': source},
                    'consent': {'analytics': True},
                }
                for rank, p in enumerate(profiles, start=1)
            ]
            rows, _ = build_event_rows(events, actor_profile=request.user.profile)
            AnalyticsEvent.objects.bulk_create(rows)
        except Exception:  # noqa: BLE001 — exposure logging must never break serving
            pass


class ProfileRecommendationFeedbackView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        from rest_framework import serializers
        from .models import RecommendationFeedback

        class InputSerializer(serializers.Serializer):
            target_user_id = serializers.UUIDField()
            feedback = serializers.ChoiceField(choices=RecommendationFeedback.FEEDBACK_CHOICES)

        serializer = InputSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        target = get_object_or_404(Profile, user_id=serializer.validated_data['target_user_id'])
        if target == request.user.profile:
            return Response({
                'success': False, 'data': None, 'message': 'You cannot rate yourself.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        feedback, created = RecommendationFeedback.objects.get_or_create(
            viewer=request.user.profile,
            target=target,
            defaults={'feedback': serializer.validated_data['feedback'], 'history': [
                {'feedback': serializer.validated_data['feedback'], 'at': timezone.now().isoformat()},
            ]},
        )
        if not created and feedback.feedback != serializer.validated_data['feedback']:
            feedback.feedback = serializer.validated_data['feedback']
            feedback.history = [
                *(feedback.history or []),
                {'feedback': serializer.validated_data['feedback'], 'at': timezone.now().isoformat()},
            ]
            feedback.save(update_fields=['feedback', 'history', 'updated_at'])
        return Response({
            'success': True,
            'data': {
                'target_user_id': str(target.user_id),
                'feedback': feedback.feedback,
            },
            'message': 'Recommendation feedback recorded.',
            'errors': None,
            'pagination': None,
        }, status=status.HTTP_201_CREATED if created else status.HTTP_200_OK)


class DiscoverTrendingView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        from django.db.models import Count
        from apps.feed.models import FeedPost
        from apps.feed.serializers import FeedPostSerializer
        from apps.marketplace.models import DiscountCode, MarketplaceEvent
        from apps.marketplace.serializers import DiscountCodeSerializer, MarketplaceEventSerializer
        from apps.messaging.serializers import ConversationSerializer

        mature_allowed = request_can_access_mature(request)

        now = timezone.now()
        since = now - timezone.timedelta(days=7)

        # Trending hashtags aggregated from recent posts' tags.
        tag_counts = {}
        recent_tags = FeedPost.objects.filter(
            created_at__gte=since,
            moderation_status='clean',
        ).exclude(
            db_models.Q(tags=[]) | db_models.Q(tags__isnull=True),
        )
        if not mature_allowed:
            recent_tags = recent_tags.exclude(content_rating='mature')
        recent_tags = recent_tags.values_list('tags', flat=True)[:1000]
        for tags in recent_tags:
            for tag in (tags or []):
                t = str(tag).lower().lstrip('#')
                if t:
                    tag_counts[t] = tag_counts.get(t, 0) + 1
        trending_hashtags = [
            {'tag': tag, 'count': count}
            for tag, count in sorted(tag_counts.items(), key=lambda kv: kv[1], reverse=True)[:10]
        ]

        # Trending posts ranked by engagement.
        trending_posts_qs = FeedPost.objects.filter(
            created_at__gte=since,
            moderation_status='clean',
            visibility='public',
        )
        if not mature_allowed:
            trending_posts_qs = trending_posts_qs.exclude(content_rating='mature')
        trending_posts_qs = trending_posts_qs.select_related('author', 'gym_tag').annotate(
            engagement=(
                Count('reactions', distinct=True)
                + Count('comments', distinct=True)
                + Count('reposts', distinct=True)
                + db_models.F('view_count')
            ),
        ).order_by('-engagement', '-created_at')[:10]
        trending_posts = FeedPostSerializer(trending_posts_qs, many=True, context={'request': request}).data

        # Trending offers: most-used active discount codes + free upcoming events.
        trending_offers = []
        active_codes = DiscountCode.objects.filter(
            is_active=True,
            is_retired=False,
        ).filter(
            db_models.Q(valid_until__isnull=True) | db_models.Q(valid_until__gte=now),
        ).select_related('creator').order_by('-times_used', '-share_count')[:5]
        for code in active_codes:
            trending_offers.append({
                'type': 'discount_code',
                'data': DiscountCodeSerializer(code, context={'request': request}).data,
            })

        free_events = MarketplaceEvent.objects.filter(
            is_free=True,
            is_published=True,
            is_draft=False,
            is_cancelled=False,
            start_datetime__gte=now,
        )
        if not mature_allowed:
            free_events = free_events.exclude(content_rating='mature')
        free_events = free_events.select_related('creator').order_by('-attendee_count', 'start_datetime')[:5]
        for event in free_events:
            trending_offers.append({
                'type': 'free_event',
                'data': MarketplaceEventSerializer(event, context={'request': request}).data,
            })

        # Trending discussions: posts with the most comments in the window.
        discussions_qs = FeedPost.objects.filter(
            created_at__gte=since,
            moderation_status='clean',
            visibility='public',
        )
        if not mature_allowed:
            discussions_qs = discussions_qs.exclude(content_rating='mature')
        trending_discussions = FeedPostSerializer(
            discussions_qs.select_related('author', 'gym_tag')
            .annotate(comment_total=Count('comments', distinct=True))
            .filter(comment_total__gt=0)
            .order_by('-comment_total', '-created_at')[:8],
            many=True,
            context={'request': request},
        ).data

        # Trending communities by recent public post activity.
        from apps.messaging.models import Conversation
        trending_communities = Conversation.objects.filter(
            is_community=True, is_public=True,
        ).annotate(
            recent_posts=Count('community_posts', distinct=True),
        ).order_by('-recent_posts', '-last_message_at')[:8]
        communities_data = ConversationSerializer(trending_communities, many=True, context={'request': request}).data

        # Upcoming lives (public).
        from apps.lives.models import BuddyLive
        upcoming_lives = BuddyLive.objects.filter(
            status__in=('scheduled', 'live'),
        ).exclude(content_rating='mature') if hasattr(BuddyLive, 'content_rating') else             BuddyLive.objects.filter(status__in=('scheduled', 'live'))
        lives_data = []
        try:
            from apps.lives.serializers import BuddyLiveSerializer
            upcoming_lives = list(upcoming_lives.select_related('host').order_by('start_time')[:8])
            lives_data = BuddyLiveSerializer(upcoming_lives, many=True, context={'request': request}).data
        except Exception:  # noqa: BLE001 — lives section degrades gracefully
            pass

        # Trending meal plans (published, top-rated/purchased).
        from apps.marketplace.models import MealPlan
        meal_plans = MealPlan.objects.filter(
            is_published=True, visibility='public',
        ).order_by('-purchase_count', '-average_rating')[:8]
        try:
            from apps.marketplace.serializers import MealPlanSerializer as _MPS
            meal_plans_data = _MPS(meal_plans, many=True, context={'request': request}).data
        except Exception:  # noqa: BLE001
            meal_plans_data = []

        # Challenges: events tagged/keyworded as challenges or competitions.
        challenge_events = MarketplaceEvent.objects.filter(
            is_published=True, is_draft=False, is_cancelled=False,
            start_datetime__gte=now,
        )
        challenge_q = (
            db_models.Q(title__icontains='challenge')
            | db_models.Q(title__icontains='competition')
            | db_models.Q(category='challenge')
            | db_models.Q(category='competition')
        )
        if not mature_allowed:
            challenge_events = challenge_events.exclude(content_rating='mature')
        challenges_data = MarketplaceEventSerializer(
            challenge_events.filter(challenge_q)
            .select_related('creator').order_by('-attendee_count', 'start_datetime')[:8],
            many=True,
            context={'request': request},
        ).data

        return Response({
            'success': True,
            'data': {
                'hashtags': trending_hashtags,
                'posts': trending_posts,
                'discussions': trending_discussions,
                'communities': communities_data,
                'lives': lives_data,
                'meal_plans': meal_plans_data,
                'challenges': challenges_data,
                'offers': trending_offers,
            },
            'message': 'OK',
            'errors': None,
            'pagination': None,
        })


def _page_limit_params(request, default_limit=20, max_limit=100):
    """Parse ?page=&limit= for profile post/repost walls (limit clamped)."""
    try:
        page = int(request.query_params.get('page', 1))
    except (TypeError, ValueError):
        page = 1
    try:
        limit = int(request.query_params.get('limit', default_limit))
    except (TypeError, ValueError):
        limit = default_limit
    page = max(1, page)
    limit = min(max(1, limit), max_limit)
    return page, limit


def _page_limit_payload(total, page, limit):
    return {
        'count': total,
        'page': page,
        'page_size': limit,
        'has_next': page * limit < total,
        'has_previous': page > 1,
    }


class UserPostsView(views.APIView):
    permission_classes = [permissions.AllowAny]

    def get(self, request, username):
        profile = get_object_or_404(Profile, username=username)
        from apps.feed.models import Post
        from apps.feed.serializers import PostSerializer
        from apps.moderation.visibility import (
            VIS_HIDDEN, VIS_TOMBSTONE, takedown_map, tombstone_payload, visibility_for,
        )

        viewer = request.user if request.user.is_authenticated else None
        viewer_profile = viewer.profile if viewer else None
        page, limit = _page_limit_params(request)

        # Private account: the whole post wall collapses for non-buddies.
        if profile.privacy_level == 'private' and (
            viewer_profile is None
            or viewer_profile.user_id != profile.user_id
        ):
            from apps.profiles.models import BuddyRelationship
            from django.db.models import Q as _Q
            is_buddy = BuddyRelationship.objects.filter(
                (_Q(from_user_id=viewer_profile.user_id) & _Q(to_user_id=profile.user_id))
                | (_Q(from_user_id=profile.user_id) & _Q(to_user_id=viewer_profile.user_id)),
                status='confirmed',
            ).exists() if viewer_profile else False
            if not is_buddy:
                return Response({
                    'success': True, 'data': [],
                    'message': 'This profile is private.',
                    'errors': None,
                    'pagination': _page_limit_payload(0, page, limit),
                })

        # Apply the same per-post visibility gates as the feed.
        from apps.feed.views import _audience_q
        if viewer_profile:
            qs = Post.objects.filter(author=profile, is_deleted=False).filter(_audience_q(viewer_profile)).order_by('-created_at')
        else:
            qs = Post.objects.filter(author=profile, is_deleted=False, visibility='public', author__privacy_level='public').order_by('-created_at')

        # This endpoint filters `is_deleted` but never `moderation_status`, so a
        # moderated-away post was still served here in full -- body and media --
        # on the author's public profile. Moderation removed it from the feed and
        # left it fully readable one page over.
        #
        # Now: staff and the author keep seeing it (with the tombstone attached),
        # and everyone else gets an empty row in its place rather than nothing,
        # so a viewer can tell "taken down" from "never existed".
        total = qs.count()
        page_qs = qs[(page - 1) * limit: page * limit]

        rows = []
        if page_qs:
            page_posts = list(page_qs)
            takedowns = takedown_map('feed.post', [p.id for p in page_posts])
            serializer = PostSerializer(page_posts, many=True, context={'request': request})
            for post, data in zip(page_posts, serializer.data):
                takedown = takedowns.get(str(post.id))
                visibility = visibility_for(viewer=viewer, creator=profile, takedown=takedown)
                if visibility == VIS_HIDDEN:
                    continue
                if visibility == VIS_TOMBSTONE:
                    rows.append({
                        'id': str(post.id),
                        'is_taken_down': True,
                        'tombstone': tombstone_payload(takedown),
                    })
                else:
                    data['tombstone'] = tombstone_payload(takedown) if takedown else None
                    rows.append(data)

        return Response({
            'success': True, 'data': rows,
            'message': 'OK', 'errors': None,
            'pagination': _page_limit_payload(total, page, limit),
        })


class UserRepostsView(views.APIView):
    """GET /profiles/<username>/reposts/?page=&limit=

    The posts ``username`` reposted (PostRepost log rows), newest repost
    first. Each row is the serialized original post with repost metadata
    injected; privacy, audience and moderation exactly mirror UserPostsView.
    """

    permission_classes = [permissions.AllowAny]

    def get(self, request, username):
        profile = get_object_or_404(Profile, username=username)
        from apps.feed.models import Post, PostRepost
        from apps.feed.serializers import PostSerializer
        from apps.moderation.visibility import (
            VIS_HIDDEN, VIS_TOMBSTONE, takedown_map, tombstone_payload, visibility_for,
        )

        viewer = request.user if request.user.is_authenticated else None
        viewer_profile = viewer.profile if viewer else None
        page, limit = _page_limit_params(request)

        # Same private-account gate as the post wall.
        if profile.privacy_level == 'private' and (
            viewer_profile is None
            or viewer_profile.user_id != profile.user_id
        ):
            from apps.profiles.models import BuddyRelationship
            from django.db.models import Q as _Q
            is_buddy = BuddyRelationship.objects.filter(
                (_Q(from_user_id=viewer_profile.user_id) & _Q(to_user_id=profile.user_id))
                | (_Q(from_user_id=profile.user_id) & _Q(to_user_id=viewer_profile.user_id)),
                status='confirmed',
            ).exists() if viewer_profile else False
            if not is_buddy:
                return Response({
                    'success': True, 'data': [],
                    'message': 'This profile is private.',
                    'errors': None,
                    'pagination': _page_limit_payload(0, page, limit),
                })

        qs = (
            PostRepost.objects.filter(
                profile=profile, is_deleted=False, post__is_deleted=False,
            )
            .select_related('post', 'post__author', 'profile', 'gym')
            .order_by('-created_at')
        )
        if viewer_profile:
            # _audience_q carries OuterRefs against Post, so intersect on the
            # (already reposter-bounded) candidate post ids instead of
            # nesting it as a subquery under PostRepost.
            from apps.feed.views import _audience_q

            candidate_ids = list(qs.values_list('post_id', flat=True))
            visible_ids = list(
                Post.objects.filter(id__in=candidate_ids, is_deleted=False)
                .filter(_audience_q(viewer_profile))
                .values_list('id', flat=True)
            )
            qs = qs.filter(post_id__in=visible_ids)
        else:
            qs = qs.filter(
                post__visibility='public', post__author__privacy_level='public',
            )

        total = qs.count()
        page_rows = list(qs[(page - 1) * limit: page * limit])

        rows = []
        if page_rows:
            posts = [row.post for row in page_rows]
            takedowns = takedown_map('feed.post', [p.id for p in posts])
            serializer = PostSerializer(posts, many=True, context={'request': request})
            for repost, post, data in zip(page_rows, posts, serializer.data):
                takedown = takedowns.get(str(post.id))
                visibility = visibility_for(viewer=viewer, creator=post.author, takedown=takedown)
                if visibility == VIS_HIDDEN:
                    continue
                reposted_by = {
                    'username': repost.profile.username,
                    'display_name': repost.profile.display_name,
                    'avatar_url': absolute_media_url(request, repost.profile.avatar_url or ''),
                    'user_id': str(repost.profile.user_id),
                }
                gym_payload = None
                if repost.gym_id:
                    gym_payload = {'id': str(repost.gym.id), 'name': repost.gym.name}
                if visibility == VIS_TOMBSTONE:
                    rows.append({
                        'id': str(post.id),
                        'is_taken_down': True,
                        'tombstone': tombstone_payload(takedown),
                        'reposted_by': reposted_by,
                        'reposted_at': repost.created_at.isoformat() if repost.created_at else None,
                        'gym': gym_payload,
                    })
                else:
                    row_data = dict(data)
                    row_data['tombstone'] = tombstone_payload(takedown) if takedown else None
                    row_data['reposted_by'] = reposted_by
                    row_data['reposted_at'] = (
                        repost.created_at.isoformat() if repost.created_at else None
                    )
                    row_data['gym'] = gym_payload
                    rows.append(row_data)

        return Response({
            'success': True, 'data': rows,
            'message': 'OK', 'errors': None,
            'pagination': _page_limit_payload(total, page, limit),
        })


class UserSharedContentView(views.APIView):
    """GET /profiles/<username>/shared/?kind=countdowns|routines|activities

    Visitor-facing tabs behind profile Activities / Countdowns / Routines.
    Visibility is enforced here, per object, not left to the client:
    owner sees all own; public is visible to anyone (profile privacy still
    gates private accounts); followers requires a FollowRelationship;
    buddies requires a confirmed BuddyRelationship; private is owner-only.
    Activities have no visibility field of their own, so only activities
    linked from a post the viewer may see are returned.
    """
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, username):
        from django.db.models import Q as _Q

        from apps.profiles.models import BuddyRelationship, FollowRelationship

        profile = get_object_or_404(Profile, username=username)
        viewer = request.user.profile
        is_owner = viewer.user_id == profile.user_id

        def _is_buddy():
            return BuddyRelationship.objects.filter(
                (_Q(from_user_id=viewer.user_id) & _Q(to_user_id=profile.user_id))
                | (_Q(from_user_id=profile.user_id) & _Q(to_user_id=viewer.user_id)),
                status='confirmed',
            ).exists()

        def _is_follower():
            return FollowRelationship.objects.filter(
                follower=viewer, followee=profile,
            ).exists()

        if profile.privacy_level == 'private' and not is_owner and not _is_buddy():
            return Response({
                'success': True, 'data': [],
                'message': 'This profile is private.',
                'errors': None, 'pagination': None,
            })

        def _allowed(visibility):
            if is_owner:
                return True
            if visibility == 'public':
                return True
            if visibility == 'followers':
                return _is_follower() or _is_buddy()
            if visibility == 'buddies':
                return _is_buddy()
            return False

        kind = request.query_params.get('kind', 'countdowns')
        if kind == 'countdowns':
            from apps.countdowns.models import UserCountdown
            from apps.countdowns.serializers import UserCountdownSerializer

            qs = UserCountdown.objects.filter(user=profile, is_active=True)
            rows = [c for c in qs if _allowed(c.visibility)]
            data = UserCountdownSerializer(rows, many=True).data
        elif kind == 'routines':
            from apps.countdowns.models import Routine
            from apps.countdowns.serializers import RoutineSerializer

            qs = Routine.objects.filter(user=profile, is_active=True)
            rows = [r for r in qs if _allowed(r.visibility)]
            data = RoutineSerializer(rows, many=True).data
        elif kind == 'activities':
            from apps.feed.models import Post
            from apps.feed.views import _audience_q

            if hasattr(Post, 'source_activity'):
                activity_ids = (
                    Post.objects.filter(author=profile, is_deleted=False)
                    .filter(_audience_q(viewer))
                    .exclude(source_activity__isnull=True)
                    .values_list('source_activity_id', flat=True)
                )
            else:
                activity_ids = []
            from apps.analytics.models import ActivityRecord

            qs = ActivityRecord.objects.filter(user=profile, id__in=list(activity_ids)[:50])
            data = [{
                'id': str(a.id),
                'activity_type': a.activity_type,
                'source': a.source,
                'started_at': a.started_at.isoformat() if a.started_at else None,
                'duration_seconds': a.duration_seconds,
                'distance_meters': a.distance_meters,
                'avg_pace': a.avg_pace,
                'calories_burned': a.calories_burned,
                'steps': a.steps,
                'notes': a.notes,
            } for a in qs]
        else:
            return Response({
                'success': False, 'data': None,
                'message': 'kind must be countdowns, routines or activities.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        return Response({
            'success': True, 'data': data,
            'message': 'OK', 'errors': None,
            'pagination': {'count': len(data)},
        })


class PresenceStatusView(views.APIView):
    """
    POST /api/profiles/presence/
    Body: { "user_ids": ["uuid1", "uuid2", ...] }
    Returns online status and last_seen for each requested user.
    """
    permission_classes = [permissions.IsAuthenticated]
    http_method_names = ['post', 'options', 'head']

    def options(self, request, *args, **kwargs):
        return Response(status=200)

    def post(self, request):
        from django.core.cache import cache
        user_ids = request.data.get('user_ids', [])
        if not isinstance(user_ids, list):
            return Response({'success': False, 'data': None, 'message': 'user_ids must be a list.',
                             'errors': None, 'pagination': None}, status=status.HTTP_400_BAD_REQUEST)

        profiles = Profile.objects.filter(user_id__in=user_ids).values('user_id', 'last_seen', 'show_active_status')
        incognito_ids = {
            str(i) for i in BuddySearchProfile.objects.filter(
                profile_id__in=user_ids, incognito=True,
            ).values_list('profile_id', flat=True)
        }
        result = {}
        for p in profiles:
            uid = str(p['user_id'])
            visible = p['show_active_status'] and uid not in incognito_ids
            is_online = bool(cache.get(f'user_online_{uid}')) if visible else False
            last_seen = p['last_seen'].isoformat() if p['last_seen'] else None
            result[uid] = {
                'online': is_online,
                'last_seen': last_seen if visible else None,
            }

        return Response({'success': True, 'data': result, 'message': 'OK', 'errors': None, 'pagination': None})


class CheckUsernameView(views.APIView):
    """Live username availability for onboarding / edit-profile forms."""
    permission_classes = [permissions.IsAuthenticated]
    throttle_scope = 'username_check'

    def get(self, request):
        import re
        username = str(request.query_params.get('username', '')).strip().lower()
        if not username:
            return Response({
                'success': True, 'data': {'available': False, 'reason': 'required'},
                'message': 'Username required.', 'errors': None, 'pagination': None,
            })
        if not re.fullmatch(r'[a-z0-9_]{3,30}', username):
            return Response({
                'success': True, 'data': {'available': False, 'reason': 'invalid'},
                'message': '3–30 characters; letters, numbers and underscores only.',
                'errors': None, 'pagination': None,
            })
        taken = Profile.objects.filter(username__iexact=username).exclude(
            user_id=request.user.profile.user_id,
        ).exists()
        return Response({
            'success': True,
            'data': {'available': not taken, 'reason': 'taken' if taken else None},
            'message': 'Available.' if not taken else 'Already taken.',
            'errors': None, 'pagination': None,
        })


class ChangeUsernameView(views.APIView):
    """Deliberate username change with an anti-abuse throttle (3/day).

    Kept separate from generic profile PATCH so rate limiting and auditing
    can't be bypassed by pushing `username` through the regular update.
    """
    permission_classes = [permissions.IsAuthenticated]
    throttle_scope = 'username_change'

    def post(self, request):
        import re
        username = str(request.data.get('username', '')).strip().lower()
        if not re.fullmatch(r'[a-z0-9_]{3,30}', username):
            return Response({
                'success': False, 'data': None,
                'message': 'Usernames are 3–30 characters: letters, numbers and underscores only.',
                'errors': {'username': ['Invalid format.']}, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        profile = request.user.profile
        if username == profile.username:
            return Response({
                'success': True, 'data': ProfileSerializer(profile, context={'request': request}).data,
                'message': 'Username unchanged.', 'errors': None, 'pagination': None,
            })
        if Profile.objects.filter(username__iexact=username).exists():
            return Response({
                'success': False, 'data': None,
                'message': 'That username is already taken.',
                'errors': {'username': ['Already taken.']}, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        profile.username = username
        profile.save(update_fields=['username'])
        return Response({
            'success': True, 'data': ProfileSerializer(profile, context={'request': request}).data,
            'message': 'Username updated.', 'errors': None, 'pagination': None,
        })
