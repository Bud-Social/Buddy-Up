import { describe, expect, it, afterEach } from 'vitest';
import { fireEvent, render, screen } from '@testing-library/react';

import { ProductTour, TOUR_STOPS } from '@/components/features/landing/ProductTour';
import { REDUCED_MOTION_KEY } from '@/lib/reducedMotion';

describe('ProductTour', () => {
  afterEach(() => {
    window.localStorage.removeItem(REDUCED_MOTION_KEY);
  });

  it('lists every stop and shows the first real screenshot', () => {
    render(<ProductTour />);
    expect(screen.getByRole('heading', { name: /see it/i })).toBeDefined();
    for (const stop of TOUR_STOPS) {
      expect(screen.getByRole('button', { name: stop.title })).toBeDefined();
    }
    expect(screen.getByAltText(TOUR_STOPS[0].alt)).toBeDefined();
  });

  it('moves to the chosen stop and stops autoplaying', () => {
    render(<ProductTour />);
    const third = TOUR_STOPS[2];
    fireEvent.click(screen.getByRole('button', { name: third.title }));
    expect(screen.getByRole('heading', { name: third.title })).toBeDefined();
    expect(screen.getByAltText(third.alt)).toBeDefined();
    expect(screen.getByLabelText('Play tour')).toBeDefined();
  });

  it('does not autoplay when reduced motion is on', () => {
    window.localStorage.setItem(REDUCED_MOTION_KEY, 'on');
    render(<ProductTour />);
    expect(screen.getByLabelText('Play tour')).toBeDefined();
    expect(screen.queryByLabelText('Pause tour')).toBeNull();
  });
});
