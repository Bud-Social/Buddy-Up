import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { CallRoom, isRecordingStatus, type CallTile } from '../CallRoom';
import { apiClient } from '@/api/client';

vi.mock('@/api/client', () => ({
  apiClient: {
    post: vi.fn(),
    get: vi.fn(),
  },
}));

vi.mock('@/api/messaging', () => ({ messagingApi: {} }));

vi.mock('@/api/profiles', () => ({
  profilesApi: { getBuddies: vi.fn().mockResolvedValue({ results: [] }) },
}));

vi.mock('@/store/authStore', () => ({
  useAuthStore: (sel: (s: unknown) => unknown) =>
    sel({ profile: { user_id: 'me', username: 'me' } }),
}));

const toastMock = vi.hoisted(() => vi.fn());

vi.mock('@/components/ui/Toast', () => ({
  useToast: () => ({ toast: toastMock }),
}));

vi.mock('@/lib/ringtone', () => ({
  playRingback: vi.fn(() => () => {}),
  playRingtone: vi.fn(() => () => {}),
  playFaintChime: vi.fn(),
}));

const api = apiClient as unknown as { post: ReturnType<typeof vi.fn>; get: ReturnType<typeof vi.fn> };

function tile(identity: string, over: Partial<CallTile> = {}): CallTile {
  return {
    identity,
    name: identity === 'me' ? 'Me' : `Person ${identity}`,
    avatarUrl: '',
    isLocal: identity === 'me',
    participant: { getTrackPublication: () => undefined },
    isAudioEnabled: true,
    isVideoEnabled: false,
    isScreenSharing: false,
    ...over,
  };
}

function renderRoom(over: Partial<Parameters<typeof CallRoom>[0]> = {}) {
  const props: Parameters<typeof CallRoom>[0] = {
    callState: 'in_call',
    callType: 'audio',
    cameraError: null,
    tiles: [tile('me'), tile('p2')],
    myUserId: 'me',
    remoteCallEvent: null,
    publishCallEvent: vi.fn(() => true),
    mediaSnapshot: vi.fn(() => null),
    sessionId: 'sess-1',
    identityName: 'Person p2',
    identityAvatar: '',
    isCallee: false,
    switchRequestFrom: null,
    switchPending: false,
    onRequestVideoSwitch: vi.fn(),
    onAcceptSwitch: vi.fn(),
    onDeclineSwitch: vi.fn(),
    onAccept: vi.fn(),
    onDecline: vi.fn(),
    onHangUp: vi.fn(),
    onToggleMute: vi.fn(),
    onToggleCamera: vi.fn(),
    onToggleScreenShare: vi.fn(),
    onSwitchCamera: vi.fn(),
    listAudioOutputs: vi.fn().mockResolvedValue([]),
    onSelectAudioOutput: vi.fn().mockResolvedValue(true),
    onAddBuddy: vi.fn(),
    ...over,
  };
  return render(<CallRoom {...props} />);
}

beforeEach(() => {
  vi.clearAllMocks();
  document.documentElement.className = 'dark';
  api.get.mockResolvedValue({ data: { status: 'idle', recording_url: null } });
  api.post.mockResolvedValue({ data: { status: 'recording', recording_url: null } });
});

describe('CallRoom controls — audio vs video mode', () => {
  it('audio call: primary row is Mute · Switch to video · Add buddy · Snap · Record · End, with a self tile', async () => {
    renderRoom();

    expect(screen.getByRole('button', { name: 'Mute' })).toBeDefined();
    expect(screen.getByRole('button', { name: 'Switch to video' })).toBeDefined();
    expect(screen.queryByRole('button', { name: /^Turn camera/ })).toBeNull();
    expect(screen.getByRole('button', { name: 'Add buddy' })).toBeDefined();
    expect(screen.getByRole('button', { name: 'Snapshot' })).toBeDefined();
    expect(screen.getByRole('button', { name: 'Record call' })).toBeDefined();
    expect(screen.getByRole('button', { name: 'End call' })).toBeDefined();

    // 2p audio parity: remote large stage + self small tile.
    expect(screen.getByTestId('self-tile')).toBeDefined();
    expect(within(screen.getByTestId('self-tile')).getByText('You')).toBeDefined();

    // Screen share lives in the overflow, not the primary row.
    expect(screen.queryByRole('button', { name: 'Share screen' })).toBeNull();
    await userEvent.click(screen.getByRole('button', { name: 'More actions' }));
    expect(screen.getByRole('button', { name: 'Share screen' })).toBeDefined();
    expect(screen.getByRole('button', { name: 'Audio output' })).toBeDefined();
    expect(screen.getByRole('button', { name: 'Chat' })).toBeDefined();
  });

  it('video call: camera toggle replaces the switch-to-video control', () => {
    renderRoom({
      callType: 'video',
      tiles: [tile('me', { isVideoEnabled: true }), tile('p2', { isVideoEnabled: true })],
    });

    expect(screen.getByRole('button', { name: 'Turn camera off' })).toBeDefined();
    expect(screen.queryByRole('button', { name: 'Switch to video' })).toBeNull();
    expect(screen.getByRole('button', { name: 'Record call' })).toBeDefined();
  });

  it('renders the primary controls in both light and dark themes', () => {
    const light = renderRoom();
    expect(screen.getByRole('button', { name: 'Mute' })).toBeDefined();
    light.unmount();

    document.documentElement.className = 'light';
    renderRoom();
    expect(screen.getByRole('button', { name: 'Mute' })).toBeDefined();
    expect(screen.getByRole('button', { name: 'End call' })).toBeDefined();
  });
});

describe('CallRoom group layout', () => {
  it('puts the first six tiles in the grid and the rest in a scroll strip below', () => {
    const tiles = [tile('me'), ...Array.from({ length: 7 }, (_, i) => tile(`p${i + 2}`))];
    renderRoom({ callType: 'video', tiles });

    const grid = screen.getByTestId('group-grid');
    expect(within(grid).getByText('Person p6')).toBeDefined();
    expect(within(grid).queryByText('Person p7')).toBeNull();

    const strip = screen.getByTestId('group-overflow-strip');
    expect(within(strip).getByText('Person p7')).toBeDefined();
    expect(within(strip).getByText('Person p8')).toBeDefined();
  });
});

describe('CallRoom egress recording', () => {
  it('reads server recording statuses correctly (not_recorded is not recording)', () => {
    expect(isRecordingStatus('recording')).toBe(true);
    expect(isRecordingStatus('active')).toBe(true);
    expect(isRecordingStatus('not_recorded')).toBe(false);
    expect(isRecordingStatus('ready')).toBe(false);
    expect(isRecordingStatus('recorded')).toBe(false);
    expect(isRecordingStatus(null)).toBe(false);
    expect(isRecordingStatus('')).toBe(false);
  });

  it('starts/stops via the session recording endpoint and offers the finished file', async () => {
    api.post
      .mockResolvedValueOnce({ data: { status: 'recording', recording_url: null } })
      .mockResolvedValueOnce({ data: { status: 'stopped', recording_url: 'https://example.com/rec.webm' } });

    renderRoom();

    await userEvent.click(screen.getByRole('button', { name: 'Record call' }));
    expect(api.post).toHaveBeenCalledWith('/messaging/calls/session/sess-1/recording/', { action: 'start' });
    expect(await screen.findByTestId('rec-indicator')).toBeDefined();
    expect(screen.getByTestId('rec-indicator').textContent).toContain('REC');

    await userEvent.click(screen.getByRole('button', { name: 'Stop recording' }));
    expect(api.post).toHaveBeenCalledWith('/messaging/calls/session/sess-1/recording/', { action: 'stop' });

    const ready = await screen.findByTestId('recording-ready');
    const download = within(ready).getByRole('link', { name: /Download/ });
    expect(download.getAttribute('href')).toContain('rec.webm');
    expect(within(ready).getByRole('button', { name: /Share/ })).toBeDefined();
    expect(toastMock).toHaveBeenCalledWith('success', 'Recording saved · Share/Download');
  });

  it('shows friendly copy (never raw server text) when recording stop fails', async () => {
    api.post
      .mockResolvedValueOnce({ data: { status: 'recording', recording_url: null } })
      .mockRejectedValueOnce({ response: { data: { message: 'egress exploded: stack trace token abc' } } });
    renderRoom();
    await userEvent.click(screen.getByRole('button', { name: 'Record call' }));
    await userEvent.click(screen.getByRole('button', { name: 'Stop recording' }));
    await vi.waitFor(() => {
      expect(toastMock).toHaveBeenCalledWith('error', 'Could not stop the recording — try again');
    });
    const shown = toastMock.mock.calls.map((c) => String(c[1] ?? '')).join(' ');
    expect(shown).not.toContain('egress exploded');
  });

  it('snapshot with nothing captured yet explains itself instead of downloading', async () => {
    renderRoom();
    await userEvent.click(screen.getByRole('button', { name: 'Snapshot' }));
    expect(toastMock).toHaveBeenCalledWith('info', 'Nothing to capture yet');
  });
});

describe('CallRoom palette', () => {
  it('shows the Bud Calls chip on the stage chrome', () => {
    renderRoom();
    expect(screen.getByTestId('bud-calls-chip').textContent).toBe('Bud Calls');
  });

  it('keeps participant name labels inside the tiles', () => {
    renderRoom({ tiles: [tile('me'), tile('p2')] });
    const selfTile = screen.getByTestId('self-tile');
    expect(within(selfTile).getByText('You')).toBeDefined();
  });
});
