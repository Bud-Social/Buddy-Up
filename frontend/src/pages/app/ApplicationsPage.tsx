import { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { Loader2, RefreshCw } from 'lucide-react';
import { marketplaceApi, type MarketplaceApplication } from '@/api/marketplace';
import { Card } from '@/components/ui/Card';
import { Badge } from '@/components/ui/Badge';
import { formatDate } from '@/pages/admin/format';

const STATUS_BADGES: Record<string, { variant: 'blue' | 'silver' | 'green' | 'orange' | 'red'; label: string }> = {
  draft: { variant: 'silver', label: 'Draft' },
  submitted: { variant: 'blue', label: 'Submitted' },
  under_review: { variant: 'orange', label: 'With a reviewer' },
  approved: { variant: 'green', label: 'Approved' },
  rejected: { variant: 'red', label: 'Rejected' },
};

function StatusBadge({ status }: { status: string }) {
  const b = STATUS_BADGES[status] || { variant: 'silver', label: status };
  return <Badge variant={b.variant} label={b.label} size="sm" />;
}

/**
 * Every marketplace / professional application the caller has, with a
 * "Details" dropdown per row showing the submitted details the backend now
 * includes on each row.
 */
export default function ApplicationsPage() {
  const navigate = useNavigate();
  const [rows, setRows] = useState<MarketplaceApplication[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [expandedId, setExpandedId] = useState<string | null>(null);

  useEffect(() => {
    let cancelled = false;
    marketplaceApi
      .getMyApplications()
      .then((res) => {
        if (cancelled) return;
        setRows(res.data || []);
      })
      .catch(() => {
        if (!cancelled) setError('Could not load applications.');
      });
    return () => {
      cancelled = true;
    };
  }, []);

  if (rows === null) {
    return (
      <div className="p-4 max-w-4xl mx-auto">
        <Card className="p-8 text-center">
          <Loader2 size={20} className="animate-spin mx-auto text-buddy-green" />
        </Card>
      </div>
    );
  }

  if (error) {
    return (
      <div className="p-4 max-w-4xl mx-auto">
        <Card className="p-6 text-center text-sm text-buddy-red">{error}</Card>
      </div>
    );
  }

  return (
    <div className="p-4 max-w-4xl mx-auto space-y-4">
      <div>
        <h1 className="font-display text-2xl font-bold">Applications</h1>
        <p className="text-sm text-buddy-text-secondary mt-0.5">
          Your marketplace and professional applications. Expand a row for
          the submitted details.
        </p>
      </div>

      {rows.length === 0 && (
        <Card className="p-8 text-center">
          <p className="text-sm text-buddy-text-secondary">No applications yet.</p>
        </Card>
      )}

      {rows.map((row) => {
        const expanded = expandedId === row.id;
        return (
          <Card key={row.id} className="p-4" data-testid="application-row">
            <div className="flex flex-wrap items-center gap-2">
              <span className="text-sm font-semibold">{row.title}</span>
              <StatusBadge status={row.status || row.status_label || 'draft'} />
              <span className="text-[11px] text-buddy-text-secondary">
                {formatDate(row.submitted_at)}
              </span>
              <button
                type="button"
                onClick={() => setExpandedId(expanded ? null : row.id)}
                className="ml-auto text-[11px] text-buddy-green hover:underline"
              >
                {expanded ? 'Hide details' : 'Details'}
              </button>
            </div>

            {row.next_step && (
              <p className="text-[12px] text-buddy-text-secondary mt-2">{row.next_step}</p>
            )}
            {row.rejection_reason && (
              <p className="text-[12px] text-buddy-red mt-1">{row.rejection_reason}</p>
            )}

            {expanded && (
              <div className="mt-3 space-y-1 rounded-xl border border-buddy-surface-raised p-3 text-[11px] text-buddy-text-secondary">
                <p className="font-semibold text-buddy-text-primary">Submitted details</p>
                {Object.keys(row.details || {}).length === 0 && (
                  <p>No submitted details.</p>
                )}
                {Object.entries(row.details || {}).map(([label, value]) => (
                  <p key={label}>
                    <span className="text-buddy-text-secondary">{label}:</span>{' '}
                    {typeof value === 'object' ? JSON.stringify(value) : String(value ?? '—')}
                  </p>
                ))}
              </div>
            )}

            {(row.portal_available && row.portal_route) || row.resubmit_allowed ? (
              <div className="mt-3 flex gap-2">
                {row.portal_available && row.portal_route ? (
                  <button
                    type="button"
                    onClick={() => navigate(row.portal_route!)}
                    className="text-[11px] text-buddy-green hover:underline"
                  >
                    Open portal
                  </button>
                ) : null}
                {row.resubmit_allowed && (
                  <button
                    type="button"
                    onClick={() => navigate('/verification/categories')}
                    className="text-[11px] text-buddy-green hover:underline"
                  >
                    Update & resubmit
                  </button>
                )}
              </div>
            ) : null}
          </Card>
        );
      })}
    </div>
  );
}
