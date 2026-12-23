import { beforeEach, describe, expect, it, vi } from 'vitest';
import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { MemoryRouter } from 'react-router-dom';

import Marketplace from '@/pages/app/Marketplace';
import { marketplaceApi } from '@/api/marketplace';

vi.mock('@/api/marketplace', () => ({
  marketplaceApi: {
    getCart: vi.fn(),
    addToCart: vi.fn(),
    getEvents: vi.fn(),
    getMealPlans: vi.fn(),
    getProgrammes: vi.fn(),
    getProducts: vi.fn(),
  },
}));

const market = marketplaceApi as unknown as Record<string, ReturnType<typeof vi.fn>>;

const envelope = (data: unknown) => ({
  success: true,
  data,
  message: 'OK',
  errors: null,
  pagination: { count: 0 },
});

describe('Marketplace tabs', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    market.getCart.mockResolvedValue(envelope({ items: [], total_items: 0 }));
    for (const key of ['getEvents', 'getMealPlans', 'getProgrammes', 'getProducts']) {
      market[key].mockResolvedValue(envelope([]));
    }
  });

  const renderPage = () =>
    render(
      <MemoryRouter>
        <Marketplace />
      </MemoryRouter>,
    );

  it('renders every marketplace tab', async () => {
    renderPage();
    for (const label of ['Events', 'Meal Plans', 'Programmes', 'Products']) {
      expect(
        await screen.findByRole('button', { name: new RegExp(label, 'i') }),
      ).toBeInTheDocument();
    }
  });

  it('loads the events tab first and fetches another on selection', async () => {
    renderPage();
    await screen.findByRole('button', { name: /events/i });
    expect(market.getEvents).toHaveBeenCalled();
    await userEvent.click(screen.getByRole('button', { name: /meal plans/i }));
    expect(market.getMealPlans).toHaveBeenCalled();
  });
});
