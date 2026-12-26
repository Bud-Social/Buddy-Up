import { useCallback, useMemo, useState } from 'react';
import { CalendarDays, CheckCircle2, XCircle } from 'lucide-react';
import { Card } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import {
  adminPortalApi,
  type PortalEventOrganiserApplication,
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
  { value: 'pending', label: 'Pending' },
  { value: 'submitted', label: 'Submitted' },
  { value: 'under_review', label: 'Under review' },
  { value: 'approved', label: 'Approved' },
  { value: 'rejected', label: 'Rejected' },
];

const ORG_TYPE_OPTIONS = [
  { value: 'all', label: 'Any organiser type' },
  { value: 'individual', label: 'Individual' },
  { value: 'business', label: 'Business' },
  { value: 'shop', label: 'Shop' },
  { value: 'gym', label: 'Gym' },
];

const PENDING = ['pending', 'submitted', 'under_review'];

export default function AdminEventOrganisers() {
  const [query, setQuery] = useState('');
  const [status, setStatus] = useState('all');
  const [orgType, setOrgType] = useState('all');
  const [expanded, setExpanded] = useState<string | null>(null);
  const [review, setReview] = useState<{ id: string; decision: 'approved' | 'rejected' } | null>(null);
  const debouncedQuery = useDebounced(query);
  const action = usePortalAction();

  const filters = useMemo(
    () => ({
      search: debouncedQuery.trim() || undefined,
      status,
      org_type: orgType,
    }),
    [debouncedQuery, status, orgType],
  );

  const fetcher = useCallback(
    (params: Record<string, unknown>) => adminPortalApi.getEventOrganiserApplications(params as never),
    [],
  );
  const list = usePortalList<PortalEventOrganiserApplication>(fetcher, filters);

  const submitReview = useCallback(
    async (application: PortalEventOrganiserApplication, decision: 'approved' | 'rejected', reason: string) => {
      const id = application.id;
      if (!id) return;
      const ok = await action.run(
        id,
        () =>
          adminPortalApi.updateEventOrganiserApplication(id, {
            status: decision,
            reviewer_notes: reason,
            rejection_reason: decision === 'rejected' ? reason : undefined,
          }),
        { success: `Organiser application ${decision}.`, failure: 'Failed to review the organiser application.' },
      );
      setReview(null);
      if (ok) list.reload(true);
    },
    [action, list],
  );

  if (list.error && !list.items.length) return <AdminErrorState message={list.error} onRetry={() => list.reload()} />;
  if (list.loading && !list.items.length) return <AdminSkeleton />;

  const pendingOnPage = list.items.filter((a) => PENDING.includes(String(a.status))).length;

  return (
    <div className="space-y-6 pb-8">
      <AdminPageHeader
        title="Event organisers"
        description="Applications to create and host events. Approving one grants the organiser role."
        onRefresh={() => list.reload()}
        refreshing={list.loading}
      />

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
        <AdminStatCard label="Applications" value={list.count.toLocaleString()} />
        <AdminStatCard label="Pending on this page" value={pendingOnPage} />
        <AdminStatCard label="Approved on this page" value={list.items.filter((a) => a.status === 'approved').length} />
        <AdminStatCard label="Rejected on this page" value={list.items.filter((a) => a.status === 'rejected').length} />
      </div>

      <Card className="p-4 space-y-3">
        <div className="flex flex-wrap items-center gap-2">
          <FilterSelect label="Status" value={status} options={STATUS_OPTIONS} onChange={setStatus} />
          <FilterSelect label="Organiser type" value={orgType} options={ORG_TYPE_OPTIONS} onChange={setOrgType} />
          <div className="ml-auto">
            <SearchField value={query} onChange={setQuery} label="Search organiser applications" placeholder="Name, business, username…" />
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
          icon={<CalendarDays size={32} />}
          title={list.count === 0 ? 'No organiser applications yet.' : 'No applications match the current filters.'}
          hint="Applications appear here when a user asks to create and host events."
        />
      ) : (
        <div className="space-y-2">
          {list.items.map((application, index) => {
            const key = application.id || `organiser-${index}`;
            const isOpen = expanded === key;
            const isPending = PENDING.includes(String(application.status));
            const busy = action.actingId === key;
            return (
              <Card key={key} className="p-4">
                <div className="flex flex-wrap items-start gap-3">
                  <div className="flex-1 min-w-0">
                    <div className="flex flex-wrap items-center gap-2">
                      <span className="text-sm font-semibold truncate">
                        {text(application.business_name || application.display_name || application.username, 'Organiser application')}
                      </span>
                      <StatusBadge status={application.status} />
                      {application.org_type && (
                        <span className="text-[10px] uppercase tracking-wide text-buddy-text-secondary bg-buddy-surface px-2 py-0.5 rounded-full">
                          {application.org_type}
                        </span>
                      )}
                    </div>
                    <p className="text-xs text-buddy-text-secondary mt-1">
                      {text(application.display_name || application.username, 'Unknown applicant')}
                      {application.username ? ` @${application.username}` : ''} · {shortId(application.id)}
                    </p>
                    <p className="text-[11px] text-buddy-text-secondary mt-0.5">
                      {text(application.city)}
                      {application.country ? `, ${application.country}` : ''} · submitted {formatDate(application.created_at)}
                      {application.reviewed_at ? ` · reviewed ${formatDate(application.reviewed_at)}` : ''}
                    </p>
                    {application.rejection_reason && (
                      <p className="text-[11px] text-buddy-red mt-1 break-words">Reason: {application.rejection_reason}</p>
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
                    <DataRow label="Application ID">{text(application.id)}</DataRow>
                    <DataRow label="Contact phone">{text(application.contact_phone)}</DataRow>
                    <DataRow label="Registration number">{text(application.business_registration_number)}</DataRow>
                    <DataRow label="Website">{text(application.website_url)}</DataRow>
                    <DataRow label="Reviewed by">{text(application.reviewed_by_username)}</DataRow>
                    <DataRow label="Reviewer notes">{text(application.reviewer_notes)}</DataRow>
                    <DataRow label="Agreed to policy">{application.agreed_to_policy ? 'Yes' : 'No'}</DataRow>
                    <DataRow label="Agreed at">{formatDate(application.agreed_at)}</DataRow>
                    {application.bio && (
                      <div className="sm:col-span-2">
                        <DataRow label="Bio">{application.bio}</DataRow>
                      </div>
                    )}
                    {!!application.documents?.length && (
                      <div className="sm:col-span-2 mt-1 space-y-1">
                        {application.documents.map((doc, i) => (
                          <a
                            key={doc.id || i}
                            href={doc.file_url}
                            target="_blank"
                            rel="noreferrer"
                            className="block text-xs text-buddy-green hover:underline"
                          >
                            {text(doc.document_type, 'Document').replace(/_/g, ' ')} — {text(doc.status, 'submitted')}
                          </a>
                        ))}
                      </div>
                    )}
                  </div>
                )}
                <ReasonPrompt
                  open={review?.id === key}
                  action={review?.id === key ? review.decision : 'approved'}
                  submitLabel={review?.decision === 'rejected' ? 'Reject application' : 'Approve application'}
                  placeholder={review?.decision === 'rejected' ? 'Explain what is missing — the applicant sees this.' : 'Optional internal note.'}
                  busy={busy}
                  onSubmit={(reason) => submitReview(application, review?.decision || 'approved', reason)}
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
