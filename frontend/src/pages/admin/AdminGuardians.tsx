import { useCallback, useMemo, useState } from 'react';
import { CheckCircle2, ShieldCheck, XCircle } from 'lucide-react';
import { Card } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import {
  adminPortalApi,
  type PortalGuardianVerification,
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
  ReasonPrompt,
  SearchField,
  StatusBadge,
} from './shared';
import { formatDate, shortId, text } from './format';
import { useDebounced, usePortalAction, usePortalList } from './usePortalList';

const STATUS_OPTIONS = [
  { value: 'all', label: 'Any status' },
  { value: 'pending', label: 'Pending review' },
  { value: 'approved', label: 'Approved' },
  { value: 'rejected', label: 'Rejected' },
];

const RELATIONSHIP_OPTIONS = [
  { value: 'all', label: 'Any relationship' },
  { value: 'parent', label: 'Parent' },
  { value: 'legal_guardian', label: 'Legal guardian' },
  { value: 'other', label: 'Other legal caregiver' },
];

export default function AdminGuardians() {
  const [query, setQuery] = useState('');
  const [status, setStatus] = useState('all');
  const [relationship, setRelationship] = useState('all');
  const [expanded, setExpanded] = useState<string | null>(null);
  const [review, setReview] = useState<{ id: string; decision: 'approved' | 'rejected' } | null>(null);
  const debouncedQuery = useDebounced(query);
  const action = usePortalAction();

  const filters = useMemo(
    () => ({
      search: debouncedQuery.trim() || undefined,
      status,
      relationship,
    }),
    [debouncedQuery, status, relationship],
  );

  const fetcher = useCallback(
    (params: Record<string, unknown>) => adminPortalApi.getGuardianVerifications(params as never),
    [],
  );
  const list = usePortalList<PortalGuardianVerification>(fetcher, filters);

  const submitReview = useCallback(
    async (verification: PortalGuardianVerification, decision: 'approved' | 'rejected', reason: string) => {
      const id = verification.id;
      if (!id) return;
      const ok = await action.run(
        id,
        () =>
          adminPortalApi.updateGuardianVerification(id, {
            status: decision,
            reviewer_notes: reason,
            rejection_reason: decision === 'rejected' ? reason : undefined,
          }),
        {
          success: `Guardianship ${decision}.`,
          failure: 'Failed to review the guardianship verification.',
        },
      );
      setReview(null);
      if (ok) list.reload(true);
    },
    [action, list],
  );

  if (list.error && !list.items.length) return <AdminErrorState message={list.error} onRetry={() => list.reload()} />;
  if (list.loading && !list.items.length) return <AdminSkeleton />;

  return (
    <div className="space-y-6 pb-8">
      <AdminPageHeader
        title="Guardian verifications"
        description="Teen accounts whose guardian submitted identity and guardianship evidence for review."
        onRefresh={() => list.reload()}
        refreshing={list.loading}
      />

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
        <AdminStatCard label="Verifications" value={list.count.toLocaleString()} />
        <AdminStatCard label="Pending on this page" value={list.items.filter((v) => v.status === 'pending').length} />
        <AdminStatCard label="Approved on this page" value={list.items.filter((v) => v.status === 'approved').length} />
        <AdminStatCard label="Rejected on this page" value={list.items.filter((v) => v.status === 'rejected').length} />
      </div>

      <Card className="p-4 space-y-3">
        <div className="flex flex-wrap items-center gap-2">
          <FilterSelect label="Status" value={status} options={STATUS_OPTIONS} onChange={setStatus} />
          <FilterSelect label="Relationship" value={relationship} options={RELATIONSHIP_OPTIONS} onChange={setRelationship} />
          <div className="ml-auto">
            <SearchField value={query} onChange={setQuery} label="Search guardian verifications" placeholder="Teen or guardian email…" />
          </div>
          {query && <Button variant="ghost" size="sm" onClick={() => setQuery('')}>Clear search</Button>}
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
          icon={<ShieldCheck size={32} />}
          title={list.count === 0 ? 'No guardian verifications yet.' : 'No verifications match the current filters.'}
          hint="A verification appears here when a guardian submits evidence for a teen account."
        />
      ) : (
        <div className="space-y-2">
          {list.items.map((verification, index) => {
            const key = verification.id || `guardian-${index}`;
            const isOpen = expanded === key;
            const isPending = String(verification.status) === 'pending';
            const busy = action.actingId === key;
            return (
              <Card key={key} className="p-4">
                <div className="flex flex-wrap items-start gap-3">
                  <div className="flex-1 min-w-0">
                    <div className="flex flex-wrap items-center gap-2">
                      <span className="text-sm font-semibold truncate">
                        Teen {text(verification.teen_username, 'unknown')} · guardian {text(verification.guardian_username, 'unknown')}
                      </span>
                      <StatusBadge status={verification.status} />
                      {verification.relationship && (
                        <span className="text-[10px] uppercase tracking-wide text-buddy-text-secondary bg-buddy-surface px-2 py-0.5 rounded-full">
                          {verification.relationship.replace(/_/g, ' ')}
                        </span>
                      )}
                    </div>
                    <p className="text-[11px] text-buddy-text-secondary mt-1">
                      {shortId(verification.id)} · submitted {formatDate(verification.created_at)}
                      {verification.reviewed_at ? ` · reviewed ${formatDate(verification.reviewed_at)}` : ''}
                    </p>
                    {verification.rejection_reason && (
                      <p className="text-[11px] text-buddy-red mt-1 break-words">Reason: {verification.rejection_reason}</p>
                    )}
                  </div>
                  <div className="flex items-center gap-2 flex-shrink-0">
                    <Button variant="ghost" size="sm" onClick={() => setExpanded(isOpen ? null : key)}>Details</Button>
                    {isPending ? (
                      <>
                        <Button variant="outline" size="sm" disabled={busy} onClick={() => setReview({ id: key, decision: 'approved' })}>
                          <CheckCircle2 size={14} className="mr-1" /> Approve
                        </Button>
                        <Button variant="destructive" size="sm" disabled={busy} onClick={() => setReview({ id: key, decision: 'rejected' })}>
                          <XCircle size={14} className="mr-1" /> Reject
                        </Button>
                      </>
                    ) : (
                      <span className="text-xs text-buddy-text-secondary">No action</span>
                    )}
                  </div>
                </div>
                {isOpen && (
                  <div className="mt-3 pt-3 border-t border-buddy-surface grid grid-cols-1 sm:grid-cols-2 gap-x-6">
                    <DataRow label="Verification ID">{text(verification.id)}</DataRow>
                    <DataRow label="Guardian link">{text(verification.link)}</DataRow>
                    <DataRow label="Reviewed by">{text(verification.reviewed_by_username)}</DataRow>
                    <DataRow label="Reviewer notes">{text(verification.reviewer_notes)}</DataRow>
                    <div className="sm:col-span-2 flex flex-wrap gap-3 mt-1">
                      {verification.id_document_url && (
                        <a href={verification.id_document_url} target="_blank" rel="noreferrer" className="text-xs text-buddy-green hover:underline">
                          Open guardian ID document
                        </a>
                      )}
                      {verification.guardianship_document_url && (
                        <a href={verification.guardianship_document_url} target="_blank" rel="noreferrer" className="text-xs text-buddy-green hover:underline">
                          Open guardianship document
                        </a>
                      )}
                    </div>
                  </div>
                )}
                <ReasonPrompt
                  open={review?.id === key}
                  action={review?.id === key ? review.decision : 'approved'}
                  submitLabel={review?.decision === 'rejected' ? 'Reject verification' : 'Approve verification'}
                  placeholder={review?.decision === 'rejected' ? 'Explain what is missing — the guardian sees this.' : 'Optional internal note.'}
                  busy={busy}
                  onSubmit={(reason) => submitReview(verification, review?.decision || 'approved', reason)}
                  onCancel={() => setReview(null)}
                />
              </Card>
            );
          })}
        </div>
      )}

      <AdminPagination page={list.page} pageCount={list.pageCount} count={list.count} onPage={list.goToPage} busy={list.loading} />
    </div>
  );
}
