import { describe, expect, it, vi, beforeEach } from 'vitest';
import { render, screen, waitFor, fireEvent } from '@testing-library/react';
import { MemoryRouter } from 'react-router-dom';
import { adminPortalApi, type PortalEventOrganiserApplication } from '@/api/adminPortal';
import AdminEventOrganisers from '@/pages/admin/AdminEventOrganisers';

vi.mock('@/api/adminPortal', async (importOriginal) => {
  const actual = await importOriginal<typeof import('@/api/adminPortal')>();
  return {
    ...actual,
    adminPortalApi: {
      getEventOrganiserApplications: vi.fn(),
      updateEventOrganiserApplication: vi.fn(),
    },
  };
});

const getApplications = adminPortalApi.getEventOrganiserApplications as unknown as ReturnType<typeof vi.fn>;
const reviewApplication = adminPortalApi.updateEventOrganiserApplication as unknown as ReturnType<typeof vi.fn>;

const env = (data: unknown[], count?: number) => ({
  success: true,
  data,
  message: '',
  errors: null,
  pagination: typeof count === 'number' ? { count, next: null, previous: null } : null,
});

const APPLICATION: PortalEventOrganiserApplication = {
  id: 'org-1',
  username: 'ada',
  display_name: 'Ada Mwangi',
  business_name: 'Ada Events',
  org_type: 'business',
  status: 'pending',
  city: 'Nairobi',
  country: 'Kenya',
  created_at: '2026-02-01T10:00:00Z',
};

const renderPage = () =>
  render(
    <MemoryRouter>
      <AdminEventOrganisers />
    </MemoryRouter>,
  );

beforeEach(() => {
  vi.clearAllMocks();
  getApplications.mockResolvedValue(env([APPLICATION], 1));
  reviewApplication.mockResolvedValue(env([{ ...APPLICATION, status: 'approved' }]));
});

describe('AdminEventOrganisers', () => {
  it('lists an application and approves it with an internal note', async () => {
    renderPage();
    await waitFor(() => expect(screen.getByText('Ada Events')).toBeInTheDocument());

    fireEvent.click(screen.getByRole('button', { name: /^Approve$/ }));
    const confirm = await screen.findByRole('button', { name: /approve application/i });
    fireEvent.change(screen.getByLabelText('Internal note'), { target: { value: 'documents verified' } });
    fireEvent.click(confirm);

    await waitFor(() =>
      expect(reviewApplication).toHaveBeenCalledWith('org-1', {
        status: 'approved',
        reviewer_notes: 'documents verified',
        rejection_reason: undefined,
      }),
    );
  });

  it('blocks a rejection until a reason is supplied, then sends it', async () => {
    renderPage();
    await waitFor(() => expect(screen.getByText('Ada Events')).toBeInTheDocument());

    fireEvent.click(screen.getByRole('button', { name: /^Reject$/ }));
    const confirm = await screen.findByRole('button', { name: /reject application/i });
    expect(confirm).toBeDisabled();

    fireEvent.change(screen.getByLabelText('Rejection reason'), { target: { value: 'missing business registration' } });
    fireEvent.click(confirm);

    await waitFor(() =>
      expect(reviewApplication).toHaveBeenCalledWith('org-1', {
        status: 'rejected',
        reviewer_notes: 'missing business registration',
        rejection_reason: 'missing business registration',
      }),
    );
  });

  it('shows an error state with a retry when the queue cannot load', async () => {
    getApplications.mockRejectedValue(new Error('nope'));
    renderPage();
    await waitFor(() => expect(screen.getByText(/Failed to load/i)).toBeInTheDocument());
    expect(screen.getByRole('button', { name: /retry/i })).toBeInTheDocument();
  });
});
