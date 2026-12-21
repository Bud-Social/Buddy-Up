import { Link } from 'react-router-dom';
import {
  Activity, ArrowRight, Briefcase, CalendarDays, Dumbbell, Flame,
  GraduationCap, HeartPulse, MessagesSquare, QrCode, Radio, Utensils, Wallet,
} from 'lucide-react';
import { Button } from '@/components/ui/Button';
import { Card } from '@/components/ui/Card';
import { Navbar } from '@/components/landing/Navbar';

const SERVICES: {
  key: string;
  icon: typeof Radio;
  title: string;
  story: string;
  points: string[];
  cta: string;
  to: string;
}[] = [
  {
    key: 'live',
    icon: Radio,
    title: 'Live Workouts',
    story: 'Fitness is better together in real time. Drop into a live HIIT class, flow through sunrise yoga, or let a Random Drop surprise you — led by real trainers and surrounded by real buddies.',
    points: ['Open Sweat, Buddy Circle and Random Drop', 'Gym-scheduled lives with RSVP', 'Co-host invites, chat and reactions', 'Replays when the host keeps them'],
    cta: 'Browse live sessions',
    to: '/lives',
  },
  {
    key: 'gyms',
    icon: Dumbbell,
    title: 'Gyms & Studios',
    story: 'Your fitness family needs a home. Discover nearby gyms that fit your taste and budget across Regular, Mid-Level and Executive tiers, or run your own physical, virtual or hybrid gym.',
    points: ['Physical, virtual and hybrid gyms', 'Regular, Mid-Level and Executive tiers', 'Gym wallet with revenue splits', 'Membership, invites and join requests', 'Trainer, moderator and owner roles'],
    cta: 'Discover gyms',
    to: '/gyms',
  },
  {
    key: 'trainers',
    icon: GraduationCap,
    title: 'Trainers & Practitioners',
    story: 'General advice is free everywhere; accountability from a verified professional is rare. Find certified trainers, coaches, therapists and health practitioners — mobile, near you, virtual, or affiliated with your gym.',
    points: ['Verified badges and reviews', '1:1 booking with escrow', 'Async programmes and meal plans', 'Availability calendars'],
    cta: 'Find your trainer',
    to: '/trainers',
  },
  {
    key: 'sessions',
    icon: CalendarDays,
    title: 'Sessions & Booking',
    story: 'One place for every booking: upcoming and past 1:1 sessions, recurring series, programmes, meal plans and orders. Professionals manage offerings and availability from the same screen.',
    points: ['Upcoming and past bookings', 'Recurring sessions with per-session charges', 'Completion evidence and reviews', 'Manage offerings and schedule'],
    cta: 'Open sessions',
    to: '/sessions',
  },
  {
    key: 'marketplace',
    icon: Utensils,
    title: 'Marketplace & Shops',
    story: 'Fuel the work. Meal plans from verified nutritionists, training programmes from certified coaches, gear from trusted shops and tickets to real events — one wallet, zero guesswork.',
    points: ['Verified shops and creator studios', 'Meal plans, programmes, products and events', 'Inventory adjustments, imports and transfers', 'Pickup stations and courier delivery'],
    cta: 'Shop the marketplace',
    to: '/marketplace',
  },
  {
    key: 'events',
    icon: QrCode,
    title: 'Events & Organisers',
    story: 'Train for something. Sunrise runs, hybrid competitions, workshops and social meetups — in person, virtual or both, with tickets and QR check-in built in. Organisers get a dashboard for the door and attendance.',
    points: ['In-person, virtual and hybrid formats', 'Tickets with QR check-in', 'Organiser dashboard and attendee lists', 'Free and paid entry'],
    cta: 'Explore events',
    to: '/marketplace',
  },
  {
    key: 'communities',
    icon: MessagesSquare,
    title: 'Communities & Messaging',
    story: "Motivation fades; people who notice don't. Join communities around your goals and keep the conversation going in group chats — the buddy system, with receipts.",
    points: ['Goal-based communities', 'Group messages and buddy circles', 'Community posts and reactions', 'Buddies, routines and shared streaks'],
    cta: 'Meet your community',
    to: '/communities',
  },
  {
    key: 'routines',
    icon: Flame,
    title: 'Routines & Shared Goals',
    story: 'Consistency compounds. Build recurring habits with check-ins, attach a buddy as an accountability partner, and share the streak instead of carrying it alone.',
    points: ['Walking, running, cycling, hiking, gym or custom', 'Daily check-ins and streaks', 'Accountability partners', 'Highlights shared to your feed'],
    cta: 'Start a routine',
    to: '/routines',
  },
  {
    key: 'wallet',
    icon: Wallet,
    title: 'Wallet & Artifacts',
    story: 'One wallet for the whole platform. Earn artifacts from sales and tips, spend them on sessions and goods, gift them to your crew, or withdraw once verified.',
    points: ['Separate spendable and creator balances', 'Transfers, gifts and tips', 'M-Pesa and card top-ups', 'Withdrawals and payout history'],
    cta: 'Open your wallet',
    to: '/wallet',
  },
  {
    key: 'analytics',
    icon: Activity,
    title: 'Progress & Insights',
    story: 'What gets measured gets kept. GPS-track every run, walk, hike and ride, log strength and yoga, and watch streaks, distances and progress reports compound.',
    points: ['GPS activities with route maps', 'Strength, cardio, HIIT and yoga logs', 'Health insights and streaks', 'Shareable activity highlights'],
    cta: 'See your stats',
    to: '/analytics',
  },
  {
    key: 'business',
    icon: Briefcase,
    title: 'Creator & Business Tools',
    story: 'The operator side of the platform: run a shop, organise events, manage a pickup station, work as a courier, and track every application and payout in one place.',
    points: ['Creator studio and shop console', 'Event organiser dashboard', 'Courier and station consoles', 'Applications hub and payout setup'],
    cta: 'Open creator studio',
    to: '/marketplace/creator',
  },
  {
    key: 'safety',
    icon: HeartPulse,
    title: 'Trust & Safety',
    story: 'Verification, content ratings and real moderation make it safe to train with strangers. Guardians and privacy controls keep the people who need protection in charge.',
    points: ['Practitioner, trainer, shop and gym verification', 'Content ratings and age gates', 'Moderation and appeals', 'Guardians, consent and privacy'],
    cta: 'Read the guidelines',
    to: '/community-guidelines',
  },
];

export default function Services() {
  return (
    <div className="min-h-screen bg-buddy-black overflow-x-hidden">
      <Navbar />
      <header className="relative overflow-hidden">
        <div className="absolute inset-0 bg-gradient-to-b from-buddy-green/5 to-transparent pointer-events-none" />
        <div className="max-w-4xl mx-auto px-6 pt-28 pb-12 text-center relative z-10">
          <h1 className="font-display text-4xl sm:text-5xl font-extrabold text-buddy-text-primary dark:text-white mb-5 leading-tight">
            Everything your fitness life needs,<br />
            <span className="text-buddy-green">in one place.</span>
          </h1>
          <p className="text-lg text-buddy-text-secondary max-w-2xl mx-auto leading-relaxed">
            Buddies, gyms, trainers, sessions, shops, events, communities, routines, a wallet
            and the numbers that prove you&apos;re improving — every service, one fitness family.
          </p>
        </div>
      </header>

      <main className="max-w-5xl mx-auto px-6 pb-24 space-y-6">
        {SERVICES.map(({ key, icon: Icon, title, story, points, cta, to }, i) => (
          <section key={key} id={`service-${key}`} className="scroll-mt-20">
            <Card className={`p-6 sm:p-8 bg-buddy-surface ${i % 2 === 1 ? 'md:ml-12' : 'md:mr-12'}`}>
              <div className="flex items-start gap-4">
                <span className="flex-shrink-0 w-12 h-12 rounded-2xl bg-buddy-green/10 flex items-center justify-center">
                  <Icon size={24} className="text-buddy-green" />
                </span>
                <div className="min-w-0">
                  <h2 className="font-display text-2xl font-extrabold mb-2">{title}</h2>
                  <p className="text-buddy-text-secondary leading-relaxed mb-5">{story}</p>
                  <ul className="grid sm:grid-cols-2 gap-2 mb-6">
                    {points.map((p) => (
                      <li key={p} className="flex items-start gap-2 text-sm">
                        <span className="mt-1.5 w-1.5 h-1.5 rounded-full bg-buddy-green flex-shrink-0" />
                        <span>{p}</span>
                      </li>
                    ))}
                  </ul>
                  <Link to={to}>
                    <Button variant="outline" className="gap-2">
                      {cta} <ArrowRight size={16} />
                    </Button>
                  </Link>
                </div>
              </div>
            </Card>
          </section>
        ))}

        <Card className="p-8 bg-buddy-surface text-center">
          <h2 className="font-display text-2xl font-extrabold mb-3">
            Ready when you are. <span className="text-buddy-green">Start free.</span>
          </h2>
          <p className="text-buddy-text-secondary mb-6 max-w-xl mx-auto">
            Members and professionals are free during early access. Gyms and companies
            get a plan scoped to their size. Join the waiting list for the next cohort.
          </p>
          <Link to="/#waitlist">
            <Button size="lg">Join the waiting list</Button>
          </Link>
        </Card>
      </main>
    </div>
  );
}
