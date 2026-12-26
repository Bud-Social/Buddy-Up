import { useCallback, useMemo, useState } from 'react';
import { ArrowRight, PackageSearch, ShoppingCart, TriangleAlert } from 'lucide-react';
import { Card } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { adminPortalApi, type PortalOrder, type PortalOrderCase, type UpdateOrderCasePayload, type UpdateOrderStatusPayload } from '@/api/adminPortal';
import {
  AdminEmptyState,
  AdminErrorBanner,
  AdminErrorState,
  AdminPageHeader,
  AdminPagination,
  AdminSkeleton,
  AdminStatCard,
  DataRow,
  FilterChips,
  FilterSelect,
  SearchField,
  StatusBadge,
} from './shared';
import { formatDate, formatMoney, shortId, text } from './format';
import { useDebounced, usePortalAction, usePortalList } from './usePortalList';

/** Order lifecycle as `Order.STATUS_CHOICES` defines it (marketplace/models.py).
 *  Payment-only values such as `refunded` belong to `payment_status` and are
 *  rejected by the server's status filter — never list them here. */
const ORDER_STATUSES = [
  'pending',
  'paid',
  'processing',
  'shipped',
  'out_for_delivery',
  'ready_for_pickup',
  'delivered',
  'completed',
  'cancelled',
];

/** States that close an order for good, so they drop out of "open". */
const CLOSED_STATUSES = ['delivered', 'completed', 'cancelled'];

const FULFILMENT_OPTIONS = [
  { value: 'all', label: 'Any fulfilment' },
  { value: 'digital', label: 'Digital' },
  { value: 'physical', label: 'Physical' },
  { value: 'pickup', label: 'Pickup' },
  { value: 'service', label: 'Service' },
];

const PAYMENT_STATUS_OPTIONS = [
  { value: 'all', label: 'Any payment' },
  { value: 'unpaid', label: 'Unpaid' },
  { value: 'pending', label: 'Pending' },
  { value: 'paid', label: 'Paid' },
  { value: 'failed', label: 'Failed' },
  { value: 'refunded', label: 'Refunded' },
];

const PAYMENT_METHOD_OPTIONS = [
  { value: 'all', label: 'Any method' },
  { value: 'card', label: 'Card' },
  { value: 'mpesa', label: 'M-Pesa' },
  { value: 'flutterwave', label: 'Flutterwave' },
  { value: 'wallet', label: 'Wallet' },
  { value: 'promo', label: 'Promo code' },
];

const statusOptions = () => [
  { value: 'all', label: 'Any status' },
  ...ORDER_STATUSES.map((s) => ({ value: s, label: s.replace(/_/g, ' ') })),
];

export default function AdminOrders() {
  const [query, setQuery] = useState('');
  const [status, setStatus] = useState('all');
  const [fulfilment, setFulfilment] = useState('all');
  const [paymentStatus, setPaymentStatus] = useState('all');
  const [paymentMethod, setPaymentMethod] = useState('all');
  const [expanded, setExpanded] = useState<string | null>(null);
  const [pending, setPending] = useState<{ id: string; status: string } | null>(null);
  const [details, setDetails] = useState<Record<string, PortalOrder>>({});
  const debouncedQuery = useDebounced(query);
  const action = usePortalAction();

  /** Open a row and refresh it from the single-order endpoint. */
  const toggleDetails = useCallback(
    async (order: PortalOrder, key: string) => {
      if (expanded === key) {
        setExpanded(null);
        return;
      }
      setExpanded(key);
      if (!order.id) return;
      try {
        const res = await adminPortalApi.getOrder(order.id);
        if (res?.data) setDetails((current) => ({ ...current, [key]: res.data }));
      } catch {
        // The list row already carries everything needed to act; a failed
        // detail refresh must not close the panel.
      }
    },
    [expanded],
  );

  const filters = useMemo(
    () => ({
       search: debouncedQuery.trim() || undefined,
      status,
      fulfillment_type: fulfilment,
      payment_status: paymentStatus,
      payment_method: paymentMethod,
    }),
    [debouncedQuery, status, fulfilment, paymentStatus, paymentMethod],
  );

  const fetcher = useCallback((params: Record<string, unknown>) => adminPortalApi.getOrders(params as never), []);
  const { items, count, page, pageCount, loading, error, reload, goToPage } = usePortalList<PortalOrder>(fetcher, filters);

  const transition = useCallback(
    async (order: PortalOrder, next: string, note: string) => {
      const id = order.id;
      if (!id) return;
      const payload: UpdateOrderStatusPayload = { status: next, note: note || undefined };
      const ok = await action.run(
        id,
        () => adminPortalApi.updateOrderStatus(id, payload),
        {
          success: `Order ${text(order.order_number, id.slice(0, 8))} moved to ${next.replace(/_/g, ' ')}.`,
          failure: 'Failed to update order status.',
        },
      );
      setPending(null);
      if (ok) reload(true);
    },
    [action, reload],
  );

  if (loading && !items.length) return <AdminSkeleton />;
  if (error && !items.length) return <AdminErrorState message={error} onRetry={() => reload()} />;

  const unpaid = items.filter((o) => o.payment_status === 'unpaid' || o.payment_status === 'failed').length;
  const open = items.filter((o) => !CLOSED_STATUSES.includes(String(o.status))).length;

  return (
    <div className="space-y-6 pb-8">
      <AdminPageHeader
        title="Orders"
        description="Order lifecycle across the marketplace. Illegal transitions are rejected by the server and surfaced here."
        onRefresh={() => reload()}
        refreshing={loading}
      />

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
        <AdminStatCard label="Matching orders" value={count.toLocaleString()} />
        <AdminStatCard label="Open on this page" value={open} />
        <AdminStatCard label="Payment issues" value={unpaid} sub="unpaid or failed" />
        <AdminStatCard label="On this page" value={items.length} />
      </div>

      <Card className="p-4 space-y-3">
        <div className="flex flex-wrap items-center gap-2">
          <SearchField value={query} onChange={setQuery} label="Search orders" placeholder="Order number, buyer, shop…" />
          <div className="ml-auto">
            <FilterChips options={statusOptions()} value={status} onChange={setStatus} />
          </div>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          <FilterChips
            options={FULFILMENT_OPTIONS.map((o) => ({ value: o.value, label: o.label }))}
            value={fulfilment}
            onChange={setFulfilment}
          />
          <div className="flex flex-wrap items-center gap-2 ml-auto">
            <FilterSelect label="Payment" value={paymentStatus} options={PAYMENT_STATUS_OPTIONS} onChange={setPaymentStatus} />
            <FilterSelect label="Method" value={paymentMethod} options={PAYMENT_METHOD_OPTIONS} onChange={setPaymentMethod} />
          </div>
        </div>
      </Card>

      {error && <AdminErrorBanner message={error} onRetry={() => reload()} />}
      {action.error && <AdminErrorBanner message={action.error} />}
      {action.notice && (
        <div className="bg-buddy-green/10 border border-buddy-green/20 text-buddy-green text-xs rounded-xl px-3 py-2">
          {action.notice}
        </div>
      )}

      {items.length === 0 ? (
        <AdminEmptyState icon={<PackageSearch size={32} />} title={count === 0 ? 'No orders match the current filters.' : 'No orders on this page.'} />
      ) : (
        <div className="space-y-2">
          {items.map((order, index) => {
            const key = order.id || `order-${index}`;
            const isOpen = expanded === key;
            const busy = action.actingId === key;
            const row = details[key] ?? order;
            // The server decides which transitions are legal — it knows the
            // order's fulfilment type, which a client-side map cannot know.
            const options = order.allowed_next_statuses ?? [];
            const total = text(order.total_usd === null || order.total_usd === undefined ? undefined : formatMoney(order.total_usd));
            return (
              <Card key={key} className="p-4">
                <div className="flex flex-wrap items-start gap-3">
                  <div className="flex-1 min-w-0">
                    <div className="flex flex-wrap items-center gap-2">
                      <span className="text-sm font-semibold">{text(order.order_number, shortId(order.id))}</span>
                      <StatusBadge status={order.status} />
                      <StatusBadge status={order.payment_status} />
                      {order.fulfillment_type && <StatusBadge status={order.fulfillment_type} />}
                    </div>
                    <p className="text-xs text-buddy-text-secondary mt-1">
                      {text(order.shop_name || order.shop)} · buyer {text(order.buyer_display_name || order.buyer)} · {text(order.payment_method)}
                    </p>
                    <p className="text-[11px] text-buddy-text-secondary mt-0.5">
                      {total} · {shortId(order.id)} · placed {formatDate(order.created_at)}
                    </p>
                  </div>
                  <div className="flex items-center gap-2 flex-shrink-0">
                    <Button variant="ghost" size="sm" onClick={() => void toggleDetails(order, key)}>Details</Button>
                  </div>
                </div>

                {isOpen && (
                  <div className="mt-3 pt-3 border-t border-buddy-surface space-y-3">
                    <div className="grid grid-cols-1 sm:grid-cols-2 gap-x-6">
                      <DataRow label="Fulfilment">{text(order.fulfillment_type)}</DataRow>
                      <DataRow label="Payment status">{text(order.payment_status)}</DataRow>
                      <DataRow label="Payment method">{text(order.payment_method)}</DataRow>
                      <DataRow label="Paid at">{formatDate(order.paid_at)}</DataRow>
                      <DataRow label="Items">{order.items?.length ?? '—'}</DataRow>
                      <DataRow label="Last updated">{formatDate(order.updated_at)}</DataRow>
                    </div>

                    {Array.isArray(row.items) && row.items.length > 0 && (
                      <div className="rounded-xl border border-buddy-surface p-3 space-y-1">
                        {row.items.map((item, i) => (
                          <div key={item.item_type || i} className="flex items-center justify-between gap-3 text-xs">
                            <span className="min-w-0 truncate">{text(item.title, 'Item')} × {item.quantity ?? 1}</span>
                            <span className="text-buddy-text-secondary flex-shrink-0">{text(item.creator_name, '—')}</span>
                          </div>
                        ))}
                      </div>
                    )}

                    {Array.isArray(row.status_history) && row.status_history.length > 0 && (
                      <div>
                        <p className="text-[11px] font-semibold uppercase tracking-wide text-buddy-text-secondary mb-1">History</p>
                        <div className="space-y-1">
                          {row.status_history.map((h, i) => (
                            <div key={`${h.status}-${i}`} className="flex items-center justify-between gap-3 text-[11px]">
                              <span className="capitalize">{text(h.status).replace(/_/g, ' ')}</span>
                              <span className="text-buddy-text-secondary">{formatDate(h.at)}</span>
                            </div>
                          ))}
                        </div>
                      </div>
                    )}

                    <div>
                      <p className="text-[11px] font-semibold uppercase tracking-wide text-buddy-text-secondary mb-1.5">Move to</p>
                      {options.length === 0 ? (
                        <p className="text-xs text-buddy-text-secondary">This order is in a final state — no further transitions are available.</p>
                      ) : (
                        <div className="flex flex-wrap items-center gap-2">
                          {options.map((next) => (
                            <Button
                              key={next}
                              variant={next === 'cancelled' ? 'destructive' : 'outline'}
                              size="sm"
                              disabled={busy}
                              onClick={() => setPending({ id: key, status: next })}
                            >
                              <ArrowRight size={12} className="mr-1" /> {next.replace(/_/g, ' ')}
                            </Button>
                          ))}
                        </div>
                      )}
                    </div>
                    <OrderExtras
                      order={row}
                      onChanged={() => {
                        setDetails((current) => {
                          const next = { ...current };
                          delete next[key];
                          return next;
                        });
                        reload(true);
                      }}
                    />
                  </div>
                )}

                {pending?.id === key && (
                  <div className="mt-3 pt-3 border-t border-buddy-surface">
                    <p className="text-xs text-buddy-text-secondary mb-2 flex items-center gap-1.5">
                      <TriangleAlert size={13} className="text-buddy-orange" />
                      Set order {text(order.order_number, key)} to <span className="font-semibold capitalize">{pending.status.replace(/_/g, ' ')}</span>
                    </p>
                    <OrderNoteForm
                      busy={busy}
                      onSubmit={(note) => transition(order, pending.status, note)}
                      onCancel={() => setPending(null)}
                    />
                  </div>
                )}
              </Card>
            );
          })}
        </div>
      )}

      <AdminPagination page={page} pageCount={pageCount} count={count} onPage={goToPage} busy={loading} />

      <p className="text-[11px] text-buddy-text-secondary text-center flex items-center justify-center gap-1.5">
        <ShoppingCart size={12} /> The server owns the state machine — an invalid transition returns 400 and its message is shown above.
      </p>
    </div>
  );
}

/** Local note composer for a status transition. */
function OrderNoteForm({
  busy,
  onSubmit,
  onCancel,
}: {
  busy: boolean;
  onSubmit: (note: string) => void;
  onCancel: () => void;
}) {
  const [note, setNote] = useState('');
  return (
    <div>
      <label className="block text-xs text-buddy-text-secondary mb-1.5">Note (optional, kept in the status history)</label>
      <input
        value={note}
        onChange={(e) => setNote(e.target.value)}
        placeholder="e.g. handed to courier at 14:20"
        aria-label="Status change note"
        className="w-full bg-buddy-surface-raised border border-buddy-surface rounded-xl px-3 py-2 text-sm placeholder:text-buddy-text-secondary focus:outline-none focus:border-buddy-green"
      />
      <div className="flex items-center gap-2 mt-2">
        <Button size="sm" isLoading={busy} onClick={() => onSubmit(note.trim())}>Confirm</Button>
        <Button variant="ghost" size="sm" onClick={onCancel}>Cancel</Button>
      </div>
    </div>
  );
}
const CASE_TYPES = [
  { value: 'refund', label: 'Refund' },
  { value: 'return', label: 'Return' },
  { value: 'dispute', label: 'Dispute' },
] as const;

const CASE_STATUSES = ['under_review', 'approved', 'rejected', 'resolved'] as const;

/**
 * Notes and marketplace cases for one order: everything an operator can do to
 * the record without moving the order's own status. Cases are decision
 * records only — this form never moves money.
 */
function OrderExtras({ order, onChanged }: { order: PortalOrder; onChanged: () => void }) {
  const action = usePortalAction();
  const [note, setNote] = useState('');
  const [caseType, setCaseType] = useState<'refund' | 'return' | 'dispute'>('refund');
  const [caseReason, setCaseReason] = useState('');
  const [resolution, setResolution] = useState<Record<string, string>>({});
  const orderId = order.id;
  if (!orderId) return null;
  const cases = order.cases ?? [];

  const addNote = async () => {
    const trimmed = note.trim();
    if (!trimmed) return;
    const ok = await action.run(orderId, () => adminPortalApi.addOrderNote(orderId, trimmed), {
      success: 'Note added to the order history.',
      failure: 'Failed to add the note.',
    });
    if (ok) {
      setNote('');
      onChanged();
    }
  };

  const createCase = async () => {
    const reason = caseReason.trim();
    if (!reason) return;
    const ok = await action.run(
      `${orderId}-new-case`,
      () => adminPortalApi.createOrderCase(orderId, { case_type: caseType, reason }),
      { success: 'Case recorded. No money has moved.', failure: 'Failed to open the case.' },
    );
    if (ok) {
      setCaseReason('');
      onChanged();
    }
  };

  const setCaseStatus = async (row: PortalOrderCase, status: UpdateOrderCasePayload['status']) => {
    const id = row.id;
    if (!id) return;
    const note = (resolution[id] ?? '').trim();
    const ok = await action.run(
      id,
      () => adminPortalApi.updateOrderCase(id, { status, resolution: note || undefined }),
      {
        success: `Case set to ${status.replace(/_/g, ' ')}.`,
        failure: 'Failed to update the case.',
      },
    );
    if (ok) onChanged();
  };

  const inputClass =
    'bg-buddy-surface-raised border border-buddy-surface rounded-lg px-3 py-1.5 text-xs placeholder:text-buddy-text-secondary focus:outline-none focus:border-buddy-green';

  return (
    <div className="rounded-xl border border-buddy-surface p-3 space-y-3">
      <div>
        <p className="text-[11px] font-semibold uppercase tracking-wide text-buddy-text-secondary">
          Add a note (no status change)
        </p>
        <div className="flex flex-wrap gap-2 mt-1.5">
          <input
            value={note}
            onChange={(e) => setNote(e.target.value)}
            placeholder="e.g. called the buyer, awaiting photos"
            aria-label="Order note"
            className={`flex-1 min-w-[200px] ${inputClass}`}
          />
          <Button size="sm" variant="outline" disabled={!note.trim()} isLoading={action.actingId === orderId} onClick={() => void addNote()}>
            Add note
          </Button>
        </div>
      </div>

      <div>
        <p className="text-[11px] font-semibold uppercase tracking-wide text-buddy-text-secondary">
          Cases ({cases.length})
        </p>
        {cases.length === 0 ? (
          <p className="text-xs text-buddy-text-secondary mt-1">No refund, return or dispute cases on this order.</p>
        ) : (
          <div className="space-y-2 mt-1.5">
            {cases.map((row, index) => {
              const id = row.id || `case-${index}`;
              return (
                <div key={id} className="rounded-lg bg-buddy-surface-raised/40 p-2 space-y-1.5">
                  <div className="flex flex-wrap items-center gap-2 text-xs">
                    <span className="font-semibold capitalize">{text(row.case_type, 'case').replace(/_/g, ' ')}</span>
                    <StatusBadge status={row.status} />
                    <span className="text-buddy-text-secondary">
                      {shortId(row.id)} · {formatDate(row.created_at)}
                    </span>
                  </div>
                  <p className="text-xs break-words">{text(row.reason)}</p>
                  {row.resolution && (
                    <p className="text-[11px] text-buddy-text-secondary break-words">Resolution: {row.resolution}</p>
                  )}
                  <div className="flex flex-wrap items-center gap-1.5">
                    <input
                      value={resolution[id] ?? ''}
                      onChange={(e) => setResolution((current) => ({ ...current, [id]: e.target.value }))}
                      placeholder="Resolution note (optional)"
                      aria-label="Case resolution"
                      className={`flex-1 min-w-[160px] ${inputClass}`}
                    />
                    {CASE_STATUSES.map((status) => (
                      <Button
                        key={status}
                        size="sm"
                        variant={status === 'rejected' ? 'destructive' : 'outline'}
                        disabled={action.actingId === id}
                        onClick={() => void setCaseStatus(row, status)}
                      >
                        {status.replace(/_/g, ' ')}
                      </Button>
                    ))}
                  </div>
                </div>
              );
            })}
          </div>
        )}
        <div className="flex flex-wrap gap-2 mt-2">
          <select
            value={caseType}
            onChange={(e) => setCaseType(e.target.value as typeof caseType)}
            aria-label="Case type"
            className={inputClass}
          >
            {CASE_TYPES.map((option) => (
              <option key={option.value} value={option.value}>{option.label}</option>
            ))}
          </select>
          <input
            value={caseReason}
            onChange={(e) => setCaseReason(e.target.value)}
            placeholder="Why is this case being opened?"
            aria-label="Case reason"
            className={`flex-1 min-w-[200px] ${inputClass}`}
          />
          <Button size="sm" variant="outline" disabled={!caseReason.trim()} onClick={() => void createCase()}>
            Open case
          </Button>
        </div>
        <p className="text-[10px] text-buddy-text-secondary mt-1.5">
          Cases are decision records. Settling a refund still goes through the wallet ledger.
        </p>
      </div>

      {action.error && <AdminErrorBanner message={action.error} />}
      {action.notice && <p className="text-xs text-buddy-green">{action.notice}</p>}
    </div>
  );
}
