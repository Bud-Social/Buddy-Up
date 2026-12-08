import { describe, expect, it } from 'vitest';
import {
  formatSharedActivity,
  formatSharedCountdown,
  formatSharedRoutine,
} from '../sharedContent';

describe('formatSharedCountdown', () => {
  it('shows current against the target with progress', () => {
    const view = formatSharedCountdown({
      display_reason: 'Sobriety',
      custom_reason: '',
      display_icon: '🍻',
      current_count: 7,
      target_count: 30,
      highest_count: 12,
      elapsed_units: 7,
      unit: 'days',
    });

    expect(view.title).toBe('Sobriety');
    expect(view.icon).toBe('🍻');
    expect(view.progressLabel).toBe('7 / 30 days');
    expect(view.progressPct).toBeCloseTo((7 / 30) * 100);
    expect(view.highestLabel).toBe('Highest 12 days');
    expect(view.streakLabel).toBe('7 days streak');
  });

  it('drops the target and high-water mark when the backend reports none', () => {
    const view = formatSharedCountdown({
      display_reason: '',
      custom_reason: 'Reading',
      display_icon: '',
      current_count: 1,
      target_count: 0,
      highest_count: 0,
      elapsed_units: 1,
      unit: 'days',
    });

    expect(view.title).toBe('Reading');
    expect(view.progressLabel).toBe('1 day');
    expect(view.progressPct).toBeNull();
    expect(view.highestLabel).toBeNull();
    expect(view.streakLabel).toBe('1 day streak');
  });

  it('caps progress at 100 and falls back for a bare countdown', () => {
    const view = formatSharedCountdown({
      display_reason: '',
      custom_reason: '',
      display_icon: '',
      current_count: 40,
      target_count: 30,
      highest_count: undefined,
      elapsed_units: Number.NaN,
      unit: 'hours',
    });

    expect(view.title).toBe('Countdown');
    expect(view.progressPct).toBe(100);
    expect(view.highestLabel).toBeNull();
    expect(view.streakLabel).toBeNull();
  });
});

describe('formatSharedRoutine', () => {
  it('labels target, streak and weekdays (Monday first)', () => {
    const view = formatSharedRoutine({
      display_name: 'Morning walk',
      name: 'Morning walk',
      custom_name: '',
      type: 'walk',
      type_label: 'Walk',
      target: 30,
      unit: 'min',
      streak: 2,
      days: [0, 3, 6],
      seeking_partner: true,
    });

    expect(view.title).toBe('Morning walk');
    expect(view.typeLabel).toBe('Walk');
    expect(view.targetLabel).toBe('30 min');
    expect(view.streakLabel).toBe('2 day streak');
    expect(view.daysLabel).toBe('Mon, Thu, Sun');
    expect(view.seekingPartner).toBe(true);
  });

  it('falls back through name fields and ignores out-of-range days', () => {
    const view = formatSharedRoutine({
      display_name: '',
      name: '',
      custom_name: 'Cold shower',
      type: 'other',
      type_label: '',
      target: 0,
      unit: 'times',
      streak: 0,
      days: [7, -1],
      seeking_partner: false,
    });

    expect(view.title).toBe('Cold shower');
    expect(view.typeLabel).toBe('Other');
    expect(view.targetLabel).toBeNull();
    expect(view.streakLabel).toBe('0 day streak');
    expect(view.daysLabel).toBeNull();
    expect(view.seekingPartner).toBe(false);
  });
});

describe('formatSharedActivity', () => {
  it('formats distance in km, duration and the start date', () => {
    const view = formatSharedActivity({
      activity_type: 'morning_run',
      started_at: '2026-06-01T12:00:00',
      duration_seconds: 3600 + 300,
      distance_meters: 5500,
    });

    expect(view.title).toBe('Morning Run');
    expect(view.distanceLabel).toBe('5.5 km');
    expect(view.durationLabel).toBe('1h 05m');
    expect(view.dateLabel).toMatch(/2026/);
  });

  it('omits metrics that were not recorded', () => {
    const view = formatSharedActivity({
      activity_type: null,
      started_at: 'not-a-date',
      duration_seconds: null,
      distance_meters: 0,
    });

    expect(view.title).toBe('Activity');
    expect(view.distanceLabel).toBeNull();
    expect(view.durationLabel).toBeNull();
    expect(view.dateLabel).toBeNull();
  });
});
