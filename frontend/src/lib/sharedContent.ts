/**
 * Presentation helpers for a visitor profile's shared-content tabs
 * (Activities / Countdowns / Routines).
 *
 * The backend has already decided what the viewer may see, so these helpers
 * only turn a row into honest labels — they never filter by visibility.
 * Numbers the backend did not report are omitted rather than shown as "—".
 */

import type { Routine, UserCountdown } from '@/types/countdowns';
import { formatDurationShort, formatKm } from './activityMetrics';

/** Monday first, matching the backend contract (0 = Monday). */
const ROUTINE_DAY_LABELS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'] as const;

/** "1 day" / "7 days" — singularise a plural unit for a count of one. */
function unitLabel(unit: string, count: number): string {
  return count === 1 ? unit.replace(/s$/, '') : unit;
}

/** "morning_run" -> "Morning Run" */
function titleCase(value: string): string {
  return value
    .replace(/[_-]+/g, ' ')
    .trim()
    .replace(/\b\w/g, (c) => c.toUpperCase());
}

export interface SharedCountdownView {
  title: string;
  icon: string | null;
  /** "7 / 30 days" with a target, "7 days" without one. */
  progressLabel: string;
  /** 0–100 towards the target, or null when there is no target. */
  progressPct: number | null;
  /** "Highest 12 days", or null when the backend reported no high. */
  highestLabel: string | null;
  /** "3 days streak" for the current run, or null when unreported. */
  streakLabel: string | null;
}

export function formatSharedCountdown(
  countdown: Pick<
    UserCountdown,
    'display_reason' | 'custom_reason' | 'display_icon' | 'current_count' | 'target_count' | 'highest_count' | 'elapsed_units' | 'unit'
  >,
): SharedCountdownView {
  const current = countdown.current_count ?? 0;
  const target = countdown.target_count ?? 0;
  const unit = countdown.unit || 'days';
  const highest = countdown.highest_count;
  const elapsed = countdown.elapsed_units;

  return {
    title: countdown.display_reason || countdown.custom_reason || 'Countdown',
    icon: countdown.display_icon || null,
    progressLabel: target > 0
      ? `${current} / ${target} ${unitLabel(unit, target)}`
      : `${current} ${unitLabel(unit, current)}`,
    progressPct: target > 0 ? Math.min(100, Math.max(0, (current / target) * 100)) : null,
    highestLabel: highest != null && highest > 0
      ? `Highest ${highest} ${unitLabel(unit, highest)}`
      : null,
    streakLabel: elapsed != null && Number.isFinite(elapsed)
      ? `${elapsed} ${unitLabel(unit, elapsed)} streak`
      : null,
  };
}

export interface SharedRoutineView {
  title: string;
  typeLabel: string;
  /** "30 min", or null when the routine carries no target. */
  targetLabel: string | null;
  /** "2 day streak", following the Routines page wording. */
  streakLabel: string | null;
  /** "Mon, Thu", or null when no weekdays are set. */
  daysLabel: string | null;
  seekingPartner: boolean;
}

export function formatSharedRoutine(
  routine: Pick<
    Routine,
    'display_name' | 'name' | 'custom_name' | 'type' | 'type_label' | 'target' | 'unit' | 'streak' | 'days' | 'seeking_partner'
  >,
): SharedRoutineView {
  const typeLabel = routine.type_label || (routine.type ? titleCase(routine.type) : '');

  return {
    title: routine.display_name || routine.name || routine.custom_name || typeLabel || 'Routine',
    typeLabel,
    targetLabel: routine.target != null && routine.target > 0
      ? `${routine.target}${routine.unit ? ` ${routine.unit}` : ''}`
      : null,
    streakLabel: routine.streak != null && Number.isFinite(routine.streak)
      ? `${routine.streak} day streak`
      : null,
    daysLabel: Array.isArray(routine.days) && routine.days.length > 0
      ? (routine.days
          .map((day) => ROUTINE_DAY_LABELS[day])
          .filter(Boolean)
          .join(', ') || null)
      : null,
    seekingPartner: Boolean(routine.seeking_partner),
  };
}

/** The activity fields the shared-content cards display. */
export interface SharedActivityFacts {
  activity_type?: string | null;
  started_at?: string | null;
  duration_seconds?: number | null;
  distance_meters?: number | null;
}

export interface SharedActivityView {
  title: string;
  /** "5.5 km", or null when the activity recorded no distance. */
  distanceLabel: string | null;
  /** "45m" / "1h 05m", or null when no duration was recorded. */
  durationLabel: string | null;
  /** Localised start date, or null when there is no usable date. */
  dateLabel: string | null;
}

export function formatSharedActivity(activity: SharedActivityFacts): SharedActivityView {
  let dateLabel: string | null = null;
  if (activity.started_at) {
    const started = new Date(activity.started_at);
    if (!Number.isNaN(started.getTime())) {
      dateLabel = started.toLocaleDateString();
    }
  }

  return {
    title: activity.activity_type ? titleCase(activity.activity_type) : 'Activity',
    distanceLabel: formatKm(activity.distance_meters),
    durationLabel: formatDurationShort(activity.duration_seconds),
    dateLabel,
  };
}
