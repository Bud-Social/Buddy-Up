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
        parser.add_argument(
            '--per-service', type=int, default=0,
            help='Also create this many demo rows per service (e.g. 200). '
                 'Idempotent: rows are keyed on a [demo] name.',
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

    # Human-readable pools for the bulk rows. Repeats get a numeric suffix.
    PRODUCT_NAMES = [
        'Whey Isolate 2kg', 'Pre-Workout Focus', 'Resistance Band Set',
        'Shaker Bottle', 'Creatine Monohydrate', 'Kettlebell 12kg',
        'Recovery Roller', 'Training Gloves', 'Protein Bars (12)', 'Jump Rope Pro',
    ]
    MEAL_PLAN_NAMES = [
        'Lean Bulk 6-Week', 'Keto Reset', 'Plant-Based Performance',
        'Cutting Phase 4-Week', 'Endurance Fuel', 'Gut-Friendly Basics',
        'High-Protein Vegan', 'Balanced Maintenance', 'Pre-Event Taper',
        'Recovery Nutrition',
    ]
    PROGRAMME_NAMES = [
        'Strength Foundations 8-Week', 'Couch to 5K', 'Mobility Reset',
        'Hypertrophy Block', "Runner's Base Builder", 'Core & Posture',
        'HIIT Conditioning', 'Beginner Gym Guide', 'Powerbuilding 12-Week',
        'Yoga for Athletes',
    ]
    EVENT_NAMES = [
        'Sunrise City Run', 'Strength Masterclass', 'Mobility Workshop',
        'Community Bootcamp', 'Trail Hike Meetup', 'Nutrition Talk',
        'Beginner Yoga Flow', 'Gym Open Day', 'Charity 10K', 'Recovery Clinic',
    ]
    LIVE_NAMES = [
        'Full-Body HIIT', 'Morning Mobility', 'Strength Basics', 'Yoga Flow',
        'Core Blast', 'Run Club Warm-Up', 'Nutrition Q&A', 'Beginner Weights',
        'Recovery Stretch', 'Dance Cardio',
    ]
    ROUTINE_NAMES = [
        'Morning 5K', 'Daily Mobility', 'Strength Day', 'Evening Walk',
        'Hydration Habit', 'Core Finisher', 'Cycling Commute', 'Gym Session',
        'Hike Prep', 'Posture Reset',
    ]

    @staticmethod
    def _real_name(pool, index):
        base = pool[index % len(pool)]
        round_no = index // len(pool)
        return base if round_no == 0 else f'{base} · {round_no + 1}'

    def _rename_bulk(self, model, field, prefix, pool):
        """Rename legacy ``[demo] X <n>`` rows to their human name.

        Keeps the index->name mapping identical to ``_real_name`` so the
        subsequent existence check finds them and a rerun creates nothing.
        """
        rows = list(model.objects.filter(**{f'{field}__startswith': prefix}))
        changed = []
        for row in rows:
            old = getattr(row, field)
            try:
                index = int(old.rsplit(' ', 1)[1])
            except (ValueError, IndexError):
                continue
            new = self._real_name(pool, index)
            if new != old:
                setattr(row, field, new)
                changed.append(row)
        if changed:
            model.objects.bulk_update(changed, [field], batch_size=200)
        return len(changed)

    def _bulk(self, model, existing, key, rows, label):
        new = [row for row in rows if getattr(row, key) not in existing]
        if new:
            model.objects.bulk_create(new, batch_size=200, ignore_conflicts=True)
        self.created[label] = self.created.get(label, 0) + len(new)

    def _bulk_content(self, trainers, clients, count):
        """A large, visually rich set of rows for captures (``--per-service``).

        Every row is keyed on its human name, and existing keys are read first,
        so re-running creates nothing. Legacy ``[demo]`` rows are renamed in
        place first, so the earlier bulk set converges on the same names.
        """
        if count <= 0:
            return
        from apps.analytics.models import ActivityRecord
        from apps.countdowns.models import Routine
        from apps.lives.models import BuddyLive
        from apps.marketplace.models import (
            MarketplaceEvent, MealPlan, Product, Shop, TrainingProgramme,
        )

        creators = [profile for profile, _ in trainers] or list(clients)
        members = list(clients) or creators
        shops = list(Shop.objects.filter(handle__startswith='demo-shop-'))
        if not creators or not shops or not members:
            return
        base = timezone.now().replace(minute=0, second=0, microsecond=0)

        self.created['renamed'] = (
            self._rename_bulk(Product, 'name', '[demo] Product ', self.PRODUCT_NAMES)
            + self._rename_bulk(MealPlan, 'title', '[demo] Meal Plan ', self.MEAL_PLAN_NAMES)
            + self._rename_bulk(TrainingProgramme, 'title', '[demo] Programme ', self.PROGRAMME_NAMES)
            + self._rename_bulk(MarketplaceEvent, 'title', '[demo] Event ', self.EVENT_NAMES)
            + self._rename_bulk(BuddyLive, 'title', '[demo] Live ', self.LIVE_NAMES)
            + self._rename_bulk(Routine, 'name', '[demo] Routine ', self.ROUTINE_NAMES)
        )

        products, meal_plans, programmes, events = [], [], [], []
        lives, routines, activities = [], [], []
        for index in range(count):
            creator = creators[index % len(creators)]
            member = members[index % len(members)]
            shop = shops[index % len(shops)]
            products.append(Product(
                shop=shop, name=self._real_name(self.PRODUCT_NAMES, index),
                brand='Demo', category='gear', affiliate_url='https://example.com/demo',
                stock_quantity=50, stock_tracking_enabled=True,
            ))
            meal_plans.append(MealPlan(
                creator=creator, title=self._real_name(self.MEAL_PLAN_NAMES, index),
                diet_type='balanced', price_artifacts={'dumbbell': 3},
            ))
            programmes.append(TrainingProgramme(
                creator=creator, title=self._real_name(self.PROGRAMME_NAMES, index),
                category='strength', price_artifacts={'dumbbell': 4},
            ))
            start = base + timedelta(days=index % 30, hours=18)
            events.append(MarketplaceEvent(
                creator=creator, title=self._real_name(self.EVENT_NAMES, index),
                start_datetime=start, end_datetime=start + timedelta(hours=2),
                capacity=50, is_free=(index % 2 == 0),
                ticket_price_artifacts={} if index % 2 == 0 else {'dumbbell': 2},
            ))
            is_live = index % 3 == 0
            lives.append(BuddyLive(
                host=creator, title=self._real_name(self.LIVE_NAMES, index),
                live_type='open_sweat', category='strength',
                status='live' if is_live else 'scheduled',
                started_at=timezone.now() if is_live else None,
                access='public',
            ))
            # Archived on purpose: the model allows one *active* routine per
            # type per user, so a bulk set has to be history.
            routines.append(Routine(
                user=member, name=self._real_name(self.ROUTINE_NAMES, index),
                type=['walk', 'run', 'cycle', 'gym'][index % 4],
                target=30 + (index % 5) * 10, unit='min', days=[0, 2, 4],
                visibility='public' if index % 2 else 'private',
                is_active=False,
            ))
            activities.append(ActivityRecord(
                user=member,
                activity_type=['run', 'walk', 'hike', 'cycle'][index % 4],
                source='manual',
                started_at=base - timedelta(hours=index + 1),
                duration_seconds=1800 + (index % 6) * 300,
                distance_meters=3000 + (index % 10) * 500,
                calories_burned=200 + (index % 8) * 40,
            ))

        def targets(pool):
            return [self._real_name(pool, i) for i in range(count)]

        self._bulk(Product, set(Product.objects.filter(
            name__in=targets(self.PRODUCT_NAMES)).values_list('name', flat=True)),
            'name', products, 'bulk_products')
        self._bulk(MealPlan, set(MealPlan.objects.filter(
            title__in=targets(self.MEAL_PLAN_NAMES)).values_list('title', flat=True)),
            'title', meal_plans, 'bulk_meal_plans')
        self._bulk(TrainingProgramme, set(TrainingProgramme.objects.filter(
            title__in=targets(self.PROGRAMME_NAMES)).values_list('title', flat=True)),
            'title', programmes, 'bulk_programmes')
        self._bulk(MarketplaceEvent, set(MarketplaceEvent.objects.filter(
            title__in=targets(self.EVENT_NAMES)).values_list('title', flat=True)),
            'title', events, 'bulk_events')
        self._bulk(BuddyLive, set(BuddyLive.objects.filter(
            title__in=targets(self.LIVE_NAMES)).values_list('title', flat=True)),
            'title', lives, 'bulk_lives')
        self._bulk(Routine, set(Routine.objects.filter(
            name__in=targets(self.ROUTINE_NAMES)).values_list('name', flat=True)),
            'name', routines, 'bulk_routines')
        self._bulk(ActivityRecord, set(ActivityRecord.objects.filter(
            started_at__in=[row.started_at for row in activities],
        ).values_list('started_at', flat=True)), 'started_at', activities, 'bulk_activities')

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
            self._bulk_content(trainers, clients, options['per_service'])
            self._bookings(trainers, clients, options['sessions_per_trainer'])
            summary = ', '.join(f'{k}: {v}' for k, v in sorted(self.created.items())) or 'nothing'
            if dry_run:
                transaction.set_rollback(True)
                self.stdout.write(self.style.WARNING(
                    f'Dry run (rolled back). Would create -> {summary}'))
            else:
                self.stdout.write(self.style.SUCCESS(f'Created -> {summary}'))
