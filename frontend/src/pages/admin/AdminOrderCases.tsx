import { useCallback, useMemo, useState } from 'react';
import { FolderOpen } from 'lucide-react';
import { Card } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import {
  adminPortalApi,
  type PortalOrderCase,
  type UpdateOrderCasePayload,
} from '@/api/adminPortal';
import {
  AdminEmptyState,
  AdminErrorBanner,
  AdminErrorState,
  AdminPageHeader,
  AdminPagination,
  AdminSkeleton,
  AdminStatCard,
  DataRow,
  FilterSelect,
  StatusBadge,
} from './shared';
import { formatDate, shortId, text } from './format';
import { usePortalAction, usePortalList } from './usePortalList';

const STATUS_OPTIONS = [
  { value: 'all', label: 'Any status' },
  { value: 'requested', label: 'Requested' },
  { value: 'under_review', label: 'Under review' },
  { value: 'approved', label: 'Approved' },
  { value: 'rejected', label: 'Rejected' },
  { value: 'resolved', label: 'Resolved' },
];

const TYPE_OPTIONS = [
  { value: 'all', label: 'Any case type' },
  { value: 'refund', label: 'Refund' },
  { value: 'return', label: 'Return' },
  { value: 'dispute', label: 'Dispute' },
];

const CASE_STATUSES = ['under_review', 'approved', 'rejected', 'resolved'] as const;

export default function AdminOrderCases() {
  const [status, setStatus] = useState('all');
  const [caseType, setCaseType] = useState('all');
  const [orderId, setOrderId] = useState('');
  const [expanded, setExpanded] = useState<string | null>(null);
  const [resolution, setResolution] = useState<Record<string, string>>({});
  const action = usePortalAction();

  const filters = useMemo(
    () => ({
      status,
      case_type: caseType,
      order: orderId.trim() || undefined,
    }),
    [status, caseType, orderId],
  );

  const fetcher = useCallback(
    (params: Record<string, unknown>) => adminPortalApi.getOrderCasesList(params as never),
    [],
  );
  const list = usePortalList<PortalOrderCase>(fetcher, filters);

  const setCaseStatus = useCallback(
    async (row: PortalOrderCase, next: UpdateOrderCasePayload['status']) => {
      const id = row.id;
      if (!id) return;
      const note = (resolution[id] ?? '').trim();
      const ok = await action.run(
        id,
        () => adminPortalApi.updateOrderCase(id, { status: next, resolution: note || undefined }),
        {
          success: `Case set to ${next.replace(/_/g, ' ')}.`,
          failure: 'Failed to update the case.',
        },
      );
      if (ok) list.reload(true);
    },
    [action, list, resolution],
  );

  if (list.error && !list.items.length) return <AdminErrorState message={list.error} onRetry={() => list.reload()} />;
  if (list.loading && !list.items.length) return <AdminSkeleton />;

  return (
    <div className="space-y-6 pb-8">
      <AdminPageHeader
        title="Order cases"
        description="Refund, return and dispute cases across every order. Updating a case is a decision record — it never moves money."
        onRefresh={() => list.reload()}
        refreshing={list.loading}
      />

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
        <AdminStatCard label="Cases" value={list.count.toLocaleString()} />
        <AdminStatCard label="Awaiting a decision" value={list.items.filter((c) => ['requested', 'under_review'].includes(String(c.status))).length} />
        <AdminStatCard label="Approved on this page" value={list.items.filter((c) => c.status === 'approved').length} />
        <AdminStatCard label="Resolved on this page" value={list.items.filter((c) => c.status === 'resolved').length} />
      </div>

      <Card className="p-4 space-y-3">
        <div className="flex flex-wrap items-center gap-2">
          <FilterSelect label="Status" value={status} options={STATUS_OPTIONS} onChange={setStatus} />
          <FilterSelect label="Case type" value={caseType} options={TYPE_OPTIONS} onChange={setCaseType} />
          <label className="text-[11px] text-buddy-text-secondary flex items-center gap-1.5 ml-auto">
            Order id
            <input
              value={orderId}
              onChange={(e) => setOrderId(e.target.value)}
              placeholder="UUID"
              aria-label="Filter by order id"
              className="bg-buddy-surface-raised border border-buddy-surface rounded-lg px-2 py-1.5 text-xs font-mono w-48 focus:outline-none focus:border-buddy-green"
            />
          </label>
          {(status !== 'all' || caseType !== 'all' || orderId) && (
            <Button variant="ghost" size="sm" onClick={() => { setStatus('all'); setCaseType('all'); setOrderId(''); }}>
              Clear filters
            </Button>
          )}
        </div>
      </Card>

      {list.error && <AdminErrorBanner message={list.error} onRetry={() => list.reload()} />}
      {action.error && <AdminErrorBanner message={action.error} />}
      {action.notice && (
        <div className="bg-buddy-green/10 border border-buddy-green/20 text-buddy-green text-xs rounded-xl px-3 py-2">
          {action.notice}
        </div>
      )}

      {list.items.length === 0 ? (
        <AdminEmptyState
          icon={<FolderOpen size={32} />}
          title={list.count === 0 ? 'No order cases match the current filters.' : 'No cases on this page.'}
          hint="A case is opened from an order when a buyer asks for a refund, return or dispute."
        />
      ) : (
        <div className="space-y-2">
          {list.items.map((row, index) => {
            const id = row.id || `case-${index}`;
            const isOpen = expanded === id;
            const busy = action.actingId === id;
            return (
              <Card key={id} className="p-4">
                <div className="flex flex-wrap items-start gap-3">
                  <div className="flex-1 min-w-0">
                    <div className="flex flex-wrap items-center gap-2">
                      <span className="text-sm font-semibold capitalize">{text(row.case_type, 'Case').replace(/_/g, ' ')}</span>
                      <StatusBadge status={row.status} />
                      <span className="text-[11px] text-buddy-text-secondary">
                        order {text(row.order_number, shortId(row.order))} · {shortId(row.id)}
                      </span>
                    </div>
                    <p className="text-xs text-buddy-text-secondary mt-1 break-words">{text(row.reason, 'No reason supplied.')}</p>
                    <p className="text-[11px] text-buddy-text-secondary mt-0.5">
                      requested by {text(row.requester_username)} · {formatDate(row.created_at)}
                      {row.resolved_at ? ` · resolved ${formatDate(row.resolved_at)}` : ''}
                    </p>
                  </div>
                  <div className="flex items-center gap-2 flex-shrink-0">
                    <Button variant="ghost" size="sm" onClick={() => setExpanded(isOpen ? null : id)}>
                      {isOpen ? 'Hide' : 'Details'}
                    </Button>
                  </div>
                </div>

                {isOpen && (
                  <div className="mt-3 pt-3 border-t border-buddy-surface space-y-3">
                    <div className="grid grid-cols-1 sm:grid-cols-2 gap-x-6">
                      <DataRow label="Case ID">{text(row.id)}</DataRow>
                      <DataRow label="Order">{text(row.order_number || row.order)}</DataRow>
                      <DataRow label="Requested by">{text(row.requester_username)}</DataRow>
                      <DataRow label="Moves ledger">{row.affects_ledger ? 'Yes' : 'No'}</DataRow>
                      <DataRow label="Resolution">{text(row.resolution)}</DataRow>
                      <DataRow label="Updated">{formatDate(row.updated_at)}</DataRow>
                    </div>
                    <div className="flex flex-wrap items-center gap-1.5">
                      <input
                        value={resolution[id] ?? ''}
                        onChange={(e) => setResolution((current) => ({ ...current, [id]: e.target.value }))}
                        placeholder="Resolution note (optional)"
                        aria-label="Case resolution"
                        className="flex-1 min-w-[180px] bg-buddy-surface-raised border border-buddy-surface rounded-lg px-3 py-1.5 text-xs placeholder:text-buddy-text-secondary focus:outline-none focus:border-buddy-green"
                      />
                      {CASE_STATUSES.map((next) => (
                        <Button
                          key={next}
                          size="sm"
                          variant={next === 'rejected' ? 'destructive' : 'outline'}
                          disabled={busy}
                          onClick={() => void setCaseStatus(row, next)}
                        >
                          {next.replace(/_/g, ' ')}
                        </Button>
                      ))}
                    </div>
                    <p className="text-[10px] text-buddy-text-secondary">
                      Settling a refund still goes through the wallet ledger's posting path.
                    </p>
                  </div>
                )}
              </Card>
            );
          })}
        </div>
      )}

      <AdminPagination page={list.page} pageCount={list.pageCount} count={list.count} onPage={list.goToPage} busy={list.loading} />
    </div>
  );
}
