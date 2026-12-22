import { useState, useEffect, useRef } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import {
  Check,
  ChevronRight,
  Play,
  Download,
  Radio,
  Dumbbell,
  Handshake,
  Flame,
  Search,
  User,
  GraduationCap,
  Utensils,
  Smartphone,
  Monitor,
  Heart,
  ClipboardList,
  Globe,
  HeartPulse,
  Sparkles,
  Activity,
  CalendarDays,
  Building2,
  BellRing,
  Briefcase,
  MessageCircle,
  QrCode,
  TrendingUp,
} from 'lucide-react';
import { Button } from '@/components/ui/Button';
import { Card } from '@/components/ui/Card';
import { Logo } from '@/components/ui/Logo';
import { useDeviceType } from '@/hooks/useDeviceType';
import { isReducedMotionEnabled } from '@/lib/reducedMotion';
import {
  APP_URL,
  detectAndroidAbi,
  getAndroidApkUrl,
  type AndroidAbi,
} from '@/config/downloads';
import {
  FUNDRAISER_URL,
  PLEDGE_FORM_URL,
  GYM_SUITE_FORM_URL,
  TRAINER_INTAKE_FORM_URL,
  PARTNERSHIP_FORM_URL,
  INVESTOR_FORM_URL,
} from '@/config/support';
import { CONTACT_EMAILS, mailtoLink } from '@/config/contact';
import { Navbar } from '@/components/landing/Navbar';
import { SupportDialog } from '@/components/features/support/SupportDialog';
import { WaitlistForm, requestWaitlistInterest } from '@/components/features/support/WaitlistForm';
import { ContactForm } from '@/components/features/support/ContactForm';
import { Modal } from '@/components/ui/Modal';
import { Typewriter } from '@/components/features/landing/Typewriter';
import { ProductTour } from '@/components/features/landing/ProductTour';

const features = {
  live: {
    title: 'Live Sessions',
    desc: 'Drop into live HIIT, yoga, strength or nutrition talks anytime. Host your own, co-host with a buddy, or join a trainer.',
    points: [
      'Open Sweat, Buddy Circle and Random Drop formats',
      'Gym-scheduled lives with RSVP',
      'Co-host invites, live chat and reactions',
      'Replays when the host keeps them',
    ],
  },
  gyms: {
    title: 'Gyms & Studios',
    desc: 'Find gyms that fit your taste and budget, or run your own physical, virtual or hybrid gym with tiers, schedules and a wallet.',
    points: [
      'Physical, virtual and hybrid gyms',
      'Regular, Mid-Level and Executive tiers',
      'Membership, invites, join requests and exceptions',
      'Gym wallet with revenue splits',
      'Trainer, moderator and owner roles',
      'Verified badges and member reviews',
    ],
  },
  trainers: {
    title: 'Trainers & Practitioners',
    desc: 'Find certified trainers, coaches, therapists and health practitioners, then book 1:1 time with escrow-backed payment.',
    points: [
      'Verified badges and reviews',
      'Mobile, nearby, virtual or gym-affiliated',
      '1:1 session booking with escrow',
      'Availability calendars and recurring sessions',
      'Async programmes and meal plans',
    ],
  },
  sessions: {
    title: 'Sessions & Booking',
    desc: 'Book, reschedule and pay for sessions in one place. Professionals manage offerings, availability and earnings from the same screen.',
    points: [
      'Upcoming and past bookings',
      'Recurring sessions with per-session charges',
      'Trainer confirmations and completion evidence',
      'Reviews after a completed session',
    ],
  },
  marketplace: {
    title: 'Marketplace & Shops',
    desc: 'Verified shops sell meal plans, programmes, products and tickets. Buyers get orders, pickup or delivery, and one wallet.',
    points: [
      'Verified shops and creator studios',
      'Meal plans, programmes, products and events',
      'Inventory adjustments, imports and transfers',
      'Pickup stations and courier delivery',
      'Orders, tracking and reviews',
    ],
  },
  events: {
    title: 'Events & Organisers',
    desc: 'Find sunrise runs, workshops and competitions, or organise your own with ticketing, door check-in and attendance stats.',
    points: [
      'In-person, virtual and hybrid events',
      'Tickets with QR check-in',
      'Organiser dashboard and attendee lists',
      'Gym and trainer-hosted events',
      'Free and paid entry',
    ],
  },
  communities: {
    title: 'Communities & Messaging',
    desc: 'Join goal-based communities, chat with your buddies, and keep accountability where you already check in every day.',
    points: [
      'Public and private communities',
      'Invite codes and ownership transfer',
      'Community posts, comments and reactions',
      'Group and 1:1 messaging',
      'Buddies, routines and shared streaks',
    ],
  },
  routines: {
    title: 'Routines & Shared Goals',
    desc: 'Build recurring habits with check-ins, an accountability partner and shared visibility.',
    points: [
      'Walking, running, cycling, hiking, gym or custom',
      'Daily check-ins and streaks',
      'Attach a buddy as your partner',
      'Gym routine posts and slot enrolment',
      'Highlights shared to your feed',
    ],
  },
  wallet: {
    title: 'Wallet & Artifacts',
    desc: 'One wallet for the whole platform: earn artifacts, spend them on sessions and goods, gift them, or withdraw to M-Pesa.',
    points: [
      'Separate spendable and creator balances',
      'Transfers, gifts and tips',
      'Bundles, exchange rates and history',
      'M-Pesa and card top-ups',
      'Withdrawals, bank payouts and payout history',
    ],
  },
  analytics: {
    title: 'Progress & Insights',
    desc: 'Track runs, walks, hikes, rides and logged workouts, then see the trends that actually predict progress.',
    points: [
      'GPS activities with route maps',
      'Strength, cardio, HIIT and yoga logs',
      'Health insights and streaks',
      'Shareable activity highlights',
    ],
  },
  business: {
    title: 'Creator & Business Tools',
    desc: 'The consoles behind the marketplace: shops, events, stations, courier work, applications and payouts.',
    points: [
      'Creator studio and shop console',
      'Event organiser dashboard',
      'Courier and pickup-station consoles',
      'Applications hub with status tracking',
      'Payout setup and discount codes',
    ],
  },
  safety: {
    title: 'Trust & Safety',
    desc: 'Verification, clear content ratings and real moderation keep the community safe to train in.',
    points: [
      'Practitioner, trainer, shop and gym verification',
      'Content ratings and age gates',
      'Moderation and appeals',
      'Guardians and family co-ownership',
      'Consent and privacy controls',
    ],
  },
};

/** Lifetime goals — the mission section that replaced beta testimonials. */
const lifetimeGoals = [
  {
    icon: Handshake,
    title: 'Help a million people find their fitness family',
    desc: 'Accountability works when it comes from real people who know your name. We want a million BuddyUp Fit members who check in on each other daily.',
  },
  {
    icon: Heart,
    title: 'Keep the core free, forever',
    desc: 'The buddy system, public gyms, and open live sessions never go behind a paywall. Premium buys extras — never the essentials.',
  },
  {
    icon: Radio,
    title: '100,000 live sessions every month',
    desc: 'From Nairobi living rooms to global studios — live workouts running in every time zone, hosted by real people.',
  },
  {
    icon: Globe,
    title: 'Africa-first, world-ready',
    desc: 'Built in Nairobi, launched for Kenya first — M-Pesa payments, low-data mode, Swahili — then taken to the world.',
  },
  {
    icon: GraduationCap,
    title: 'A thriving verified-trainer economy',
    desc: 'Thousands of certified trainers and nutritionists earning a sustainable living from verified profiles, sessions, and programmes.',
  },
  {
    icon: Dumbbell,
    title: 'Gyms in every format',
    desc: 'Physical gyms around the corner, virtual gyms in your living room, and hybrid gyms doing both — all with verified badges and member reviews.',
  },
  {
    icon: CalendarDays,
    title: 'Events & programmes for everyone',
    desc: 'From weekend fun runs to multi-week training blocks — community events and structured programmes that keep the whole fitness family moving.',
  },
  {
    icon: HeartPulse,
    title: 'Health outcomes, not vanity metrics',
    desc: 'We measure success in streaks kept, consistency built, and wellbeing improved — not just before-and-after photos.',
  },
];

interface EarlyAccessPlan {
  name: string;
  price: string;
  note: string;
  features: string[];
  cta: string;
  action: 'signin' | 'gym' | 'corporate';
  popular?: boolean;
}

const earlyAccessPlans: EarlyAccessPlan[] = [
  {
    name: 'Members',
    price: 'Free',
    note: 'During early access',
    popular: true,
    action: 'signin',
    cta: 'Create your account',
    features: [
      'Feed, buddies, communities and messaging',
      'Live sessions and gym discovery',
      'Marketplace, events and wallet',
      'Artifacts to spend across the platform',
    ],
  },
  {
    name: 'Trainers & practitioners',
    price: 'Free',
    note: 'During early access',
    action: 'signin',
    cta: 'Join as a professional',
    features: [
      'Verified professional profile',
      '1:1 bookings with escrow',
      'Programmes and meal plans',
      'Availability, earnings and payouts',
    ],
  },
  {
    name: 'Gyms & studios',
    price: 'Tiered',
    note: 'Regular · Mid-Level · Executive',
    action: 'gym',
    cta: 'Talk to us',
    features: [
      'Member capacity by tier',
      'Gym wallet and revenue splits',
      'Tier subscription settled by M-Pesa',
      'Set your own monthly and join fees',
    ],
  },
  {
    name: 'Corporate & teams',
    price: 'Custom',
    note: 'Scoped with you',
    action: 'corporate',
    cta: 'Request pricing',
    features: [
      'Team wellness memberships',
      'Company challenges',
      'Sponsored events and communities',
      'Onboarding for your staff',
    ],
  },
];

/** How each kind of account comes into being. The steps mirror the real flows. */
const memberPaths = [
  {
    icon: User,
    title: 'Members',
    blurb: 'Train solo or with buddies, join gyms, shop the marketplace.',
    steps: [
      'Sign up with email or Google and verify your email',
      'Finish onboarding: goals, activity level, what you are looking for',
      'Find a buddy, join a gym, book a trainer or start a routine',
    ],
    cta: 'Create your account',
    to: '/signup',
  },
  {
    icon: GraduationCap,
    title: 'Trainers, coaches & practitioners',
    blurb: 'Personal trainers, coaches, therapists and health practitioners all use one professional profile.',
    steps: [
      'Create an account and complete your profile',
      'Submit your credentials under Verification (trainer, coach, practitioner or therapist)',
      'Set your availability, offerings and prices, then take bookings',
    ],
    cta: 'Get verified',
    to: '/verification',
  },
  {
    icon: CalendarDays,
    title: 'Event organisers',
    blurb: 'Run workshops, competitions, meetups and gym events.',
    steps: [
      'Create an account',
      'Apply to organise events from the Events dashboard',
      'Once approved, create events, sell tickets and check attendees in',
    ],
    cta: 'Open events dashboard',
    to: '/marketplace/events',
  },
  {
    icon: Building2,
    title: 'Gyms & studios',
    blurb: 'Physical, virtual or hybrid gyms with members, trainers and a wallet.',
    steps: [
      'Create your gym from your account',
      'Complete gym verification and choose your tier',
      'Set membership fees, invite trainers and publish your schedule',
    ],
    cta: 'Create a gym',
    to: '/gyms/create',
  },
  {
    icon: Utensils,
    title: 'Shops & brands',
    blurb: 'Sell products, meal plans, programmes and event tickets.',
    steps: [
      'Create your shop and apply for certification',
      'Set up payouts and accept the creator terms',
      'List products, manage inventory and fulfil orders',
    ],
    cta: 'Create a shop',
    to: '/marketplace/shops/create',
  },
];

export default function Landing() {
  const [activeFeature, setActiveFeature] = useState('live');
  /** Auto-rotation of the feature showcase. Stops for good once the user
   * picks a tab manually; pauses while hovered/focused. */
  const [autoRotate, setAutoRotate] = useState(true);
  const [featurePaused, setFeaturePaused] = useState(false);
  const [supportOpen, setSupportOpen] = useState(false);
  const [installWaitlistOpen, setInstallWaitlistOpen] = useState(false);
  const navigate = useNavigate();
  const { isMobile, isTablet, isDesktop, os } = useDeviceType();
  const [canInstall, setCanInstall] = useState(false);
  const [isInstalled, setIsInstalled] = useState(false);
  const [androidAbi, setAndroidAbi] = useState<AndroidAbi>(() => detectAndroidAbi());
  const deferredPrompt = useRef<{ prompt: () => void } | null>(null);

  const androidApkUrl = getAndroidApkUrl(androidAbi);

  const installPwa = async () => {
    const prompt = deferredPrompt.current;
    if (prompt) {
      prompt.prompt();
      deferredPrompt.current = null;
      setCanInstall(false);
    }
  };

  useEffect(() => {
    const promptHandler = (e: Event) => {
      e.preventDefault();
      deferredPrompt.current = e as unknown as { prompt: () => void };
      setCanInstall(true);
    };
    const installedHandler = () => {
      setIsInstalled(true);
      setCanInstall(false);
      deferredPrompt.current = null;
    };
    // Already running as the installed app (Android standalone or iOS home-screen).
    try {
      if (
        window.matchMedia('(display-mode: standalone)').matches ||
        (window.navigator as unknown as { standalone?: boolean }).standalone === true
      ) {
        setIsInstalled(true);
      }
    } catch {
      /* matchMedia unavailable — ignore */
    }
    window.addEventListener('beforeinstallprompt', promptHandler);
    window.addEventListener('appinstalled', installedHandler);
    return () => {
      window.removeEventListener('beforeinstallprompt', promptHandler);
      window.removeEventListener('appinstalled', installedHandler);
    };
  }, []);

  // Chromium exposes the real CPU architecture through userAgentData only
  // after an asynchronous high-entropy permission-free lookup. Use the
  // synchronous user-agent result above immediately, then correct it when the
  // browser provides a more precise value (important for 32-bit Android).
  useEffect(() => {
    if (os !== 'android') return;
    type UserAgentData = {
      getHighEntropyValues?: (hints: string[]) => Promise<{ architecture?: string }>;
    };
    const data = (navigator as Navigator & { userAgentData?: UserAgentData }).userAgentData;
    if (!data?.getHighEntropyValues) return;
    let active = true;
    data
      .getHighEntropyValues(['architecture'])
      .then(({ architecture }) => {
        if (!active) return;
        const value = architecture?.toLowerCase() || '';
        if (value.includes('arm64') || value.includes('aarch64')) setAndroidAbi('arm64-v8a');
        else if (value.includes('arm') || value.includes('armv7')) setAndroidAbi('armeabi-v7a');
        else if (value.includes('x86_64') || value.includes('amd64')) setAndroidAbi('x86_64');
      })
      .catch(() => {
        /* The synchronous user-agent fallback is already usable. */
      });
    return () => {
      active = false;
    };
  }, [os]);

  // Auto-rotate the "Everything in one place" tabs every 5s. Honours the
  // reduced-motion preference (device + app setting), pauses on hover/focus,
  // and stops permanently after a manual tab selection.
  useEffect(() => {
    if (!autoRotate || featurePaused) return;
    if (isReducedMotionEnabled()) return;
    try {
      if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
    } catch {
      /* matchMedia unavailable — continue */
    }
    const order = [
      'live',
      'gyms',
      'trainers',
      'sessions',
      'marketplace',
      'events',
      'communities',
      'routines',
      'wallet',
      'analytics',
      'business',
      'safety',
    ];
    const id = window.setInterval(() => {
      setActiveFeature((current) => order[(order.indexOf(current) + 1) % order.length]);
    }, 5000);
    return () => window.clearInterval(id);
  }, [autoRotate, featurePaused]);

  // Never index the showcase blind: a stale key (from a saved state or an
  // old rotation list) must degrade to the first feature, not crash the page.
  const active = features[activeFeature as keyof typeof features] ?? features.live;

  return (
    <div className="min-h-screen bg-buddy-black overflow-x-hidden">
      <Navbar />
      {/* ── 1. HERO ── */}
      <header className="relative overflow-hidden aurora">
        <div className="absolute inset-0 bg-gradient-to-b from-buddy-green/5 to-transparent pointer-events-none" />
        <div className="max-w-6xl mx-auto px-6 pt-24 pb-36 text-center relative z-10">
          {/* Icon centred on its own line (nudged slightly right of true centre),
              wordmark centred beneath it. */}
          <div className="flex flex-col items-center gap-3 mb-4">
            <div className="translate-x-2 sm:translate-x-3">
              <Logo size="xl" type="icon" />
            </div>
            <span className="font-display font-extrabold text-5xl sm:text-6xl md:text-7xl leading-none">
              <span className="buddy-duo-swap">Buddy</span>
              <span className="buddy-duo-swap-rev">Up</span>
              <span className="text-buddy-green"> Fit</span>
            </span>
          </div>
          {/* Typewriter tagline sits on its own line below the logo lockup. */}
          <p className="font-mono text-buddy-green text-base sm:text-xl min-h-[1.5em] mb-2">
            <span className="sr-only">
              Buddy Up Fit (Bud). Your Bud is waiting. Find your fitness family.
            </span>
            <span aria-hidden="true">
              <Typewriter />
            </span>
          </p>
          <h1 className="font-display text-5xl sm:text-6xl md:text-7xl font-extrabold text-buddy-text-primary dark:text-white mb-6 leading-tight">
            Find your
            <br />
            <span className="text-buddy-green">fitness family.</span>
          </h1>
          <p className="text-lg sm:text-xl text-buddy-text-secondary max-w-2xl mx-auto mb-10 leading-relaxed">
            Train with buddies, join live workouts, eat better, and stay accountable — all in one
            place.
          </p>
          <div className="w-full max-w-2xl mx-auto">
            {/* CTAs — collapse away when the waiting list form opens */}
            <div className="flex flex-col sm:flex-row gap-4 justify-center py-1">
              <Button
                size="lg"
                className="text-base px-10 py-4 rounded-2xl shadow-lg shadow-buddy-green/25"
                onClick={() => navigate('/login?next=/')}
              >
                Sign in to BuddyUp
              </Button>
              <a href="#tour">
                <Button
                  size="lg"
                  variant="outline"
                  className="text-base px-10 py-4 rounded-2xl gap-2"
                >
                  <Play size={18} /> Take the tour
                </Button>
              </a>
              <Button
                size="lg"
                variant="outline"
                className="text-base px-10 py-4 rounded-2xl"
                onClick={() => setSupportOpen(true)}
              >
                Fund Us
              </Button>
            </div>
          </div>
          <p className="mt-8 text-sm text-buddy-text-secondary">
            Members, trainers, gyms, shops and organisers — free during early access
          </p>
        </div>
      </header>

      {/* ── 2. VALUE PROPS ── */}
      <section className="max-w-6xl mx-auto px-6 py-24">
        <h2 className="font-display text-3xl font-extrabold text-center mb-16">
          Why <span className="text-buddy-green">BuddyUp Fit</span>?
        </h2>
        <div className="grid md:grid-cols-3 gap-8 min-w-0 [&>div]:min-w-0">
          {[
            {
              icon: Handshake,
              title: 'Find Your Buddy',
              desc: 'Connect with people who match your fitness level, goals, and schedule.',
            },
            {
              icon: Radio,
              title: 'Live Workouts, Anytime',
              desc: 'Drop into a live HIIT class, run a yoga session, or join a random workout at any time.',
            },
            {
              icon: Dumbbell,
              title: 'Gyms Built Around You',
              desc: 'Create or join communities that keep you accountable and motivated.',
            },
          ].map(({ icon: Icon, title, desc }) => (
            <Card
              key={title}
              className="p-8 text-center hover:bg-buddy-surface-raised transition-colors"
            >
              <div className="mb-6 flex justify-center">
                <Icon size={48} className="text-buddy-green" />
              </div>
              <h3 className="font-heading text-xl font-semibold mb-3">{title}</h3>
              <p className="text-buddy-text-secondary">{desc}</p>
            </Card>
          ))}
        </div>
      </section>

      {/* ── 3. HOW IT WORKS ── */}
      <section id="how-it-works" className="max-w-6xl mx-auto px-6 py-24">
        <h2 className="font-display text-3xl font-extrabold text-center mb-4">
          How <span className="text-buddy-green">Buddying Up</span> Works
        </h2>
        <p className="text-buddy-text-secondary text-center mb-16 max-w-xl mx-auto">
          Five simple steps to your fitness family.
        </p>
        <div className="grid md:grid-cols-5 gap-6">
          {[
            {
              step: 1,
              icon: User,
              title: 'Create Profile',
              desc: 'Set your goals, activity level, and preferences.',
            },
            {
              step: 2,
              icon: Search,
              title: 'Find Buddies',
              desc: 'Discover people who match your vibe and fitness goals.',
            },
            {
              step: 3,
              icon: Radio,
              title: 'Train Together',
              desc: 'Join live sessions or Random Drops with your buddies.',
            },
            {
              step: 4,
              icon: Dumbbell,
              title: 'Build Your Gym',
              desc: 'Create a community around your fitness passion.',
            },
            {
              step: 5,
              icon: Flame,
              title: 'Stay Accountable',
              desc: 'Track streaks, share progress, and cheer each other on.',
            },
          ].map(({ step, icon: Icon, title, desc }) => (
            <div key={step} className="text-center">
              <div className="w-16 h-16 rounded-2xl bg-buddy-green/10 flex items-center justify-center mx-auto mb-4 relative">
                <Icon size={24} className="text-buddy-green" />
                <span className="absolute -top-2 -right-2 w-6 h-6 rounded-full bg-buddy-green text-buddy-black font-mono font-bold text-xs flex items-center justify-center">
                  {step}
                </span>
              </div>
              <h4 className="font-heading font-semibold text-sm mb-1">{title}</h4>
              <p className="text-xs text-buddy-text-secondary">{desc}</p>
            </div>
          ))}
        </div>
      </section>

      {/* ── 3b. HOW TO JOIN ── */}
      <section id="join" className="relative max-w-6xl mx-auto px-6 py-24 scroll-mt-16">
        <div className="text-center mb-14">
          <span className="section-label">Get started</span>
          <h2 className="font-display text-3xl sm:text-4xl font-extrabold mt-3 mb-4">
            Five ways to <span className="text-buddy-green">belong</span>
          </h2>
          <p className="text-buddy-text-secondary max-w-2xl mx-auto">
            Every account type is created in the app, with its own verification and console. Here
            is the real path for each.
          </p>
        </div>
        <div className="grid md:grid-cols-2 xl:grid-cols-3 gap-6 min-w-0 [&>div]:min-w-0">
          {memberPaths.map(({ icon: Icon, title, blurb, steps, cta, to }, index) => (
            <Card
              key={title}
              className={`p-7 flex flex-col bg-buddy-surface ${
                index === 0 ? 'md:col-span-2 xl:col-span-1' : ''
              }`}
            >
              <div className="flex items-center gap-3 mb-3">
                <span className="w-10 h-10 rounded-xl bg-buddy-green/10 flex items-center justify-center flex-shrink-0">
                  <Icon size={20} className="text-buddy-green" />
                </span>
                <h3 className="font-heading text-lg font-semibold leading-tight">{title}</h3>
              </div>
              <p className="text-sm text-buddy-text-secondary mb-4">{blurb}</p>
              <ol className="space-y-2.5 mb-6">
                {steps.map((step, stepIndex) => (
                  <li key={step} className="flex items-start gap-2 text-sm">
                    <span className="mt-0.5 w-5 h-5 rounded-full bg-buddy-surface-raised text-[10px] font-mono font-bold flex items-center justify-center flex-shrink-0">
                      {stepIndex + 1}
                    </span>
                    <span className="text-buddy-text-secondary">{step}</span>
                  </li>
                ))}
              </ol>
              <Link to={to} className="mt-auto">
                <Button variant="outline" className="w-full gap-2">
                  {cta} <ChevronRight size={16} />
                </Button>
              </Link>
            </Card>
          ))}
        </div>
      </section>

      <ProductTour />

      {/* ── 4. FEATURE SHOWCASE ── */}
      <section
        id="showcase"
        className="max-w-6xl mx-auto px-6 py-24 scroll-mt-16"
        onMouseEnter={() => setFeaturePaused(true)}
        onMouseLeave={() => setFeaturePaused(false)}
        onFocus={() => setFeaturePaused(true)}
        onBlur={() => setFeaturePaused(false)}
      >
        <h2 className="font-display text-3xl font-extrabold text-center mb-4">
          Everything in <span className="text-buddy-green">One Place</span>
        </h2>
        <p className="text-buddy-text-secondary text-center mb-12">
          All the tools you need to reach your fitness goals.
        </p>

        <div className="flex flex-nowrap gap-2 mb-8 overflow-x-auto scrollbar-hide px-2 py-1 snap-x justify-start sm:justify-center">
          {[
            'live',
            'gyms',
            'trainers',
            'sessions',
            'marketplace',
            'events',
            'communities',
            'routines',
            'wallet',
            'analytics',
            'business',
            'safety',
          ].map((key) => {
            const tabIcons: Record<string, React.ReactNode> = {
              live: <Radio size={16} />,
              gyms: <Dumbbell size={16} />,
              trainers: <GraduationCap size={16} />,
              sessions: <CalendarDays size={16} />,
              marketplace: <Utensils size={16} />,
              events: <QrCode size={16} />,
              communities: <MessageCircle size={16} />,
              routines: <Flame size={16} />,
              wallet: <Sparkles size={16} />,
              analytics: <Activity size={16} />,
              business: <Briefcase size={16} />,
              safety: <HeartPulse size={16} />,
            };
            return (
              <button
                key={key}
                onClick={() => {
                  setActiveFeature(key);
                  setAutoRotate(false);
                }}
                aria-pressed={activeFeature === key}
                className={`px-5 py-2.5 rounded-full text-sm font-medium whitespace-nowrap shrink-0 snap-start transition-colors flex items-center gap-2 ${
                  activeFeature === key
                    ? 'bg-buddy-green text-buddy-black'
                    : 'text-buddy-text-secondary hover:text-buddy-text-primary border border-buddy-surface'
                }`}
              >
                {tabIcons[key]} {features[key as keyof typeof features].title}
              </button>
            );
          })}
        </div>

        <Card className="p-6 sm:p-8 md:p-12 overflow-hidden">
          <div className="grid md:grid-cols-2 gap-8 items-center min-w-0">
            <div className="min-w-0">
              <h3 className="font-heading text-2xl font-semibold mb-4 break-words">
                {active.title}
              </h3>
              <p className="text-buddy-text-secondary mb-6">
                {active.desc}
              </p>
              <ul className="space-y-3">
                {active.points.map((point) => (
                  <li key={point} className="flex items-start gap-2 text-sm">
                    <Check size={16} className="text-buddy-green mt-0.5 flex-shrink-0" />
                    <span>{point}</span>
                  </li>
                ))}
              </ul>
            </div>
            <div className="bg-buddy-surface rounded-2xl p-8 flex items-center justify-center">
              {(() => {
                const featureIcons: Record<string, React.ReactNode> = {
                  live: <Radio size={96} className="text-buddy-green" />,
                  gyms: <Dumbbell size={96} className="text-buddy-green" />,
                  trainers: <GraduationCap size={96} className="text-buddy-green" />,
                  sessions: <CalendarDays size={96} className="text-buddy-green" />,
                  marketplace: <Utensils size={96} className="text-buddy-green" />,
                  events: <QrCode size={96} className="text-buddy-green" />,
                  communities: <MessageCircle size={96} className="text-buddy-green" />,
                  routines: <Flame size={96} className="text-buddy-green" />,
                  wallet: <Sparkles size={96} className="text-buddy-green" />,
                  analytics: <Activity size={96} className="text-buddy-green" />,
                  business: <Briefcase size={96} className="text-buddy-green" />,
                  safety: <HeartPulse size={96} className="text-buddy-green" />,
                };
                return featureIcons[activeFeature];
              })()}
            </div>
          </div>
        </Card>
      </section>

      {/* ── 5. OUR MISSION + ROADMAP ── */}
      <section className="max-w-6xl mx-auto px-6 py-24">
        <h2 className="font-display text-3xl font-extrabold text-center mb-4">
          Our <span className="text-buddy-green">Mission</span>
        </h2>
        <p className="text-buddy-text-secondary text-center mb-16 max-w-2xl mx-auto">
          BuddyUp Fit exists to make consistency social. These are the goals we're building towards.
        </p>
        <div className="grid md:grid-cols-3 gap-6 min-w-0 [&>div]:min-w-0">
          {lifetimeGoals.map(({ icon: Icon, title, desc }) => (
            <Card key={title} className="p-8 bg-buddy-surface-raised">
              <div className="mb-6 flex justify-center">
                <Icon size={48} className="text-buddy-green" />
              </div>
              <h3 className="font-heading text-xl font-semibold mb-3">{title}</h3>
              <p className="text-buddy-text-secondary">{desc}</p>
            </Card>
          ))}
        </div>
      </section>

      {/* ── 6. TRAINERS CTA ── */}
      <section className="py-24">
        <div className="max-w-4xl mx-auto px-6 text-center">
          <GraduationCap size={48} className="text-buddy-green mx-auto" />
          <h2 className="font-display text-3xl font-extrabold mt-6 mb-4">
            Are you a trainer or health professional?
          </h2>
          <p className="text-buddy-text-secondary max-w-xl mx-auto mb-4">
            BuddyUp Fit helps you reach clients, run live sessions, and build your fitness
            community. Verified profiles. Real revenue.
          </p>
          <p className="text-sm text-buddy-text-secondary max-w-xl mx-auto mb-8">
            Train where your clients are — in person, online, or on the move. Already coaching at a
            gym? Bring your classes and clients with you. Prelaunch onboarding collects your intro
            video and credentials for verification.
          </p>
          <div className="flex flex-col sm:flex-row gap-4 justify-center">
            <Button size="lg" className="gap-2" onClick={() => navigate('/login?next=/')}>
              Join as a Trainer <ChevronRight size={18} />
            </Button>
            {TRAINER_INTAKE_FORM_URL ? (
              <a href={TRAINER_INTAKE_FORM_URL} target="_blank" rel="noreferrer noopener">
                <Button size="lg" variant="outline" className="gap-2">
                  Book a prelaunch slot
                </Button>
              </a>
            ) : (
              <Button
                size="lg"
                variant="outline"
                className="gap-2"
                onClick={() => navigate('/login?next=/')}
              >
                Sign in
              </Button>
            )}
          </div>
        </div>
      </section>

      {/* ── 7. GYM FOUNDERS CTA ── */}
      <section className="py-24 border-t border-buddy-surface">
        <div className="max-w-4xl mx-auto px-6 text-center">
          <Building2 size={48} className="text-buddy-green mx-auto" />
          <h2 className="font-display text-3xl font-extrabold mt-6 mb-4">
            Run a gym? Bring it to BuddyUp Fit
          </h2>
          <p className="text-buddy-text-secondary max-w-xl mx-auto mb-4">
            Build a paid or free fitness community. Set a schedule. Grow your tribe.
          </p>
          <p className="text-sm text-buddy-text-secondary max-w-xl mx-auto mb-8">
            List your nearby physical space, run virtual classes, or do both as a hybrid gym — with
            verified badges and member reviews at launch. Gyms can also offload their coaches onto
            the platform, so your trainers keep earning between floor shifts.
          </p>
          <div className="flex flex-col sm:flex-row gap-4 justify-center">
            <Button size="lg" className="gap-2" onClick={() => navigate('/login?next=/')}>
              Create a Gym <Dumbbell size={18} />
            </Button>
            {GYM_SUITE_FORM_URL ? (
              <a href={GYM_SUITE_FORM_URL} target="_blank" rel="noreferrer noopener">
                <Button size="lg" variant="outline" className="gap-2">
                  Book a gym-suite slot
                </Button>
              </a>
            ) : (
              <Button
                size="lg"
                variant="outline"
                className="gap-2"
                onClick={() => navigate('/login?next=/')}
              >
                Sign in
              </Button>
            )}
          </div>
        </div>
      </section>

      {/* ── 8. EARLY ACCESS & PLANS ── */}
      <section id="plans" className="relative max-w-6xl mx-auto px-6 py-24 scroll-mt-16">
        <div className="text-center mb-14">
          <span className="section-label">Plans</span>
          <h2 className="font-display text-3xl sm:text-4xl font-extrabold mt-3 mb-4">
            Free while we <span className="text-buddy-green">build together</span>
          </h2>
          <p className="text-buddy-text-secondary max-w-2xl mx-auto">
            Members and professionals use BuddyUp Fit free during early access. Gyms and
            companies get a plan scoped to their size.
          </p>
        </div>
        <div className="grid md:grid-cols-2 xl:grid-cols-4 gap-6 min-w-0 [&>div]:min-w-0">
          {earlyAccessPlans.map((plan) => (
            <Card
              key={plan.name}
              className={`p-7 relative flex flex-col ${
                plan.popular
                  ? 'border-2 border-buddy-green bg-buddy-surface-raised'
                  : 'bg-buddy-surface'
              }`}
            >
              {plan.popular && (
                <div className="absolute -top-3 left-1/2 -translate-x-1/2 bg-buddy-green text-buddy-black text-[10px] font-bold px-3 py-1 rounded-full uppercase tracking-wide">
                  Early access
                </div>
              )}
              <h3 className="font-heading text-lg font-semibold">{plan.name}</h3>
              <div className="mt-3">
                <span className="font-display text-3xl font-extrabold">{plan.price}</span>
              </div>
              <p className="text-xs text-buddy-text-secondary mt-1 mb-5">{plan.note}</p>
              <ul className="space-y-2.5 mb-7">
                {plan.features.map((feature) => (
                  <li key={feature} className="flex items-start gap-2 text-sm">
                    <Check size={14} className="text-buddy-green mt-0.5 flex-shrink-0" />
                    {feature}
                  </li>
                ))}
              </ul>
              <Button
                variant={plan.popular ? 'primary' : 'outline'}
                className="w-full mt-auto"
                onClick={() => {
                  if (plan.action === 'signin') navigate('/login?next=/');
                  else if (plan.action === 'gym') setSupportOpen(true);
                  else requestWaitlistInterest('corporate');
                }}
              >
                {plan.cta}
              </Button>
            </Card>
          ))}
        </div>
        <p className="text-center text-sm text-buddy-text-secondary mt-10">
          Gym tiers and corporate packages are scoped on a call.{' '}
          <a href="#waitlist" className="text-buddy-green hover:underline font-semibold">
            Join the waiting list
          </a>
          .
        </p>
      </section>

      {/* ── 9. APP DOWNLOAD ── */}
      <section className="bg-buddy-surface py-24">
        <div className="max-w-4xl mx-auto px-6 text-center">
          <Download size={48} className="mx-auto text-buddy-green mb-6" />
          <h2 className="font-display text-3xl font-extrabold mb-4">Train anytime, anywhere</h2>
          <p className="text-buddy-text-secondary mb-8">
            {isMobile || isTablet
              ? 'Get the BuddyUp Fit app on your phone.'
              : 'Get the BuddyUp Fit app on any device.'}
          </p>
          <div className="mb-8">
            <Button
              size="lg"
              variant="outline"
              className="gap-2"
              onClick={() => setInstallWaitlistOpen(true)}
            >
              <BellRing size={18} /> Notify me when the app is out
            </Button>
          </div>
          <div className="flex gap-4 justify-center flex-wrap">
            {(isMobile || isTablet) && (
              <div className="flex flex-col items-center gap-4 w-full max-w-md">
                {isInstalled ? (
                  <a
                    href={APP_URL}
                    className="inline-flex items-center gap-3 bg-buddy-green text-buddy-black rounded-2xl px-6 py-4 hover:brightness-110 transition-all w-full justify-center font-heading font-semibold"
                  >
                    <Smartphone size={24} />
                    <div className="text-left">
                      <p className="text-xs opacity-70">Installed</p>
                      <p className="font-heading font-semibold">Open BuddyUp Fit app</p>
                    </div>
                  </a>
                ) : canInstall ? (
                  <button
                    type="button"
                    onClick={installPwa}
                    className="inline-flex items-center gap-3 bg-buddy-green text-buddy-black rounded-2xl px-6 py-4 hover:brightness-110 transition-all w-full justify-center"
                  >
                    <Download size={24} />
                    <div className="text-left">
                      <p className="text-xs opacity-70">Free · under a minute</p>
                      <p className="font-heading font-semibold">Install BuddyUp Fit app</p>
                    </div>
                  </button>
                ) : os === 'ios' ? (
                  <Card className="p-5 bg-buddy-black text-left w-full">
                    <p className="font-heading font-semibold text-sm mb-2">Install in 3 taps</p>
                    <ol className="text-sm text-buddy-text-secondary space-y-1.5 list-decimal list-inside">
                      <li>
                        Tap the <span className="text-buddy-text-primary font-medium">Share</span>{' '}
                        button below
                      </li>
                      <li>
                        Choose{' '}
                        <span className="text-buddy-text-primary font-medium">
                          Add to Home Screen
                        </span>
                      </li>
                      <li>
                        Tap <span className="text-buddy-text-primary font-medium">Add</span> — find
                        BuddyUp Fit on your home screen
                      </li>
                    </ol>
                  </Card>
                ) : (
                  <Card className="p-5 bg-buddy-black text-left w-full">
                    <p className="font-heading font-semibold text-sm mb-2">Install in 3 taps</p>
                    <ol className="text-sm text-buddy-text-secondary space-y-1.5 list-decimal list-inside">
                      <li>
                        Tap the <span className="text-buddy-text-primary font-medium">⋮ menu</span>{' '}
                        (top right)
                      </li>
                      <li>
                        Choose{' '}
                        <span className="text-buddy-text-primary font-medium">Install app</span> or{' '}
                        <span className="text-buddy-text-primary font-medium">
                          Add to Home screen
                        </span>
                      </li>
                      <li>Confirm — find BuddyUp Fit on your home screen</li>
                    </ol>
                  </Card>
                )}
              </div>
            )}
            {isDesktop && (
              <div className="flex flex-col items-center gap-4 w-full max-w-md">
                <button
                  type="button"
                  onClick={installPwa}
                  disabled={!canInstall}
                  className="inline-flex items-center gap-3 bg-buddy-black rounded-2xl px-6 py-4 hover:bg-buddy-surface-raised transition-colors disabled:opacity-50 disabled:cursor-not-allowed w-full justify-center"
                >
                  <Monitor size={24} className="text-buddy-text-secondary" />
                  <div className="text-left">
                    <p className="text-xs text-buddy-text-secondary">Desktop & PWA</p>
                    <p className="font-heading font-semibold">
                      {canInstall ? 'Install BuddyUp Fit' : 'Open Web App'}
                    </p>
                  </div>
                </button>
                {!canInstall && (
                  <a href={APP_URL} className="text-sm text-buddy-green hover:underline">
                    Use the web app directly
                  </a>
                )}
              </div>
            )}
          </div>
          {/* Android direct download — resolve the latest compatible split APK. */}
          {os === 'android' && (
            <div className="mt-8 text-center">
              <a
                href={androidApkUrl}
                download
                className="inline-flex items-center gap-2 bg-buddy-green text-buddy-black rounded-2xl px-6 py-4 hover:brightness-110 transition-all"
              >
                <Download size={20} />
                <span className="font-heading font-semibold">
                  Download BuddyUp Fit · {androidAbi} APK
                </span>
              </a>
              <p className="text-xs text-buddy-text-secondary mt-3">
                Latest compatible Android release · under 90 MB
              </p>
            </div>
          )}
          {isDesktop && !canInstall && (
            <p className="text-xs text-buddy-text-secondary mt-6">
              On desktop you can install BuddyUp Fit as a PWA from your browser's address bar, or
              use it directly in the browser.
            </p>
          )}
        </div>
      </section>

      {/* ── 10. SUPPORT + WAITLIST ── */}
      <section id="waitlist" className="max-w-5xl mx-auto px-6 py-24 scroll-mt-16">
        <h2 className="font-display text-3xl font-extrabold text-center mb-4">
          Fuel the <span className="text-buddy-green">mission</span>
        </h2>
        <p className="text-buddy-text-secondary text-center mb-12 max-w-2xl mx-auto">
          BuddyUp Fit is free for everyone. Chip in to keep us going, or sign in to start training.
        </p>
        <div className="grid md:grid-cols-2 gap-6 min-w-0 [&>div]:min-w-0">
          <Card className="p-8 bg-buddy-surface flex flex-col">
            <h3 className="font-heading text-xl font-semibold mb-2">Support BuddyUp Fit</h3>
            <p className="text-sm text-buddy-text-secondary mb-6">
              Your contribution keeps the lights on and new features coming. Brands can partner with
              us to reach Kenya&apos;s fitness family.
            </p>
            <div className="flex flex-col gap-3 mt-auto">
              {FUNDRAISER_URL ? (
                <a
                  href={FUNDRAISER_URL}
                  target="_blank"
                  rel="noreferrer noopener"
                  className="flex items-start gap-3 rounded-2xl border border-buddy-surface-raised p-4 text-left hover:bg-buddy-surface-raised transition-colors"
                >
                  <span className="flex-shrink-0 w-10 h-10 rounded-full bg-buddy-green/15 flex items-center justify-center">
                    <Heart size={18} className="text-buddy-green" />
                  </span>
                  <span>
                    <span className="block font-heading font-semibold text-sm">Donate</span>
                    <span className="block text-xs text-buddy-text-secondary mt-0.5">
                      Chip in to keep BuddyUp Fit free for everyone.
                    </span>
                  </span>
                </a>
              ) : null}
              {PLEDGE_FORM_URL ? (
                <a
                  href={PLEDGE_FORM_URL}
                  target="_blank"
                  rel="noreferrer noopener"
                  className="flex items-start gap-3 rounded-2xl border border-buddy-surface-raised p-4 text-left hover:bg-buddy-surface-raised transition-colors"
                >
                  <span className="flex-shrink-0 w-10 h-10 rounded-full bg-buddy-green/15 flex items-center justify-center">
                    <ClipboardList size={18} className="text-buddy-green" />
                  </span>
                  <span>
                    <span className="block font-heading font-semibold text-sm">Pledge funding</span>
                    <span className="block text-xs text-buddy-text-secondary mt-0.5">
                      Pledge now — we&apos;ll be in touch about next steps.
                    </span>
                  </span>
                </a>
              ) : null}
              {PARTNERSHIP_FORM_URL ? (
                <a
                  href={PARTNERSHIP_FORM_URL}
                  target="_blank"
                  rel="noreferrer noopener"
                  className="flex items-start gap-3 rounded-2xl border border-buddy-surface-raised p-4 text-left hover:bg-buddy-surface-raised transition-colors"
                >
                  <span className="flex-shrink-0 w-10 h-10 rounded-full bg-buddy-green/15 flex items-center justify-center">
                    <Briefcase size={18} className="text-buddy-green" />
                  </span>
                  <span>
                    <span className="block font-heading font-semibold text-sm">
                      Partnership proposal for brands
                    </span>
                    <span className="block text-xs text-buddy-text-secondary mt-0.5">
                      Sponsor challenges, events, and gym spaces.
                    </span>
                  </span>
                </a>
              ) : (
                <button
                  type="button"
                  onClick={() => setSupportOpen(true)}
                  className="flex items-start gap-3 rounded-2xl border border-buddy-surface-raised p-4 text-left hover:bg-buddy-surface-raised transition-colors"
                >
                  <span className="flex-shrink-0 w-10 h-10 rounded-full bg-buddy-green/15 flex items-center justify-center">
                    <Briefcase size={18} className="text-buddy-green" />
                  </span>
                  <span>
                    <span className="block font-heading font-semibold text-sm">
                      Partnership proposal for brands
                    </span>
                    <span className="block text-xs text-buddy-text-secondary mt-0.5">
                      Sponsor challenges, events, and gym spaces.
                    </span>
                  </span>
                </button>
              )}
              {INVESTOR_FORM_URL ? (
                <a
                  href={INVESTOR_FORM_URL}
                  target="_blank"
                  rel="noreferrer noopener"
                  className="flex items-start gap-3 rounded-2xl border border-buddy-surface-raised p-4 text-left hover:bg-buddy-surface-raised transition-colors"
                >
                  <span className="flex-shrink-0 w-10 h-10 rounded-full bg-buddy-green/15 flex items-center justify-center">
                    <TrendingUp size={18} className="text-buddy-green" />
                  </span>
                  <span>
                    <span className="block font-heading font-semibold text-sm">
                      Investor relations
                    </span>
                    <span className="block text-xs text-buddy-text-secondary mt-0.5">
                      Backing BuddyUp Fit? Let&apos;s talk.
                    </span>
                  </span>
                </a>
              ) : (
                <button
                  type="button"
                  onClick={() => setSupportOpen(true)}
                  className="flex items-start gap-3 rounded-2xl border border-buddy-surface-raised p-4 text-left hover:bg-buddy-surface-raised transition-colors"
                >
                  <span className="flex-shrink-0 w-10 h-10 rounded-full bg-buddy-green/15 flex items-center justify-center">
                    <TrendingUp size={18} className="text-buddy-green" />
                  </span>
                  <span>
                    <span className="block font-heading font-semibold text-sm">
                      Investor relations
                    </span>
                    <span className="block text-xs text-buddy-text-secondary mt-0.5">
                      Backing BuddyUp Fit? Let&apos;s talk.
                    </span>
                  </span>
                </button>
              )}
              {!FUNDRAISER_URL &&
              !PLEDGE_FORM_URL &&
              !PARTNERSHIP_FORM_URL &&
              !INVESTOR_FORM_URL ? (
                <Button onClick={() => setSupportOpen(true)} className="w-full">
                  <Heart size={16} /> Support us
                </Button>
              ) : null}
            </div>
          </Card>
          <Card className="p-8 bg-buddy-surface text-center">
            <h3 className="font-heading text-xl font-semibold mb-2">Ready to train?</h3>
            <p className="text-sm text-buddy-text-secondary mb-6">
              Sign in to join your fitness family — gyms, trainers, live sessions, and your crew
              await.
            </p>
            <Button className="w-full" onClick={() => navigate('/login?next=/')}>
              Sign in to BuddyUp
            </Button>
          </Card>
        </div>
      </section>

      {/* ── 11. FOOTER ── */}
      <footer className="border-t border-buddy-surface py-16">
        <div className="max-w-6xl mx-auto px-6">
          <div className="grid md:grid-cols-4 gap-8 mb-12">
            <div>
              <Logo size="md" className="mb-2" />
              <p className="text-sm text-buddy-text-secondary">Find your fitness family.</p>
            </div>
            <div>
              <h4 className="font-heading font-semibold text-sm mb-4">Features</h4>
              <div className="space-y-2 text-sm text-buddy-text-secondary">
                <p>Train &amp; Book</p>
                <p>Gyms &amp; Studios</p>
                <p>Marketplace &amp; Shops</p>
                <p>Community</p>
                <p>Wallet &amp; Artifacts</p>
                <p>Routines &amp; Progress</p>
                <p>Business Tools</p>
              </div>
            </div>
            <div>
              <h4 className="font-heading font-semibold text-sm mb-4">For</h4>
              <div className="space-y-2 text-sm text-buddy-text-secondary">
                <p>Members</p>
                <p>Trainers &amp; Practitioners</p>
                <p>Gym Owners</p>
                <p>Shops &amp; Brands</p>
                <p>Event Organisers</p>
                <p>Couriers</p>
              </div>
            </div>
            <div>
              <h4 className="font-heading font-semibold text-sm mb-4">Company</h4>
              <div className="space-y-2 text-sm text-buddy-text-secondary">
                <Link to="/terms" className="block hover:text-buddy-text-primary">
                  Terms of Service
                </Link>
                <Link to="/privacy" className="block hover:text-buddy-text-primary">
                  Privacy Policy
                </Link>
                <Link to="/community-guidelines" className="block hover:text-buddy-text-primary">
                  Community Guidelines
                </Link>
                <Link to="/teen-safety" className="block hover:text-buddy-text-primary">
                  Teen &amp; Guardian Safety
                </Link>
                <Link to="/cookie-policy" className="block hover:text-buddy-text-primary">
                  Cookie Policy
                </Link>
                <Link to="/medical-disclaimer" className="block hover:text-buddy-text-primary">
                  Medical Disclaimer
                </Link>
                <Link to="/sponsorship-policy" className="block hover:text-buddy-text-primary">
                  Sponsorship Policy
                </Link>
                <Link to="/help" className="block hover:text-buddy-text-primary">
                  Help
                </Link>
                <Link to="/about" className="block hover:text-buddy-text-primary">
                  About Us
                </Link>
                <Link to="/careers" className="block hover:text-buddy-text-primary">
                  Careers
                </Link>
                <Link to="/contact" className="block hover:text-buddy-text-primary">
                  Contact Us
                </Link>
                <button
                  onClick={() => setSupportOpen(true)}
                  className="block hover:text-buddy-text-primary"
                >
                  Fund Us
                </button>
              </div>
            </div>
          </div>
          <div className="grid md:grid-cols-2 gap-8 mb-12 border-t border-buddy-surface pt-12">
            <div>
              <h4 className="font-heading font-semibold text-sm mb-4">Contact</h4>
              <p className="text-sm text-buddy-text-secondary mb-2">
                Prefer email? Reach us directly at{' '}
                <a
                  href={mailtoLink('direct')}
                  className="text-buddy-green hover:underline break-all"
                >
                  {CONTACT_EMAILS.direct}
                </a>
              </p>
              <p className="text-xs text-buddy-text-secondary">
                Partnerships, gym onboarding, press, or support — one inbox, routed to the right
                team.
              </p>
            </div>
            <Card className="p-6 bg-buddy-surface">
              <ContactForm />
            </Card>
          </div>
          <div className="border-t border-buddy-surface pt-8 flex flex-col md:flex-row justify-between items-center gap-4">
            <p className="text-xs text-buddy-text-secondary">
              &copy; 2026 BuddyUp Fit. All rights reserved.
            </p>
            <div className="flex gap-6 text-sm text-buddy-text-secondary">
              <span className="hover:text-buddy-text-primary cursor-pointer">Instagram</span>
              <span className="hover:text-buddy-text-primary cursor-pointer">TikTok</span>
              <span className="hover:text-buddy-text-primary cursor-pointer">YouTube</span>
              <span className="hover:text-buddy-text-primary cursor-pointer">Twitter/X</span>
            </div>
          </div>
        </div>
      </footer>
      <SupportDialog open={supportOpen} onClose={() => setSupportOpen(false)} />
      <Modal
        isOpen={installWaitlistOpen}
        onClose={() => setInstallWaitlistOpen(false)}
        title="Get notified at launch"
        size="md"
      >
        <WaitlistForm />
      </Modal>
    </div>
  );
}
