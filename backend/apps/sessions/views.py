from django.shortcuts import get_object_or_404
from django.db import connection, models as db_models, transaction
from django.core.exceptions import ValidationError
from django.utils import timezone
from datetime import timedelta

from rest_framework import views, permissions, status
from rest_framework.response import Response

# Safe at module scope: apps.moderation.visibility imports no models.
from apps.moderation.visibility import hide_taken_down
from apps.moderation.teen_safety import gate_for_teen
from common.pagination import CursorPagination
from .models import (
    TrainerProfile, Availability, AvailabilityException, BookingSession, Review,
    AsyncProgramme, ProgrammeWeek, ProgrammeEnrollment,
)
from .serializers import (
    TrainerProfileSerializer, AvailabilitySerializer,
    AvailabilityExceptionSerializer,
    BookingSerializer, CreateBookingSerializer,
    ReviewSerializer, ProgrammeSerializer,
    ProgrammeWeekSerializer, ProgrammeEnrollmentSerializer,
    BookingActionSerializer, AvailabilityCreateSerializer, ReviewCreateSerializer,
)
from apps.guardians.services import guardian_blocks_spends
from apps.profiles.models import Profile
from apps.wallet.utils import hold_artifacts, release_held_refund, release_held_to_party
from apps.wallet.models import ArtifactTransaction

#: Roles shown in the trainer directory. `tab=` narrows to one of these;
#: absent means all four.
TRAINER_DIRECTORY_ROLES = ['trainer', 'coach', 'practitioner', 'therapist']
#: verification_status values that certify a directory professional.
CERTIFIED_VERIFICATION_STATUSES = ['trainer', 'coach', 'practitioner', 'therapist']
#: Default search radius (km) for nearby=true when radius_km is omitted.
DEFAULT_NEARBY_RADIUS_KM = 10.0


class TrainerListView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        specialty = request.query_params.get('specialty', '')
        location = request.query_params.get('location', '').strip()
        verified_only = request.query_params.get('verified') == 'true'
        certified_only = request.query_params.get('certified') == 'true'
        endorsed_only = request.query_params.get('endorsed') == 'true'
        virtual_only = request.query_params.get('virtual') == 'true'
        mobile_only = request.query_params.get('mobile') == 'true'
        gym_handle = request.query_params.get('gym', '').strip()
        tab = (request.query_params.get('tab') or '').strip().lower()
        nearby_only = request.query_params.get('nearby') == 'true'
        try:
            min_rating = float(request.query_params.get('min_rating', '') or 0)
        except (TypeError, ValueError):
            min_rating = 0

        nearby_lat = nearby_lng = None
        nearby_radius_km = DEFAULT_NEARBY_RADIUS_KM
        nearby_coords_valid = False
        if nearby_only:
            try:
                nearby_lat = float(request.query_params.get('lat'))
                nearby_lng = float(
                    request.query_params.get('lng')
                    or request.query_params.get('lon')
                    or request.query_params.get('longitude')
                )
                nearby_coords_valid = True
            except (TypeError, ValueError):
                nearby_lat = nearby_lng = None
            try:
                if str(request.query_params.get('radius_km') or '').strip() != '':
                    nearby_radius_km = float(request.query_params.get('radius_km'))
            except (TypeError, ValueError):
                nearby_radius_km = DEFAULT_NEARBY_RADIUS_KM
            if nearby_radius_km < 0:
                nearby_radius_km = 0

        qs = TrainerProfile.objects.filter(
            profile__role__in=TRAINER_DIRECTORY_ROLES,
        ).select_related('profile', 'serving_gym', 'serving_venue')
        if tab:
            if tab in TRAINER_DIRECTORY_ROLES:
                qs = qs.filter(profile__role=tab)
            else:
                qs = qs.none()
        # A taken-down trainer profile -- an unverified practitioner advertising
        # treatments they are not licensed for -- must leave the directory.
        qs = hide_taken_down(qs, 'sessions.trainer_profile', viewer=request.user)[0]
        # Teen accounts get the same restricted-content pipeline as the other
        # discovery surfaces; the label is keyed by the profile uuid.
        qs = gate_for_teen(request, qs, 'profiles.profile', field='profile_id')
        if location:
            qs = qs.filter(
                db_models.Q(profile__location_city__icontains=location)
                | db_models.Q(profile__location_country__icontains=location)
            )
        if verified_only or certified_only:
            qs = qs.filter(profile__verification_status__in=CERTIFIED_VERIFICATION_STATUSES)
        if endorsed_only:
            from apps.gyms.models import GymTrainerEndorsement
            qs = qs.filter(db_models.Exists(
                GymTrainerEndorsement.objects.filter(
                    trainer=db_models.OuterRef('profile'), is_active=True,
                )
            ))
        if min_rating > 0:
            qs = qs.filter(average_rating__gte=min_rating)
        # JSONField `contains` lookups exist only on PostgreSQL/MySQL; the
        # SQLite test database falls back to in-Python filtering.
        json_contains = connection.vendor in ('postgresql', 'mysql')
        remote_types = ['1on1_live', 'group_live', 'async', 'nutrition']
        remote_sql = db_models.Q(is_virtual=True)
        for remote_type in remote_types:
            remote_sql |= db_models.Q(session_types__contains=[remote_type])
        mobile_sql = db_models.Q(is_mobile=True) | db_models.Q(session_types__contains=['in_person'])
        offers_remote = offers_mobile = None
        if not json_contains:
            def offers_remote(t):
                return t.is_virtual or any(vt in (t.session_types or []) for vt in remote_types)

            def offers_mobile(t):
                return t.is_mobile or 'in_person' in (t.session_types or [])
        if virtual_only:
            if json_contains:
                qs = qs.filter(remote_sql)
        if mobile_only:
            if json_contains:
                qs = qs.filter(mobile_sql)
        if gym_handle:
            from apps.gyms.models import GymMembership
            trainer_ids = GymMembership.objects.filter(
                gym__handle__iexact=gym_handle, role='trainer',
                subscription_active=True,
            ).values_list('member__trainer_profile__id', flat=True)
            qs = qs.filter(
                db_models.Q(id__in=trainer_ids)
                | db_models.Q(serving_gym__handle__iexact=gym_handle)
            )
        # Order while qs is still a QuerySet (before any Python list filter
        # turns it into a plain list below).
        qs = qs.order_by('-average_rating', '-review_count')
        if not json_contains:
            if virtual_only and offers_remote:
                qs = [t for t in qs if offers_remote(t)]
            if mobile_only and offers_mobile:
                qs = [t for t in qs if offers_mobile(t)]
        if specialty:
            qs = [t for t in qs if specialty in (t.specialties or [])]

        serializer_context = {}
        if nearby_only:
            if not nearby_coords_valid:
                qs = []
            else:
                from common.geo import haversine_km

                def _effective_coords(t):
                    venue = getattr(t, 'serving_venue', None)
                    if venue is not None and venue.latitude is not None and venue.longitude is not None:
                        return float(venue.latitude), float(venue.longitude)
                    if t.latitude is not None and t.longitude is not None:
                        return float(t.latitude), float(t.longitude)
                    return None

                distance_by_id = {}
                nearby_qs = []
                for t in qs:
                    coords = _effective_coords(t)
                    if coords is None:
                        continue
                    dist = haversine_km(nearby_lat, nearby_lng, coords[0], coords[1])
                    if dist <= nearby_radius_km:
                        distance_by_id[str(t.id)] = dist
                        nearby_qs.append(t)
                qs = nearby_qs
                serializer_context = {
                    'nearby_lat': nearby_lat,
                    'nearby_lng': nearby_lng,
                    'distance_km_by_trainer_id': distance_by_id,
                    'nearby_radius_km': nearby_radius_km,
                }

        serializer = TrainerProfileSerializer(qs, many=True, context=serializer_context)
        return Response({
            'success': True, 'data': serializer.data, 'message': 'OK',
            'errors': None, 'pagination': None,
        })


class TrainerDetailView(views.APIView):
    permission_classes = [permissions.AllowAny]

    def get(self, request, username):
        profile = get_object_or_404(Profile, username=username, role__in=TRAINER_DIRECTORY_ROLES)
        trainer, _ = TrainerProfile.objects.get_or_create(profile=profile)
        serializer = TrainerProfileSerializer(trainer)
        return Response({
            'success': True, 'data': serializer.data, 'message': 'OK',
            'errors': None, 'pagination': None,
        })

    def patch(self, request, username):
        profile = get_object_or_404(Profile, username=username, user_id=request.user.id)
        trainer, _ = TrainerProfile.objects.get_or_create(profile=profile)
        allowed = ['specialties', 'certifications', 'languages', 'session_types', 'pricing',
                   'is_mobile', 'is_virtual', 'intro_video_url', 'latitude', 'longitude']
        for k in allowed:
            if k in request.data:
                setattr(trainer, k, request.data[k])
        trainer.save(update_fields=[k for k in allowed if k in request.data])
        return Response({
            'success': True,
            'data': TrainerProfileSerializer(trainer).data,
            'message': 'Trainer profile updated.',
            'errors': None, 'pagination': None,
        })


class TrainerAnalyticsView(views.APIView):
    """Experience, portfolio and client outcomes for one professional.

    Public numbers (gyms served, sessions, categories, lives, rating) are what
    a viewer needs to trust the profile. Retention, conversion and revenue are
    only returned to the professional themselves and to staff.
    """

    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, username):
        profile = get_object_or_404(
            Profile, username=username, role__in=TRAINER_DIRECTORY_ROLES,
        )
        trainer = get_object_or_404(TrainerProfile, profile=profile)
        is_self = request.user.profile.user_id == profile.user_id
        full = is_self or request.user.is_staff

        from apps.gyms.models import GymMembership
        now = timezone.now()
        memberships = (
            GymMembership.objects.filter(member=profile, subscription_active=True)
            .select_related('gym')
            .order_by('created_at')
        )
        gyms = [
            {
                'id': str(m.gym_id), 'name': m.gym.name, 'handle': m.gym.handle,
                'role': m.role, 'since': m.created_at.isoformat(),
                'days': max(0, (now - m.created_at).days),
            }
            for m in memberships
        ]

        bookings = BookingSession.objects.filter(trainer=profile)
        completed = bookings.filter(status='completed')
        clients = set(completed.values_list('client_id', flat=True))
        repeat_clients = (
            completed.values('client_id')
            .annotate(n=db_models.Count('id'))
            .filter(n__gt=1)
            .count()
        )
        categories = [
            {'activity': row['activity'] or 'general', 'sessions': row['n']}
            for row in completed.values('activity')
            .annotate(n=db_models.Count('id'))
            .order_by('-n')[:12]
        ]

        from apps.lives.models import BuddyLive
        lives_hosted = BuddyLive.objects.filter(host=profile).count()

        data = {
            'username': profile.username,
            'professional_role': profile.role,
            'verification_status': profile.verification_status,
            'gyms': gyms,
            'gyms_served': len(gyms),
            'member_for_days': sum(g['days'] for g in gyms),
            'sessions_completed': completed.count(),
            'sessions_total': bookings.count(),
            'categories': categories,
            'lives_hosted': lives_hosted,
            'average_rating': trainer.average_rating,
            'review_count': trainer.review_count,
        }
        if full:
            revenue = {}
            for fee in completed.values_list('artifact_fee', flat=True):
                if isinstance(fee, dict):
                    for artifact, qty in fee.items():
                        try:
                            revenue[artifact] = revenue.get(artifact, 0) + int(qty or 0)
                        except (TypeError, ValueError):
                            continue
            data['clients_total'] = len(clients)
            data['clients_repeat'] = repeat_clients
            data['retention_rate'] = (
                round(repeat_clients / len(clients), 4) if clients else 0.0
            )
            data['completion_rate'] = (
                round(completed.count() / bookings.count(), 4)
                if bookings.count() else 0.0
            )
            data['revenue_artifacts'] = revenue
        return Response({
            'success': True, 'data': data, 'message': 'OK',
            'errors': None, 'pagination': None,
        })


def _can_manage_trainer(actor, target):
    """Self, or owner/co-owner of a gym the trainer serves or belongs to."""
    if actor.user_id == target.user_id:
        return True
    from apps.gyms.models import GymMembership

    trainer = TrainerProfile.objects.filter(profile=target).first()
    owned_ids = set(
        GymMembership.objects.filter(
            member=actor, role__in=['owner', 'co_owner'], subscription_active=True,
        ).values_list('gym_id', flat=True)
    )
    if not owned_ids:
        return False
    if trainer is not None and trainer.serving_gym_id in owned_ids:
        return True
    return GymMembership.objects.filter(
        member=target, gym_id__in=owned_ids, subscription_active=True,
    ).exists()


def _forbidden():
    return Response({
        'success': False, 'data': None, 'message': 'Not allowed.',
        'errors': None, 'pagination': None,
    }, status=status.HTTP_403_FORBIDDEN)


class AvailabilityView(views.APIView):
    """Weekly availability phases for a trainer.

    GET  /trainers/<username>/availability/  (public slots, incl. exceptions)
    GET  /my-availability/                   (same, for yourself)
    POST both paths: create a phase. Yourself, or gym staff for a roster
    trainer. ``day_of_week`` is 0 = Monday … 6 = Sunday.
    """

    permission_classes = [permissions.IsAuthenticated]

    def _target(self, request, username):
        if not username:
            return request.user.profile
        return get_object_or_404(
            Profile, username=username, role__in=TRAINER_DIRECTORY_ROLES,
        )

    def get(self, request, username=None):
        profile = self._target(request, username)
        trainer = get_object_or_404(TrainerProfile, profile=profile)
        slots = Availability.objects.filter(
            trainer=trainer, is_active=True,
        ).order_by('day_of_week', 'start_time')
        exceptions = AvailabilityException.objects.filter(
            trainer=trainer,
        ).order_by('date')
        return Response({
            'success': True,
            'data': AvailabilitySerializer(slots, many=True).data,
            'exceptions': AvailabilityExceptionSerializer(exceptions, many=True).data,
            'message': 'OK', 'errors': None, 'pagination': None,
        })

    def post(self, request, username=None):
        profile = self._target(request, username)
        if not _can_manage_trainer(request.user.profile, profile):
            return _forbidden()
        trainer = get_object_or_404(TrainerProfile, profile=profile)
        serializer = AvailabilityCreateSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        slot = Availability.objects.create(
            trainer=trainer,
            **serializer.validated_data,
        )
        return Response({
            'success': True,
            'data': AvailabilitySerializer(slot).data,
            'message': 'Availability added.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class AvailabilityDetailView(views.APIView):
    """Edit or retire one availability phase (owner/staff only)."""

    permission_classes = [permissions.IsAuthenticated]

    def _slot(self, request, slot_id):
        slot = get_object_or_404(Availability, id=slot_id)
        if not _can_manage_trainer(request.user.profile, slot.trainer.profile):
            return None
        return slot

    def put(self, request, slot_id):
        slot = self._slot(request, slot_id)
        if slot is None:
            return _forbidden()
        serializer = AvailabilityCreateSerializer(data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        for key, value in serializer.validated_data.items():
            setattr(slot, key, value)
        if slot.end_time <= slot.start_time:
            return Response({
                'success': False, 'data': None,
                'message': 'end_time must be after start_time.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        if slot.valid_from and slot.valid_to and slot.valid_to < slot.valid_from:
            return Response({
                'success': False, 'data': None,
                'message': 'valid_to must be on or after valid_from.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)
        slot.save()
        return Response({
            'success': True, 'data': AvailabilitySerializer(slot).data,
            'message': 'Availability updated.', 'errors': None, 'pagination': None,
        })

    def delete(self, request, slot_id):
        slot = self._slot(request, slot_id)
        if slot is None:
            return _forbidden()
        slot.is_active = False
        slot.save(update_fields=['is_active', 'updated_at'])
        return Response({
            'success': True, 'data': None, 'message': 'Availability removed.',
            'errors': None, 'pagination': None,
        })


class AvailabilityExceptionView(views.APIView):
    """Toggle a skipped day inside a recurring phase."""

    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, username=None):
        from django.utils.dateparse import parse_date

        if username:
            profile = get_object_or_404(
                Profile, username=username, role__in=TRAINER_DIRECTORY_ROLES,
            )
        else:
            profile = request.user.profile
        if not _can_manage_trainer(request.user.profile, profile):
            return _forbidden()
        trainer = get_object_or_404(TrainerProfile, profile=profile)
        date = parse_date(str(request.data.get('date') or ''))
        if date is None:
            return Response({
                'success': False, 'data': None,
                'message': 'A date (YYYY-MM-DD) is required.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        existing = AvailabilityException.objects.filter(
            trainer=trainer, date=date,
        ).first()
        if existing is not None:
            existing.delete()
            return Response({
                'success': True, 'data': {'date': str(date), 'active': False},
                'message': 'Day reopened.', 'errors': None, 'pagination': None,
            })
        AvailabilityException.objects.create(
            trainer=trainer, date=date,
            reason=str(request.data.get('reason') or '')[:200],
        )
        return Response({
            'success': True, 'data': {'date': str(date), 'active': True},
            'message': 'Day marked unavailable.', 'errors': None, 'pagination': None,
        })


def _slot_conflict(slot, start, duration):
    """Why ``start`` is not inside this availability phase, or None."""
    local = timezone.localtime(start)
    if local.weekday() != slot.day_of_week:
        return 'That slot is not offered on that day.'
    if slot.valid_from and local.date() < slot.valid_from:
        return 'That slot has not started yet.'
    if slot.valid_to and local.date() > slot.valid_to:
        return 'That slot has ended.'
    if AvailabilityException.objects.filter(
        trainer=slot.trainer, date=local.date(),
    ).exists():
        return 'The trainer is unavailable that day.'
    end = local + timedelta(minutes=duration)
    if (
        end.date() != local.date()
        or local.time() < slot.start_time
        or end.time() > slot.end_time
    ):
        return "That time is outside the slot's hours."
    return None


class BookingCreateView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    @transaction.atomic
    def post(self, request, username):
        if guardian_blocks_spends(request.user.profile):
            return Response({
                'success': False, 'data': None,
                'message': 'Your parental co-owner has disabled spending.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_403_FORBIDDEN)

        trainer_profile = get_object_or_404(Profile, username=username, role__in=TRAINER_DIRECTORY_ROLES)
        serializer = CreateBookingSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data

        trainer, _ = TrainerProfile.objects.get_or_create(profile=trainer_profile)
        # Serialize bookings for this trainer. The overlap check below is a
        # read-then-write: without a lock two concurrent requests both see a
        # free window and double-book it.
        trainer = TrainerProfile.objects.select_for_update().get(pk=trainer.pk)
        pricing = trainer.pricing or {}
        session_key = f"{data['session_type']}_{data['duration_minutes']}"
        fee = pricing.get(session_key, {'dumbbell': 2})

        # Prevent double-booking: reject when the requested window overlaps
        # an existing live booking for this trainer.
        new_start = data.get('scheduled_at')

        # A booking that claims a published slot is validated against it; a
        # free-form booking stays allowed (trainers take ad-hoc sessions).
        slot = None
        availability_id = data.get('availability_id')
        if availability_id:
            slot = Availability.objects.filter(
                id=availability_id, trainer=trainer, is_active=True,
            ).first()
            if slot is None:
                return Response({
                    'success': False, 'data': None,
                    'message': 'That slot is no longer available.',
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_400_BAD_REQUEST)
            if new_start is not None:
                problem = _slot_conflict(slot, new_start, data['duration_minutes'])
                if problem is not None:
                    return Response({
                        'success': False, 'data': None,
                        'message': problem,
                        'errors': None, 'pagination': None,
                    }, status=status.HTTP_400_BAD_REQUEST)

        if new_start is not None:
            from datetime import timedelta as _td
            new_end = new_start + _td(minutes=data['duration_minutes'])
            clash = BookingSession.objects.filter(
                trainer=trainer_profile,
                status__in=['pending', 'confirmed', 'in_progress'],
                scheduled_at__isnull=False,
                scheduled_at__lt=new_end,
            )
            for existing in clash.iterator():
                existing_end = existing.scheduled_at + _td(
                    minutes=existing.duration_minutes or 0,
                )
                if existing_end > new_start:
                    return Response({
                        'success': False, 'data': None,
                        'message': 'This trainer is already booked at that time.',
                        'errors': None, 'pagination': None,
                    }, status=status.HTTP_409_CONFLICT)

        booking = BookingSession.objects.create(
            client=request.user.profile,
            trainer=trainer_profile,
            session_type=data['session_type'],
            activity=slot.activity if slot else data.get('activity', ''),
            scheduled_at=data['scheduled_at'],
            duration_minutes=data['duration_minutes'],
            artifact_fee=fee,
            notes=data.get('notes', ''),
            status='pending',
            recurrence_pattern=data.get('recurrence_pattern'),
        )

        tx_ids = []
        for at, qty in fee.items():
            tx = hold_artifacts(
                profile=request.user.profile,
                artifact_type=at,
                quantity=qty,
                counterparty=trainer_profile,
                reference_id=str(booking.id),
            )
            if tx is None:
                # Roll the whole booking back. Deleting the transaction rows
                # by hand left the debited balance and the ledger's escrow
                # journal entries behind, so the client paid for a booking
                # that no longer existed.
                transaction.set_rollback(True)
                return Response({
                    'success': False, 'data': None,
                    'message': f'Insufficient {at} balance.',
                    'errors': None, 'pagination': None,
                }, status=status.HTTP_402_PAYMENT_REQUIRED)
            tx_ids.append(str(tx.id))

        booking.escrow_tx_id = ','.join(tx_ids)
        booking.status = 'confirmed'
        booking.save(update_fields=['status', 'escrow_tx_id'])

        # Handle recurring sessions
        recurrence = data.get('recurrence_pattern')
        recurring_weeks = data.get('recurring_weeks', 1)
        if recurrence and recurring_weeks > 1:
            delta_map = {'daily': timedelta(days=1), 'weekly': timedelta(weeks=1), 'monthly': timedelta(days=30)}
            delta = delta_map.get(recurrence, timedelta(weeks=1))
            for i in range(1, recurring_weeks):
                child = BookingSession.objects.create(
                    client=request.user.profile,
                    trainer=trainer_profile,
                    session_type=data['session_type'],
                    scheduled_at=data['scheduled_at'] + delta * i,
                    duration_minutes=data['duration_minutes'],
                    artifact_fee=fee,
                    notes=data.get('notes', ''),
                    status='confirmed',
                    recurrence_pattern=recurrence,
                    parent_series=booking,
                    escrow_tx_id='',
                    recurring_charge_status='pending',
                )
                child_tx_ids = []
                for at, qty in fee.items():
                    child_tx = hold_artifacts(
                        profile=request.user.profile, artifact_type=at, quantity=qty,
                        counterparty=trainer_profile, reference_id=str(child.id),
                    )
                    if child_tx is None:
                        raise ValidationError(f'Insufficient {at} balance for recurring session {i + 1}.')
                    child_tx_ids.append(str(child_tx.id))
                child.escrow_tx_id = ','.join(child_tx_ids)
                child.recurring_charge_status = 'charged'
                child.save(update_fields=['escrow_tx_id', 'recurring_charge_status'])

            booking.recurring_charge_status = 'charged'
            booking.save(update_fields=['recurring_charge_status'])

        from apps.notifications.tasks import create_notification
        create_notification.delay(
            recipient_id=trainer_profile.user_id,
            notification_type='session_booked',
            title='New Session Booked',
            body=f'{request.user.profile.display_name} booked a {data["session_type"]} session.',
            metadata={'booking_id': str(booking.id)},
        )

        return Response({
            'success': True,
            'data': BookingSerializer(booking).data,
            'message': 'Session booked!',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class MyBookingsView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        role = request.query_params.get('role', 'client')
        if role == 'trainer':
            qs = BookingSession.objects.filter(trainer=request.user.profile)
        else:
            qs = BookingSession.objects.filter(client=request.user.profile)

        filter_status = request.query_params.get('status')
        if filter_status:
            qs = qs.filter(status=filter_status)

        qs = qs.order_by('-scheduled_at').select_related('client', 'trainer')
        count = qs.count()

        paginator = CursorPagination()
        page = paginator.paginate_queryset(qs, request)
        serializer = BookingSerializer(page, many=True)

        return Response({
            'success': True, 'data': serializer.data, 'message': 'OK',
            'errors': None,
            'pagination': {
                'count': count,
                'next': paginator.get_next_link(),
                'previous': paginator.get_previous_link(),
            },
        })


class BookingDetailView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, booking_id):
        booking = get_object_or_404(BookingSession, id=booking_id)
        if request.user.profile not in (booking.client, booking.trainer):
            return Response(status=status.HTTP_403_FORBIDDEN)

        return Response({
            'success': True,
            'data': BookingSerializer(booking).data,
            'message': 'OK', 'errors': None, 'pagination': None,
        })

    def post(self, request, booking_id):
        booking = get_object_or_404(BookingSession, id=booking_id)
        serializer = BookingActionSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        action = serializer.validated_data['action']

        if action == 'start':
            if request.user.profile == booking.trainer and booking.status == 'confirmed':
                booking.status = 'in_progress'
                booking.save(update_fields=['status'])
                return Response({
                    'success': True, 'data': None,
                    'message': 'Session started.',
                    'errors': None, 'pagination': None,
                })

        if action == 'complete':
            if request.user.profile == booking.trainer and booking.status == 'in_progress':
                booking.status = 'completed'
                booking.completed_at = timezone.now()
                booking.completed_by = request.user.profile
                booking.completion_evidence = serializer.validated_data.get('evidence') or {}
                booking.save(update_fields=['status', 'completed_at', 'completed_by', 'completion_evidence'])
                from .tasks import process_escrow_release
                process_escrow_release.delay(str(booking.id))
                return Response({
                    'success': True, 'data': None,
                    'message': 'Session marked as completed.',
                    'errors': None, 'pagination': None,
                })

        if action == 'cancel':
            if request.user.profile == booking.client:
                diff = booking.scheduled_at - timezone.now()
                refund_pct = 1.0 if diff > timedelta(hours=24) else 0.5
                tx_ids = [t for t in booking.escrow_tx_id.split(',') if t]
                for tx_id in tx_ids:
                    try:
                        tx = ArtifactTransaction.objects.get(id=tx_id, status='held')
                    except ArtifactTransaction.DoesNotExist:
                        continue
                    refund_qty = max(1, int(tx.quantity * refund_pct))
                    trainer_qty = tx.quantity - refund_qty
                    if refund_qty > 0:
                        release_held_refund(
                            booking.client, tx.artifact_type, refund_qty,
                            reference_id=f'{tx.id}:refund',
                        )
                    if trainer_qty > 0:
                        release_held_to_party(
                            booking.client, booking.trainer, tx.artifact_type, trainer_qty,
                            reference_id=f'{tx.id}:party',
                        )
                    tx.status = 'refunded'
                    tx.description = f'Client cancelled. Refund {refund_qty}/{tx.quantity}'
                    tx.save(update_fields=['status', 'description'])
                booking.status = 'cancelled_by_client'
                booking.cancelled_at = timezone.now()
                booking.save(update_fields=['status', 'cancelled_at'])
                return Response({
                    'success': True, 'data': {'refund_pct': refund_pct},
                    'message': f'Session cancelled. {int(refund_pct * 100)}% refunded.',
                    'errors': None, 'pagination': None,
                })
            elif request.user.profile == booking.trainer:
                tx_ids = [t for t in booking.escrow_tx_id.split(',') if t]
                for tx_id in tx_ids:
                    try:
                        tx = ArtifactTransaction.objects.get(id=tx_id, status='held')
                    except ArtifactTransaction.DoesNotExist:
                        continue
                    release_held_refund(
                        booking.client, tx.artifact_type, tx.quantity,
                        reference_id=f'{tx.id}:refund',
                    )
                    tx.status = 'refunded'
                    tx.description = 'Trainer cancelled. Full refund.'
                    tx.save(update_fields=['status', 'description'])
                booking.status = 'cancelled_by_trainer'
                booking.cancelled_at = timezone.now()
                booking.save(update_fields=['status', 'cancelled_at'])
                return Response({
                    'success': True, 'data': None,
                    'message': 'Session cancelled. Full refund issued.',
                    'errors': None, 'pagination': None,
                })

        return Response({
            'success': False, 'data': None,
            'message': 'Invalid action or not permitted.',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_400_BAD_REQUEST)


class ReviewView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, booking_id):
        booking = get_object_or_404(BookingSession, id=booking_id, client=request.user.profile, status='completed')
        if Review.objects.filter(session=booking).exists():
            return Response({
                'success': False, 'data': None,
                'message': 'You already reviewed this session.',
                'errors': None, 'pagination': None,
            }, status=status.HTTP_400_BAD_REQUEST)

        serializer = ReviewCreateSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        review = Review.objects.create(
            session=booking, client=request.user.profile,
            trainer=booking.trainer,
            rating=serializer.validated_data['rating'],
            body=serializer.validated_data.get('body', '')[:500],
        )

        trainer, _ = TrainerProfile.objects.get_or_create(profile=booking.trainer)
        avg = Review.objects.filter(trainer=booking.trainer).aggregate(avg=db_models.Avg('rating'))['avg'] or 0
        trainer.average_rating = round(avg, 1)
        trainer.review_count = db_models.F('review_count') + 1
        trainer.save(update_fields=['average_rating', 'review_count'])

        return Response({
            'success': True,
            'data': ReviewSerializer(review).data,
            'message': 'Review submitted!',
            'errors': None, 'pagination': None,
        }, status=status.HTTP_201_CREATED)


class TrainerReviewsView(views.APIView):
    permission_classes = [permissions.AllowAny]

    def get(self, request, username):
        profile = get_object_or_404(Profile, username=username)
        reviews = Review.objects.filter(trainer=profile).order_by('-created_at').select_related('session', 'client')
        serializer = ReviewSerializer(reviews, many=True)
        return Response({
            'success': True, 'data': serializer.data, 'message': 'OK',
            'errors': None, 'pagination': None,
        })


class ProgrammeListView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        qs = AsyncProgramme.objects.filter(is_active=True).select_related('trainer')
        trainer = request.query_params.get('trainer')
        if trainer:
            qs = qs.filter(trainer__username=trainer)
        serializer = ProgrammeSerializer(qs.order_by('-created_at'), many=True)
        return Response({
            'success': True, 'data': serializer.data, 'message': 'OK',
            'errors': None, 'pagination': None,
        })


class ProgrammeEnrollmentView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, programme_id):
        programme = get_object_or_404(AsyncProgramme, id=programme_id, is_active=True)
        enrollment, created = ProgrammeEnrollment.objects.get_or_create(
            client=request.user.profile, programme=programme,
        )
        if created:
            programme.enrolled_count = db_models.F('enrolled_count') + 1
            programme.save(update_fields=['enrolled_count'])

        return Response({
            'success': True,
            'data': {'enrolled': created},
            'message': 'Enrolled!' if created else 'Already enrolled.',
            'errors': None, 'pagination': None,
        })


class ProgrammeWeekListView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, programme_id):
        programme = get_object_or_404(AsyncProgramme, id=programme_id, is_active=True)
        weeks = programme.weeks.all().order_by('week_number')
        serializer = ProgrammeWeekSerializer(weeks, many=True)
        return Response({
            'success': True, 'data': serializer.data, 'message': 'OK',
            'errors': None, 'pagination': None,
        })


class ProgrammeWeekCompleteView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, programme_id, week_number):
        programme = get_object_or_404(AsyncProgramme, id=programme_id, is_active=True)
        get_object_or_404(ProgrammeWeek, programme=programme, week_number=week_number)
        enrollment = get_object_or_404(ProgrammeEnrollment, client=request.user.profile, programme=programme)

        completed = enrollment.completed_weeks or []
        if week_number not in completed:
            completed.append(week_number)
            enrollment.completed_weeks = completed
            duration = programme.duration_weeks or 1
            enrollment.progress_pct = int(len(completed) / duration * 100)
            enrollment.save(update_fields=['completed_weeks', 'progress_pct'])

        return Response({
            'success': True,
            'data': {'completed_weeks': completed, 'progress_pct': enrollment.progress_pct},
            'message': 'Week completed!' if week_number not in completed else 'Already completed.',
            'errors': None, 'pagination': None,
        })


class MyEnrolmentsView(views.APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        enrollments = ProgrammeEnrollment.objects.filter(
            client=request.user.profile
        ).select_related('programme').order_by('-created_at')
        serializer = ProgrammeEnrollmentSerializer(enrollments, many=True)
        return Response({
            'success': True, 'data': serializer.data, 'message': 'OK',
            'errors': None, 'pagination': None,
        })


class CalendarSyncView(views.APIView):
    """Return an iCalendar (.ics) file for a booking so the user can add it to any calendar app."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, booking_id):
        booking = get_object_or_404(
            BookingSession,
            id=booking_id,
        )
        # Only participants can download
        profile = request.user.profile
        if booking.client != profile and booking.trainer != profile:
            return Response({'success': False, 'message': 'Forbidden.'}, status=403)

        dt_start = booking.scheduled_at
        dt_end = dt_start + timedelta(minutes=booking.duration_minutes) if dt_start else None

        def fmt(dt):
            return dt.strftime('%Y%m%dT%H%M%SZ') if dt else ''

        uid = f'{booking.id}@buddyup'
        summary = f'BuddyUp Fit Session – {booking.get_session_type_display()}'
        organizer_name = booking.trainer.display_name
        attendee_name = booking.client.display_name

        ics = (
            'BEGIN:VCALENDAR\r\n'
            'VERSION:2.0\r\n'
            'PRODID:-//BuddyUp Fit//Sessions//EN\r\n'
            'CALSCALE:GREGORIAN\r\n'
            'METHOD:PUBLISH\r\n'
            'BEGIN:VEVENT\r\n'
            f'UID:{uid}\r\n'
            f'DTSTART:{fmt(dt_start)}\r\n'
            f'DTEND:{fmt(dt_end)}\r\n'
            f'SUMMARY:{summary}\r\n'
            f'DESCRIPTION:Session with {organizer_name} and {attendee_name}. Notes: {booking.notes or "N/A"}\r\n'
            f'STATUS:{"CONFIRMED" if booking.status == "confirmed" else "TENTATIVE"}\r\n'
            'END:VEVENT\r\n'
            'END:VCALENDAR\r\n'
        )

        from django.http import HttpResponse
        response = HttpResponse(ics, content_type='text/calendar; charset=utf-8')
        response['Content-Disposition'] = f'attachment; filename="buddyup-session-{booking_id}.ics"'
        return response
