import { afterEach, describe, expect, it } from 'vitest';
import { fireEvent, render, screen } from '@testing-library/react';
import { MemoryRouter } from 'react-router-dom';

import { TeenModeBanner } from '@/components/layout/TeenModeBanner';
import { useAuthStore } from '@/store/authStore';

const setAdult = (isAdult: boolean | null) => {
  useAuthStore.setState({
    profile: isAdult === null ? null : ({ is_adult: isAdult } as never),
  });
};

describe('TeenModeBanner', () => {
  afterEach(() => {
    useAuthStore.setState({ profile: null });
    window.sessionStorage.clear();
  });

  it('shows for a teen account', () => {
    setAdult(false);
    render(<MemoryRouter><TeenModeBanner /></MemoryRouter>);
    expect(screen.getByText(/Teen account/)).toBeInTheDocument();
  });

  it('is hidden for adults and signed-out users', () => {
    setAdult(true);
    const adult = render(<MemoryRouter><TeenModeBanner /></MemoryRouter>);
    expect(adult.container.innerHTML).toBe('');
    setAdult(null);
    const anon = render(<MemoryRouter><TeenModeBanner /></MemoryRouter>);
    expect(anon.container.innerHTML).toBe('');
  });

  it('can be dismissed for the session', () => {
    setAdult(false);
    render(<MemoryRouter><TeenModeBanner /></MemoryRouter>);
    fireEvent.click(screen.getByLabelText('Dismiss teen mode notice'));
    expect(screen.queryByText(/Teen account/)).toBeNull();
    expect(window.sessionStorage.getItem('bu_teen_banner_dismissed')).toBe('1');
  });
});
