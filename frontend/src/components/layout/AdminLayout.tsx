import { Outlet, Link, NavLink } from 'react-router-dom';
import {
  ArrowLeft, BarChart3, BrainCircuit, Building2, CreditCard, Dumbbell, LayoutDashboard,
  RadioTower, ShieldCheck, BadgeCheck, ShoppingCart, Users, UsersRound, Bike,
  Gavel, ScrollText, Mail, KeyRound, UserCheck, CalendarDays, FolderOpen,
} from 'lucide-react';
import { Logo } from '@/components/ui/Logo';
import { useAdminCapabilities } from '@/hooks/useAdminCapabilities';

/**
 * Admin console shell.
 *
 * The header carries a prominent mode toggle: this console and the normal app
 * are two views of the *same* signed-in staff session. There is no
 * impersonation — "Back to app" is plain navigation to /feed and the user keeps
 * their own identity, permissions and audit trail. The active side of the toggle
 * is filled so the current mode is never ambiguous.
 */

const MODE_LINK_CLS =
  'inline-flex items-center gap-1.5 text-xs font-semibold px-3 py-2 rounded-lg transition-colors';

interface NavItem {
  to: string;
  label: string;
  icon: typeof Users;
  end?: boolean;
  /** Scope the backend requires for this area; hidden when the role lacks it. */
  scope?: string;
}

/** Domains first, then the pre-existing operational tools. */
const PRIMARY_NAV: NavItem[] = [
  // Overview leads: it is the platform-health probe and the page a staff user
  // should land on. It was reachable only by a Sidebar deep link, so the
  // console's front door used to open the model registry instead.
  { to: '/admin', label: 'Overview', icon: LayoutDashboard, end: true },
  { to: '/admin/models', label: 'Models', icon: BrainCircuit },
  { to: '/admin/analytics', label: 'Analytics', icon: BarChart3, scope: 'analytics.read' },
  { to: '/admin/users', label: 'Users', icon: Users, scope: 'users.read' },
  { to: '/admin/shops', label: 'Shops', icon: Building2, scope: 'shops.read' },
  { to: '/admin/orders', label: 'Orders', icon: ShoppingCart, scope: 'orders.read' },
  { to: '/admin/order-cases', label: 'Cases', icon: FolderOpen, scope: 'orders.cases.read' },
  { to: '/admin/gyms', label: 'Gyms', icon: Dumbbell, scope: 'gyms.read' },
  { to: '/admin/communities', label: 'Communities', icon: UsersRound, scope: 'communities.read' },
  { to: '/admin/stations', label: 'Stations', icon: RadioTower, scope: 'logistics.read' },
  { to: '/admin/delivery', label: 'Delivery', icon: Bike, scope: 'logistics.read' },
  { to: '/admin/event-organisers', label: 'Organisers', icon: CalendarDays, scope: 'events.applications.read' },
  { to: '/admin/wallet', label: 'Wallet', icon: CreditCard, scope: 'wallet.read' },
];

/**
 * Operational tools, separated from the domain pages by the divider in the nav.
 *
 * The split is not cosmetic. Everything above this line reads and acts on a
 * domain; everything on it decides *who may use* the domains above, or records
 * what was done. A support agent opening the console should be able to see at a
 * glance that granting, approving and the audit trail are a different kind of
 * surface from adjusting an order's status — and they are, because those pages
 * enforce two-person rules that the domain pages do not.
 */
const OPS_NAV: NavItem[] = [
  { to: '/admin/moderation', label: 'Moderation', icon: ShieldCheck },
  { to: '/admin/appeals', label: 'Appeals', icon: Gavel },
  { to: '/admin/approvals', label: 'Approvals', icon: UserCheck, scope: 'users.read' },
  { to: '/admin/audit', label: 'Audit', icon: ScrollText, scope: 'users.read' },
  { to: '/admin/email', label: 'Email', icon: Mail, scope: 'users.read' },
  { to: '/admin/staff', label: 'Staff', icon: KeyRound, scope: 'users' },
  { to: '/admin/verification', label: 'Verification', icon: BadgeCheck },
  { to: '/admin/guardians', label: 'Guardians', icon: ShieldCheck, scope: 'guardians.verifications.read' },
];

function navClass(isActive: boolean) {
  return `${MODE_LINK_CLS} ${
    isActive
      ? 'bg-buddy-green/15 text-buddy-green'
      : 'text-buddy-text-secondary hover:text-buddy-text-primary hover:bg-buddy-surface-raised'
  }`;
}

/**
 * One labelled row of section pills.
 *
 * The nav used to be a single wrapping run of eighteen pills. Even after the
 * wrap fix the two kinds of surface (domain tools vs. governance) blurred into
 * one long line on narrow screens. A fixed label column gives each row a
 * shared left edge, so the grouping reads at a glance instead of relying on a
 * hairline divider that wrapped away.
 */
function NavGroup({ label, items, can }: { label: string; items: NavItem[]; can: (scope?: string) => boolean }) {
  const visible = items.filter((item) => can(item.scope));
  if (!visible.length) return null;
  return (
    <div className="flex flex-wrap items-center gap-x-1.5 gap-y-1.5">
      <span className="w-14 sm:w-20 shrink-0 text-[10px] font-semibold uppercase tracking-wider text-buddy-text-secondary/70">
        {label}
      </span>
      {visible.map(({ to, label: itemLabel, icon: Icon, end }) => (
        <NavLink
          key={to}
          to={to}
          end={end}
          className={({ isActive }) => `${navClass(isActive)} flex-shrink-0`}
        >
          <Icon size={14} className="flex-shrink-0" /> {itemLabel}
        </NavLink>
      ))}
    </div>
  );
}

function ModeToggle() {
  return (
    <div
      className="flex items-center rounded-xl border border-buddy-surface-raised bg-buddy-surface p-0.5"
      role="group"
      aria-label="Switch between the admin console and the BuddyUp app"
    >
      {/* Not `end`: every /admin/* route is still the console, so the console
          side of the toggle stays lit the whole time. */}
      <NavLink to="/admin" className={({ isActive }) => navClass(isActive)}>
        <LayoutDashboard size={14} /> Admin
      </NavLink>
      <NavLink to="/feed" className={({ isActive }) => navClass(isActive)}>
        <ArrowLeft size={14} /> App
      </NavLink>
    </div>
  );
}

export function AdminLayout() {
  const { capabilities, can } = useAdminCapabilities();
  return (
    <div className="min-h-screen bg-buddy-black flex flex-col">
      <header className="sticky top-12 lg:top-0 z-30 border-b border-buddy-surface-raised bg-buddy-black/95 backdrop-blur-lg">
        <div className="max-w-6xl mx-auto px-4 h-16 flex items-center gap-4">
          <Link
            to="/feed"
            className="flex items-center gap-2 text-buddy-text-secondary hover:text-buddy-text-primary transition-colors text-sm"
          >
            <ArrowLeft size={18} />
            <span className="hidden sm:inline">Back to app</span>
          </Link>
          <div className="flex items-center gap-2 flex-1 min-w-0">
            <Logo size="sm" type="icon" />
            <div className="flex items-center gap-1.5 min-w-0">
              <LayoutDashboard size={18} className="text-buddy-green shrink-0" />
              <h1 className="font-display font-extrabold text-base sm:text-lg truncate">Admin</h1>
            </div>
            <span className="text-[10px] font-semibold uppercase tracking-wide text-buddy-green bg-buddy-green/15 px-2 py-0.5 rounded-full hidden sm:inline">
              Console
            </span>
          </div>
          <div className="flex items-center gap-2">
            <ModeToggle />
            <span className="text-[10px] sm:text-xs text-buddy-text-secondary bg-buddy-surface-raised px-2 py-1 rounded-full hidden md:inline">
              {capabilities?.role_display || 'Staff only'}
            </span>
          </div>
        </div>
        {/*
          * Two labelled rows instead of one wrapping run. Each row wraps on
          * its own, pills never compress (`flex-shrink-0`), and the label
          * column keeps both groups aligned so the domain/governance split
          * survives a narrow viewport.
          */}
        <nav
          className="px-4 max-w-6xl mx-auto pb-4 pt-1 space-y-1.5"
          aria-label="Admin sections"
        >
          <NavGroup label="Domains" items={PRIMARY_NAV} can={can} />
          <NavGroup label="Governance" items={OPS_NAV} can={can} />
        </nav>
      </header>
      <main className="flex-1 w-full max-w-6xl mx-auto px-4 py-6">
        <Outlet />
      </main>
      <footer className="border-t border-buddy-surface-raised py-4">
        <p className="text-center text-xs text-buddy-text-secondary">
          BuddyUp Fit Admin — people, marketplace, delivery &amp; platform health
        </p>
        <p className="text-center text-[11px] text-buddy-text-secondary/70 mt-1">
          You are signed in as yourself. Actions here are recorded against your staff account — read them
          back any time under <Link to="/admin/audit" className="text-buddy-green hover:underline">Audit</Link>.
        </p>
      </footer>
    </div>
  );
}