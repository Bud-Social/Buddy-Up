"""Create demo trainers, gyms and session bookings without touching real rows.

Unlike ``seed_platform_data``, this command never calls ``update_or_create`` on
an existing row: every entity is looked up by a ``demo_``-prefixed key and only
created when absent. It is safe to point at a shared database.

``--dry-run`` runs the whole seed inside a transaction and rolls it back, so
the report is exact rather than a guess.
"""

from datetime import time, timedelta

from django.core.management.base import BaseCommand
from django.db import transaction
from django.utils import timezone

from apps.accounts.models import User
from apps.gyms.models import Gym, GymMembership
from apps.profiles.models import Profile
from apps.sessions.models import Availability, BookingSession, TrainerProfile

DEMO_PASSWORD = 'DemoPass123!'

TRAINERS = [
    {
        'username': 'demo_coach_aria', 'display_name': 'Aria Demo Coach',
        'role': 'trainer', 'verification_status': 'trainer',
        'specialties': ['Strength', 'Mobility'], 'pricing': {'dumbbell': 10},
        'is_virtual': True,
    },
    {
        'username': 'demo_coach_kofi', 'display_name': 'Kofi Demo Coach',
        'role': 'coach', 'verification_status': 'coach',
        'specialties': ['Endurance', 'HIIT'], 'pricing': {'dumbbell': 8},
        'is_virtual': True,
    },
    {
        'username': 'demo_practitioner_lee', 'display_name': 'Lee Demo Practitioner',
        'role': 'practitioner', 'verification_status': 'practitioner',
        'specialties': ['Nutrition', 'Recovery'], 'pricing': {'dumbbell': 6},
        'is_virtual': True,
    },
]

CLIENTS = [
    {'username': 'demo_client_nia', 'display_name': 'Nia Demo Client'},
    {'username': 'demo_client_tom', 'display_name': 'Tom Demo Client'},
]

GYMS = [
    {'handle': 'demo-iron-haven', 'name': 'Demo Iron Haven',
     'category': 'strength', 'city': 'Nairobi'},
    {'handle': 'demo-zen-studio', 'name': 'Demo Zen Studio',
     'category': 'yoga', 'city': 'London'},
]


def _email(username):
    return f'{username}@example.com'


class Command(BaseCommand):
    help = (
        'Create demo trainers/coaches, gyms and session bookings with '
        'demo_-prefixed keys. Never updates or deletes existing rows. '
        'Use --dry-run to see what would be created.'
    )

    def add_arguments(self, parser):
        parser.add_argument(
            '--dry-run', action='store_true',
            help='Run the seed and roll it back, reporting what would be created.',
        )
        parser.add_argument(
            '--sessions-per-trainer', type=int, default=2,
            help='Upcoming bookings to create per demo trainer (default 2).',
        )

    # -- helpers ------------------------------------------------------------

    def _count(self, key, created):
        if created:
            self.created[key] = self.created.get(key, 0) + 1

    def _user(self, username):
        user, created = User.objects.get_or_create(
            email=_email(username),
            defaults={'is_active': True, 'email_verified': True},
        )
        if created:
            user.set_password(DEMO_PASSWORD)
            user.save(update_fields=['password'])
        self._count('users', created)
        return user

    def _profile(self, username, display_name, **extra):
        user = self._user(username)
        profile, created = Profile.objects.get_or_create(
            user=user,
            defaults={'username': username, 'display_name': display_name, **extra},
        )
        self._count('profiles', created)
        return profile

    # -- sections -----------------------------------------------------------

    def _trainers_and_clients(self):
        trainers = []
        for row in TRAINERS:
            profile = self._profile(
                row['username'], row['display_name'],
                role=row['role'], verification_status=row['verification_status'],
                bio=f'Demo {row["role"]} account.',
                location_city='Nairobi', location_country='Kenya',
            )
            trainer_profile, created = TrainerProfile.objects.get_or_create(
                profile=profile,
                defaults={
                    'specialties': row['specialties'],
                    'certifications': [{'name': 'Demo Certification', 'issuer': 'BuddyUp', 'year': 2025}],
                    'years_experience': 4,
                    'session_types': ['1on1_live', 'in_person'],
                    'pricing': {'1on1_live_60': row['pricing']},
                    'is_virtual': row['is_virtual'],
                    'is_mobile': False,
                },
            )
            self._count('trainer_profiles', created)
            for day in (1, 3, 5):
                _, slot_created = Availability.objects.get_or_create(
                    trainer=trainer_profile, day_of_week=day,
                    start_time=time(9, 0),
                    defaults={
                        'end_time': time(17, 0), 'duration_minutes': 60,
                        'mode': 'online', 'activity': 'general',
                    },
                )
                self._count('availability', slot_created)
            trainers.append((profile, trainer_profile))

        clients = [
            self._profile(row['username'], row['display_name'])
            for row in CLIENTS
        ]
        return trainers, clients

    def _gyms(self, trainers):
        for row in GYMS:
            gym, created = Gym.objects.get_or_create(
                handle=row['handle'],
                defaults={
                    'name': row['name'],
                    'description': f'Demo gym: {row["name"]}.',
                    'category': row['category'],
                    'access_type': 'public',
                    'location_city': row['city'],
                    'location_country': 'Kenya' if row['city'] == 'Nairobi' else 'UK',
                    'is_verified': True,
                },
            )
            self._count('gyms', created)
            owner = trainers[0][0] if trainers else None
            if owner is not None:
                _, membership_created = GymMembership.objects.get_or_create(
                    gym=gym, member=owner,
                    defaults={'role': 'owner', 'subscription_active': True},
                )
                self._count('gym_memberships', membership_created)

    def _content(self, trainers, clients):
        """Marketplace content, lives, routines and activities for the demo crew."""
        from apps.analytics.models import ActivityRecord
        from apps.countdowns.models import Routine, RoutinePartner
        from apps.lives.models import BuddyLive
        from apps.marketplace.models import (
            MarketplaceEvent, MealPlan, Product, Shop, TrainingProgramme,
        )

        anchor = (timezone.now() + timedelta(days=14)).replace(
            hour=18, minute=0, second=0, microsecond=0)
        for index, (trainer, _trainer_profile) in enumerate(trainers):
            shop, created = Shop.objects.get_or_create(
                handle=f'demo-shop-{trainer.username}'[:60],
                defaults={
                    'name': f'Demo Shop {trainer.display_name}'[:200],
                    'description': 'Demo storefront.',
                    'category': 'fitness',
                    'verification_status': 'verified',
                },
            )
            self._count('shops', created)

            _, created = MealPlan.objects.get_or_create(
                creator=trainer, title=f'Demo {trainer.display_name} Plan',
                defaults={
                    'diet_type': 'balanced', 'description': 'Demo meal plan.',
                    'price_artifacts': {'dumbbell': 5},
                },
            )
            self._count('meal_plans', created)

            _, created = TrainingProgramme.objects.get_or_create(
                creator=trainer, title=f'Demo {trainer.display_name} Programme',
                defaults={
                    'category': 'strength', 'description': 'Demo programme.',
                    'price_artifacts': {'dumbbell': 8},
                },
            )
            self._count('programmes', created)

            _, created = Product.objects.get_or_create(
                shop=shop, name=f'Demo {trainer.display_name} Strap',
                defaults={
                    'brand': 'Demo', 'category': 'gear',
                    'affiliate_url': 'https://example.com/demo',
                    'stock_quantity': 25, 'stock_tracking_enabled': True,
                },
            )
            self._count('products', created)

            _, created = MarketplaceEvent.objects.get_or_create(
                creator=trainer, title=f'Demo {trainer.display_name} Bootcamp',
                defaults={
                    'description': 'Demo event with tickets.',
                    'start_datetime': anchor + timedelta(days=index),
                    'end_datetime': anchor + timedelta(days=index, hours=2),
                    'capacity': 30, 'is_free': False,
                    'ticket_price_artifacts': {'dumbbell': 2},
                },
            )
            self._count('events', created)

            _, created = BuddyLive.objects.get_or_create(
                host=trainer, title=f'Demo {trainer.display_name} Live',
                defaults={
                    'live_type': 'open_sweat', 'category': 'strength',
                    'status': 'live', 'started_at': timezone.now(),
                    'access': 'public',
                },
            )
            self._count('lives', created)

        for index, client in enumerate(clients):
            routine, created = Routine.objects.get_or_create(
                user=client, name=f'Demo {client.display_name} Run',
                defaults={
                    'type': 'run', 'target': 5, 'unit': 'km',
                    'days': [0, 2, 4], 'visibility': 'public',
                },
            )
            self._count('routines', created)
            if trainers:
                _, created = RoutinePartner.objects.get_or_create(
                    routine=routine,
                    partner=trainers[index % len(trainers)][0],
                    defaults={'status': 'accepted', 'joined_at': timezone.now()},
                )
                self._count('routine_partners', created)

            started = (timezone.now() - timedelta(days=index + 1)).replace(
                minute=0, second=0, microsecond=0)
            _, created = ActivityRecord.objects.get_or_create(
                user=client, activity_type='run', started_at=started,
                defaults={
                    'duration_seconds': 1800, 'distance_meters': 5200,
                    'avg_pace': 346, 'calories_burned': 320, 'steps': 6000,
                    'route': [
                        [-1.286, 36.817, 0], [-1.290, 36.820, 300],
                        [-1.295, 36.825, 600],
                    ],
                },
            )
            self._count('activities', created)

    def _bookings(self, trainers, clients, per_trainer):
        if not clients:
            return
        anchor = (timezone.now() + timedelta(days=7)).replace(
            hour=10, minute=0, second=0, microsecond=0)
        for index, (trainer, trainer_profile) in enumerate(trainers):
            client = clients[index % len(clients)]
            for n in range(per_trainer):
                marker = f'[demo] booking {trainer.username}-{n}'
                # notes is the idempotency key: the scheduled date drifts with
                # "now", the marker does not.
                _, created = BookingSession.objects.get_or_create(
                    trainer=trainer, client=client, notes=marker,
                    defaults={
                        'session_type': '1on1_live',
                        'status': 'confirmed',
                        'scheduled_at': anchor + timedelta(days=n, hours=index),
                        'duration_minutes': 60,
                        'artifact_fee': {'dumbbell': 5},
                    },
                )
                self._count('bookings', created)

    # -- entry point --------------------------------------------------------

    def handle(self, *args, **options):
        self.created = {}
        dry_run = options['dry_run']
        with transaction.atomic():
            trainers, clients = self._trainers_and_clients()
            self._gyms(trainers)
            self._content(trainers, clients)
            self._bookings(trainers, clients, options['sessions_per_trainer'])
            summary = ', '.join(f'{k}: {v}' for k, v in sorted(self.created.items())) or 'nothing'
            if dry_run:
                transaction.set_rollback(True)
                self.stdout.write(self.style.WARNING(
                    f'Dry run (rolled back). Would create -> {summary}'))
            else:
                self.stdout.write(self.style.SUCCESS(f'Created -> {summary}'))
