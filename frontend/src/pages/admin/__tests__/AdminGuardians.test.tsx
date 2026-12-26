import { describe, expect, it, vi, beforeEach } from 'vitest';
import { render, screen, waitFor, fireEvent } from '@testing-library/react';
import { MemoryRouter } from 'react-router-dom';
import { adminPortalApi, type PortalGuardianVerification } from '@/api/adminPortal';
import AdminGuardians from '@/pages/admin/AdminGuardians';

vi.mock('@/api/adminPortal', async (importOriginal) => {
  const actual = await importOriginal<typeof import('@/api/adminPortal')>();
  return {
    ...actual,
    adminPortalApi: {
      getGuardianVerifications: vi.fn(),
      updateGuardianVerification: vi.fn(),
    },
  };
});

const getVerifications = adminPortalApi.getGuardianVerifications as unknown as ReturnType<typeof vi.fn>;
const reviewVerification = adminPortalApi.updateGuardianVerification as unknown as ReturnType<typeof vi.fn>;

const env = (data: unknown[], count?: number) => ({
  success: true,
  data,
  message: '',
  errors: null,
  pagination: typeof count === 'number' ? { count, next: null, previous: null } : null,
});

const VERIFICATION: PortalGuardianVerification = {
  id: 'gv-1',
  teen_username: 'teen_ada',
  guardian_username: 'parent_ada',
  relationship: 'parent',
  status: 'pending',
  id_document_url: 'https://example.com/guardian-id.pdf',
  guardianship_document_url: 'https://example.com/guardianship.pdf',
  created_at: '2026-02-01T10:00:00Z',
};

const renderPage = () =>
  render(
    <MemoryRouter>
      <AdminGuardians />
    </MemoryRouter>,
  );

beforeEach(() => {
  vi.clearAllMocks();
  getVerifications.mockResolvedValue(env([VERIFICATION], 1));
  reviewVerification.mockResolvedValue(env([{ ...VERIFICATION, status: 'approved' }]));
});

describe('AdminGuardians', () => {
  it('lists a pending verification with both evidence documents', async () => {
    renderPage();
    await waitFor(() =>
      expect(screen.getByText(/Teen teen_ada · guardian parent_ada/)).toBeInTheDocument(),
    );

    fireEvent.click(screen.getByRole('button', { name: /^Details$/ }));
    expect(screen.getByRole('link', { name: /guardian ID document/i })).toHaveAttribute(
      'href',
      VERIFICATION.id_document_url,
    );
    expect(screen.getByRole('link', { name: /guardianship document/i })).toHaveAttribute(
      'href',
      VERIFICATION.guardianship_document_url,
    );
  });

  it('approves with an internal note', async () => {
    renderPage();
    await waitFor(() => expect(screen.getByText(/Teen teen_ada/)).toBeInTheDocument());

    fireEvent.click(screen.getByRole('button', { name: /^Approve$/ }));
    const confirm = await screen.findByRole('button', { name: /approve verification/i });
    fireEvent.change(screen.getByLabelText('Internal note'), { target: { value: 'ids match' } });
    fireEvent.click(confirm);

    await waitFor(() =>
      expect(reviewVerification).toHaveBeenCalledWith('gv-1', {
        status: 'approved',
        reviewer_notes: 'ids match',
        rejection_reason: undefined,
      }),
    );
  });

  it('requires a reason before rejecting', async () => {
    renderPage();
    await waitFor(() => expect(screen.getByText(/Teen teen_ada/)).toBeInTheDocument());

    fireEvent.click(screen.getByRole('button', { name: /^Reject$/ }));
    const confirm = await screen.findByRole('button', { name: /reject verification/i });
    expect(confirm).toBeDisabled();

    fireEvent.change(screen.getByLabelText('Rejection reason'), { target: { value: 'document unreadable' } });
    fireEvent.click(confirm);

    await waitFor(() =>
      expect(reviewVerification).toHaveBeenCalledWith('gv-1', {
        status: 'rejected',
        reviewer_notes: 'document unreadable',
        rejection_reason: 'document unreadable',
      }),
    );
  });
});
