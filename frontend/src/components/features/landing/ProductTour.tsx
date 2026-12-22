import { useEffect, useRef, useState } from 'react';
import { ChevronLeft, ChevronRight, Pause, Play } from 'lucide-react';

import { isReducedMotionEnabled } from '@/lib/reducedMotion';

/**
 * A guided walk through the real product.
 *
 * Every image is an actual screenshot of the running app (captured from
 * app.buddyupfit.com's routes against a seeded account), not a mockup. The
 * captions describe where to click, so the section answers "how do I navigate
 * this?" rather than only "what does it look like?".
 */
export interface TourStop {
  id: string;
  title: string;
  caption: string;
  image: string;
  alt: string;
  /** Portrait capture shown in a phone frame instead of a browser frame. */
  phone?: boolean;
}

// Bump when the files under /tour change: the filenames are stable, so
// without this the CDN and browsers keep serving the previous captures.
const TOUR_ASSET_VERSION = '2026-12-22';
const tourAsset = (path: string) => `${path}?v=${TOUR_ASSET_VERSION}`;

export const TOUR_STOPS: TourStop[] = [
  {
    id: 'buddy-finder',
    title: 'Find your people',
    caption:
      'Sidebar → Find a Buddy. Pick what you want (walk, run, gym, hike, a coach…) and how (virtual, hybrid, in person, neighbourhood). Your search profile controls what others see.',
    image: '/tour/buddy-finder.webp',
    alt: 'Find a Buddy screen with intent and mode filters and a buddy search profile card.',
  },
  {
    id: 'lives',
    title: 'Drop into a live session',
    caption:
      'Lives → Live Now. Filter by discipline, join an Open Sweat room, or start your own with Go Live. Replays stay under the Replays tab.',
    image: '/tour/lives.webp',
    alt: 'Buddy Lives screen showing live categories and an Open Sweat session with a Join button.',
  },
  {
    id: 'sessions',
    title: 'Book a trainer or practitioner',
    caption:
      'Sessions & Orders. One place for upcoming and past 1:1 bookings, your programmes, meal plans and orders. Schedule opens your availability; Manage Offerings sets what you sell.',
    image: '/tour/sessions.webp',
    alt: 'Sessions and Orders screen with Sessions, Programmes, Meal Plans and Orders tabs.',
  },
  {
    id: 'gyms',
    title: 'Gyms that fit',
    caption:
      'Gyms → Discover. Filter by Virtual, Hybrid or Physical, by category, city, verified only, or near me. Regular, Mid-Level and Executive gyms sit side by side.',
    image: '/tour/gyms.webp',
    alt: 'Gyms discovery screen with format tabs, filters and a list of gyms.',
  },
  {
    id: 'marketplace',
    title: 'Shop the marketplace',
    caption:
      'Marketplace → Events, Meal Plans, Programmes or Products. Filters cover format, category and distance; My Tickets holds every ticket you bought, with QR check-in.',
    image: '/tour/marketplace.webp',
    alt: 'Marketplace screen with event filters for format and category.',
  },
  {
    id: 'events',
    title: 'Run events like a venue',
    caption:
      'Event organisers get their own dashboard: create events, check attendees in at the door, and track attendance. Approval comes through Applications in the sidebar.',
    image: '/tour/events.webp',
    alt: 'My events organiser dashboard with a New event button and an empty state.',
  },
  {
    id: 'communities',
    title: 'Join the conversation',
    caption:
      'Communities in the sidebar. Create one, join with an invite code, or share a public one. Posts, comments and reactions live inside the community.',
    image: '/tour/communities.webp',
    alt: 'Communities screen with a Create a community action and an empty state.',
  },
  {
    id: 'activities',
    title: 'Track everything you do',
    caption:
      'Activities. Log walks, runs, hikes, rides and workouts, follow a target, and see distance, time and calories. Share a highlight to your feed when you are done.',
    image: '/tour/activities.webp',
    alt: 'Activities screen with activity categories and a recent activities list.',
  },
  {
    id: 'routines',
    title: 'Build shared habits',
    caption:
      'Routines. Pick a type (walking, running, cycling, hiking, workout, gym), set a target, and attach a buddy as your accountability partner so the streak is shared.',
    image: '/tour/routines.webp',
    alt: 'Routines screen with routine types, a day strip and an accountability partner card.',
  },
  {
    id: 'wallet',
    title: 'Own your wallet',
    caption:
      'Wallet. Buy tokens, send or tip them, and withdraw once verified. Spendable balance and creator earnings are shown separately so you always know what you can spend.',
    image: '/tour/wallet.webp',
    alt: 'Wallet overview with spendable balance, Buy Tokens and Send or Tip actions.',
  },
  {
    id: 'insights',
    title: 'Know what works',
    caption:
      'Creator Insights. Source filters, totals for views, engagement, interactions, watch time and focus, then the post wheel and every post ranked.',
    image: '/tour/creator-insights.webp',
    alt: 'Creator Insights dashboard with totals, source filters and a focused post.',
  },
  {
    id: 'mobile',
    title: 'The same app, in your hand',
    caption:
      'The mobile layout puts the daily loop in the bottom bar: Home, Find, Live, Activities, Profile. The feed, marketplace and wallet are the same screens, reflowed.',
    image: '/tour/m-feed.webp',
    alt: 'Mobile feed with posts and the bottom navigation bar.',
    phone: true,
  },
];

export function ProductTour({ stops = TOUR_STOPS }: { stops?: TourStop[] }) {
  const [index, setIndex] = useState(0);
  const [playing, setPlaying] = useState(() => !isReducedMotionEnabled());
  const [paused, setPaused] = useState(false);
  const progressRef = useRef<HTMLSpanElement>(null);
  const stop = stops[index];

  useEffect(() => {
    if (!playing || paused) return;
    const id = window.setInterval(
      () => setIndex((current) => (current + 1) % stops.length),
      6000,
    );
    return () => window.clearInterval(id);
  }, [playing, paused, stops.length]);

  const go = (next: number) => {
    setIndex((next + stops.length) % stops.length);
    setPlaying(false);
  };

  return (
    <section id="tour" className="relative max-w-6xl mx-auto px-6 py-24 scroll-mt-16">
      <div className="text-center mb-12">
        <span className="section-label">Product tour</span>
        <h2 className="font-display text-3xl sm:text-4xl font-extrabold mt-3 mb-4">
          See it <span className="text-buddy-green">before</span> you sign up
        </h2>
        <p className="text-buddy-text-secondary max-w-2xl mx-auto">
          Real screens from the running app. Follow the numbered stops to learn where everything
          lives.
        </p>
      </div>

      <div
        className="grid lg:grid-cols-[1.35fr_1fr] gap-8 items-start"
        onMouseEnter={() => setPaused(true)}
        onMouseLeave={() => setPaused(false)}
        onFocus={() => setPaused(true)}
        onBlur={() => setPaused(false)}
      >
        {/* Screen */}
        <div className="glass-card overflow-hidden">
          <div className="flex items-center gap-2 px-4 py-3 border-b border-white/5">
            <span className="w-2.5 h-2.5 rounded-full bg-buddy-red/70" />
            <span className="w-2.5 h-2.5 rounded-full bg-buddy-gold/70" />
            <span className="w-2.5 h-2.5 rounded-full bg-buddy-green/70" />
            <span className="ml-3 text-[11px] text-buddy-text-secondary font-mono truncate">
              app.buddyupfit.com
            </span>
          </div>
          <div className={`bg-buddy-black ${stop.phone ? 'flex justify-center py-8' : ''}`}>
            <img
              key={stop.id}
              src={tourAsset(stop.image)}
              alt={stop.alt}
              width={stop.phone ? 300 : 1200}
              height={stop.phone ? 650 : 750}
              loading={index === 0 ? 'eager' : 'lazy'}
              className={
                stop.phone
                  ? 'w-[260px] sm:w-[300px] rounded-[2rem] border-4 border-buddy-surface-raised shadow-2xl'
                  : 'w-full h-auto'
              }
            />
          </div>
          <div className="flex items-center justify-between px-4 py-3 border-t border-white/5">
            <div className="flex items-center gap-2">
              <button
                type="button"
                onClick={() => go(index - 1)}
                aria-label="Previous stop"
                className="p-1.5 rounded-lg hover:bg-white/5 text-buddy-text-secondary"
              >
                <ChevronLeft size={18} />
              </button>
              <button
                type="button"
                onClick={() => go(index + 1)}
                aria-label="Next stop"
                className="p-1.5 rounded-lg hover:bg-white/5 text-buddy-text-secondary"
              >
                <ChevronRight size={18} />
              </button>
            </div>
            <div className="flex items-center gap-3">
              <span className="text-[11px] font-mono text-buddy-text-secondary">
                {index + 1} / {stops.length}
              </span>
              <button
                type="button"
                onClick={() => setPlaying((value) => !value)}
                aria-label={playing ? 'Pause tour' : 'Play tour'}
                className="p-1.5 rounded-lg hover:bg-white/5 text-buddy-green"
              >
                {playing ? <Pause size={16} /> : <Play size={16} />}
              </button>
            </div>
          </div>
          <span
            ref={progressRef}
            className="block h-0.5 bg-buddy-green transition-all duration-500"
            style={{ width: `${((index + 1) / stops.length) * 100}%` }}
          />
        </div>

        {/* Stops */}
        <div>
          <div className="mb-5">
            <h3 className="font-heading text-xl font-semibold mb-2">{stop.title}</h3>
            <p className="text-sm text-buddy-text-secondary leading-relaxed">{stop.caption}</p>
          </div>
          <ol className="space-y-1 max-h-[420px] overflow-y-auto pr-1">
            {stops.map((item, itemIndex) => (
              <li key={item.id}>
                <button
                  type="button"
                  onClick={() => go(itemIndex)}
                  aria-label={item.title}
                  aria-current={itemIndex === index}
                  className={`w-full text-left flex items-start gap-3 rounded-xl px-3 py-2.5 transition-colors ${
                    itemIndex === index
                      ? 'bg-buddy-green/10 text-buddy-text-primary'
                      : 'text-buddy-text-secondary hover:bg-white/5'
                  }`}
                >
                  <span
                    className={`mt-0.5 w-5 h-5 rounded-full text-[10px] font-mono font-bold flex items-center justify-center flex-shrink-0 ${
                      itemIndex === index
                        ? 'bg-buddy-green text-buddy-black'
                        : 'bg-buddy-surface-raised'
                    }`}
                  >
                    {itemIndex + 1}
                  </span>
                  <span className="text-sm">{item.title}</span>
                </button>
              </li>
            ))}
          </ol>
        </div>
      </div>

      <div className="glass-card mt-10 p-2 sm:p-3">
        <video
          className="w-full rounded-xl"
          src={tourAsset('/tour/tour.mp4')}
          poster={tourAsset('/tour/navigation-poster.webp')}
          controls
          muted
          loop
          playsInline
          preload="none"
        >
          Your browser does not support the tour video.
        </video>
        <p className="text-[11px] text-buddy-text-secondary px-2 py-2">
          Recorded walkthrough of the Flutter app, navigating the main services.
        </p>
      </div>
    </section>
  );
}
