import { useCallback, useEffect, useMemo, useState } from 'react';
import { Link } from 'react-router-dom';
import {
  Bike, Building2, CalendarDays, CreditCard, Dumbbell, KeyRound, LayoutDashboard, RadioTower,
  ShieldCheck, ShoppingCart, TrendingUp, Users, UsersRound, ChevronRight,
} from 'lucide-react';
import { Card } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { adminPortalApi, adminPortalErrorMessage, portalListItems } from '@/api/adminPortal';
import { verificationApi } from '@/api/verification';
import type { ApiResponse } from '@/types';
import { AdminErrorBanner } from './shared';
import { useAdminCapabilities } from '@/hooks/useAdminCapabilities';

/**
 * Admin console home.
 *
 * The console's front door: one card per domain, each linking straight to
 * its page, with live counts pulled from the portal API. The ML dashboard
 * lives at /admin/models.
 *
 * Every probe is independent (`Promise.allSettled`): one failing endpoint
 * degrades a single card instead of blanking the whole console.
 */

interface Probe {
  key: string;
  label: string;
  to: string;
  icon: typeof Users;
  load: () => Promise<ApiResponse<unknown[]>>;
  /** Scope the backend requires; the card is hidden when the role lacks it. */
  scope?: string;
}

const PROBES: Probe[] = [
  { key: 'users', label: 'Users', to: '/admin/users', icon: Users, scope: 'users.read', load: () => adminPortalApi.getUsers({ limit: 1 }) },
  { key: 'shops', label: 'Shops', to: '/admin/shops', icon: Building2, scope: 'shops.read', load: () => adminPortalApi.getShops({ limit: 1 }) },
  { key: 'products', label: 'Products', to: '/admin/shops', icon: TrendingUp, scope: 'shops.read', load: () => adminPortalApi.getProducts({ limit: 1 }) },
  { key: 'orders', label: 'Orders', to: '/admin/orders', icon: ShoppingCart, scope: 'orders.read', load: () => adminPortalApi.getOrders({ limit: 1 }) },
  { key: 'gyms', label: 'Gyms', to: '/admin/gyms', icon: Dumbbell, scope: 'gyms.read', load: () => adminPortalApi.getGyms({ limit: 1 }) },
  { key: 'communities', label: 'Communities', to: '/admin/communities', icon: UsersRound, scope: 'communities.read', load: () => adminPortalApi.getCommunities({ limit: 1 }) },
  { key: 'stations', label: 'Stations', to: '/admin/stations', icon: RadioTower, scope: 'logistics.read', load: () => adminPortalApi.getStations({ limit: 1 }) },
  { key: 'delivery', label: 'Delivery', to: '/admin/delivery', icon: Bike, scope: 'logistics.read', load: () => adminPortalApi.getDeliveryPersonnel({ limit: 1 }) },
  { key: 'wallet', label: 'Transactions', to: '/admin/wallet', icon: CreditCard, scope: 'wallet.read', load: () => adminPortalApi.getTransactions({ limit: 1 }) },
  { key: 'staff', label: 'Staff roles', to: '/admin/staff', icon: KeyRound, scope: 'users', load: () => adminPortalApi.getStaffRoles({ limit: 1 }) },
];

const QUEUES = [
  { key: 'certifications', to: '/admin/shops', label: 'Shop certifications', icon: ShieldCheck, scope: 'shops.certifications.read', load: () => adminPortalApi.getShopCertifications({ status: 'pending', limit: 1 }) },
  { key: 'stations', to: '/admin/stations', label: 'Station applications', icon: RadioTower, scope: 'logistics.applications.read', load: () => adminPortalApi.getStationApplications({ status: 'pending', limit: 1 }) },
  { key: 'delivery-applications', to: '/admin/delivery', label: 'Delivery applications', icon: Bike, scope: 'logistics.applications.read', load: () => adminPortalApi.getDeliveryApplications({ status: 'pending', limit: 1 }) },
  { key: 'organiser-applications', to: '/admin/event-organisers', label: 'Organiser applications', icon: CalendarDays, scope: 'events.applications.read', load: () => adminPortalApi.getEventOrganiserApplications({ status: 'pending', limit: 1 }) },
  { key: 'guardian-verifications', to: '/admin/guardians', label: 'Guardian verifications', icon: ShieldCheck, scope: 'guardians.verifications.read', load: () => adminPortalApi.getGuardianVerifications({ status: 'pending', limit: 1 }) },
  { key: 'moderation', to: '/admin/moderation', label: 'Content moderation', icon: ShieldCheck, load: () => adminPortalApi.getModerationReports({ status: 'pending', limit: 1 }) },
  {
    key: 'verification',
    to: '/admin/verification',
    label: 'Verification reviews',
    icon: ShieldCheck,
    // The list endpoint returns every status; a queue card must count only
    // the ones still waiting on staff.
    load: () => verificationApi.listSubmissions().then((res) => ({
      ...res,
      data: (res.data ?? []).filter((row) => row.status === 'pending'),
      pagination: { ...res.pagination, count: (res.data ?? []).filter((row) => row.status === 'pending').length },
    })),
  },
];

type ProbeState = { count: number | null; error: string };

export default function AdminHome() {
  const [states, setStates] = useState<Record<string, ProbeState>>({});
  const [queueStates, setQueueStates] = useState<Record<string, ProbeState>>({});
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [nonce, setNonce] = useState(0);
  const { capabilities } = useAdminCapabilities();
  const scopes = capabilities?.scopes ?? null;
  const visibleProbes = useMemo(
    () => PROBES.filter((probe) => !probe.scope || scopes === null || scopes.includes(probe.scope)),
    [scopes],
  );
  const visibleQueues = useMemo(
    () => QUEUES.filter((queue) => !queue.scope || scopes === null || scopes.includes(queue.scope)),
    [scopes],
  );

  const reload = useCallback(() => {
    setLoading(true);
    setError('');
    setNonce((n) => n + 1);
  }, []);

  useEffect(() => {
    let cancelled = false;
    const run = async () => {
      const results = await Promise.allSettled(visibleProbes.map((p) => p.load()));
      if (cancelled) return;
      const next: Record<string, ProbeState> = {};
      let anySuccess = false;
      results.forEach((result, i) => {
        const probe = visibleProbes[i];
        if (result.status === 'fulfilled') {
          anySuccess = true;
          const items = portalListItems(result.value?.data);
          const paginationCount = result.value?.pagination?.count;
          next[probe.key] = {
            count: typeof paginationCount === 'number' ? paginationCount : items.length,
            error: '',
          };
        } else {
          next[probe.key] = { count: null, error: adminPortalErrorMessage(result.reason, 'Unavailable.') };
        }
      });
      setStates(next);
      setError(anySuccess ? '' : 'The admin portal API is not reachable from this session.');
      setLoading(false);
    };
    void run();
    return () => { cancelled = true; };
  }, [nonce, visibleProbes]);

  useEffect(() => {
    let cancelled = false;
    const probes = visibleQueues.filter((queue) => queue.load);
    Promise.allSettled(probes.map((queue) => queue.load!())).then((results) => {
      if (cancelled) return;
      const next: Record<string, ProbeState> = {};
      results.forEach((result, index) => {
        const queue = probes[index];
        if (result.status === 'fulfilled') {
          const items = portalListItems(result.value?.data);
          const count = result.value?.pagination?.count;
          next[queue.key] = {
            count: typeof count === 'number' ? count : items.length,
            error: '',
          };
        } else {
          next[queue.key] = { count: null, error: adminPortalErrorMessage(result.reason, 'Unavailable.') };
        }
      });
      setQueueStates(next);
    });
    return () => { cancelled = true; };
  }, [nonce, visibleQueues]);

  return (
    <div className="space-y-6 pb-8">
      <div className="flex items-start justify-between gap-3">
        <div className="min-w-0">
          <h2 className="font-display text-xl sm:text-2xl font-extrabold flex items-center gap-2">
            <LayoutDashboard size={20} className="text-buddy-green" /> Admin overview
          </h2>
          <p className="text-xs text-buddy-text-secondary mt-0.5">
            Every surface on one page. You are signed in as yourself — nothing here impersonates another user.
          </p>
        </div>
        <Button variant="outline" size="sm" onClick={reload} isLoading={loading}>Refresh</Button>
      </div>

      {error && <AdminErrorBanner message={error} onRetry={reload} />}

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3">
        {visibleProbes.map(({ key, label, to, icon: Icon }) => {
          const state = states[key];
          return (
            <Link
              key={key}
              to={to}
              className="group"
              aria-label={`Open ${label}`}
            >
              <Card className="p-4 h-full transition-colors group-hover:bg-buddy-surface-raised">
                <div className="flex items-center justify-between gap-2">
                  <span className="flex items-center gap-2 text-xs text-buddy-text-secondary min-w-0">
                    <Icon size={15} className="shrink-0" />
                    <span className="truncate">{label}</span>
                  </span>
                  <ChevronRight size={14} className="text-buddy-text-secondary shrink-0" />
                </div>
                {state?.error ? (
                  <p className="text-[11px] text-buddy-red mt-2">Unavailable</p>
                ) : (
                  <p className="font-display font-extrabold text-2xl leading-tight mt-1">
                    {state?.count === null || state?.count === undefined
                      ? <span className="text-buddy-text-secondary/40 text-lg">—</span>
                      : state.count.toLocaleString()}
                  </p>
                )}
                <p className="text-[11px] text-buddy-text-secondary">total</p>
              </Card>
            </Link>
          );
        })}
      </div>

      <div>
        <p className="text-xs font-semibold uppercase tracking-wide text-buddy-text-secondary mb-2">Review queues</p>
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3">
          {visibleQueues.map(({ key, to, label, icon: Icon }) => (
            <Link key={to + label} to={to} className="group" aria-label={`Open ${label}`}>
              <Card className="p-3 flex items-center gap-2 transition-colors group-hover:bg-buddy-surface-raised">
                <Icon size={15} className="text-buddy-green shrink-0" />
                <span className="text-xs truncate flex-1">{label}</span>
                {key && queueStates[key]?.error ? (
                  <span className="text-[10px] text-buddy-red">Unavailable</span>
                ) : key && queueStates[key]?.count !== undefined ? (
                  <span className="font-display text-sm font-extrabold text-buddy-green" aria-label={`${queueStates[key]?.count ?? 0} pending`}>
                    {queueStates[key]?.count ?? 0}
                  </span>
                ) : null}
                <ChevronRight size={13} className="text-buddy-text-secondary shrink-0" />
              </Card>
            </Link>
          ))}
        </div>
      </div>

      <p className="text-[11px] text-buddy-text-secondary text-center">
        The ML dashboard (model registry, training runs, system health) is at{' '}
        <Link to="/admin/models" className="text-buddy-green hover:underline">/admin/models</Link>.
      </p>
    </div>
  );
}
