import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, waitFor } from '@testing-library/react';
import { MemoryRouter, Route, Routes } from 'react-router-dom';
import Messages from '../Messages';
import { messagingApi, type Conversation, type Message } from '@/api/messaging';
import { ToastProvider } from '@/components/ui/Toast';

window.matchMedia = ((query: string) => ({
  matches: false,
  media: query,
  onchange: null,
  addEventListener: vi.fn(),
  removeEventListener: vi.fn(),
  addListener: vi.fn(),
  removeListener: vi.fn(),
  dispatchEvent: vi.fn(),
})) as unknown as typeof window.matchMedia;

Element.prototype.scrollIntoView = vi.fn();

vi.mock('react-router-dom', async () => {
  const actual = await vi.importActual<typeof import('react-router-dom')>('react-router-dom');
  return { ...actual, useNavigate: () => vi.fn() };
});

vi.mock('@/api/messaging', () => ({
  messagingApi: {
    getConversations: vi.fn(),
    getMessages: vi.fn(),
    getConversation: vi.fn(),
    markRead: vi.fn(),
    linkPreview: vi.fn(),
    sendMessage: vi.fn(),
  },
}));

/** The socket transport is a seam here: capture the event handler. */
const chat = vi.hoisted(() => ({
  onEvent: null as null | ((e: unknown) => void),
}));

vi.mock('@/hooks/useChatSocket', () => ({
  useChatSocket: ({ onEvent }: { onEvent: (e: unknown) => void }) => {
    chat.onEvent = onEvent;
    return {
      sendMessage: vi.fn(() => true),
      sendTypingStart: vi.fn(),
      sendTypingStop: vi.fn(),
      sendRead: vi.fn(),
      sendReact: vi.fn(),
      sendCallSignal: vi.fn(),
    };
  },
}));

vi.mock('@/hooks/useLiveKitCall', () => ({
  useLiveKitCall: () => ({
    callState: 'idle', callType: 'audio', tiles: [], cameraError: null, sessionId: null,
    myUserId: 'user-me', switchPending: false,
  }),
}));

vi.mock('@/hooks/usePresence', () => ({
  usePresence: () => ({}),
  formatLastSeen: () => '',
}));

vi.mock('@/store/authStore', () => ({
  useAuthStore: (sel: (s: unknown) => unknown) =>
    sel({ profile: { user_id: 'user-me', display_name: 'Me', username: 'me' } }),
}));

vi.mock('@/store/callStore', () => ({
  useCallStore: (sel: (s: unknown) => unknown) => sel({ acceptedInvite: null, setAcceptedInvite: vi.fn() }),
}));

vi.mock('@/store/sidebarStore', () => ({
  useSidebarStore: (sel: (s: unknown) => unknown) => sel({ openMobile: vi.fn() }),
}));

vi.mock('@/store/chatPreferencesStore', () => ({
  useChatPreferences: () => ({ background: undefined, senderBubbleColor: undefined, receiverBubbleColor: undefined, perConversationThemes: {} }),
}));

vi.mock('@/components/chat/CallRoom', () => ({ CallRoom: () => null }));
vi.mock('@/components/chat/AttachmentMenu', () => ({ AttachmentMenu: () => null }));
vi.mock('@/components/chat/VoiceNoteRecorder', () => ({ VoiceNoteRecorder: () => null }));
vi.mock('@/components/chat/CameraCapture', () => ({ CameraCapture: () => null }));
vi.mock('@/components/chat/CustomAudioPlayer', () => ({ CustomAudioPlayer: () => null }));
vi.mock('@/components/chat/ChatThemePicker', () => ({ ChatThemePicker: () => null }));
vi.mock('@/components/chat/DocumentPreview', () => ({ default: () => null }));
vi.mock('emoji-picker-react', () => ({ default: () => null }));

const api = messagingApi as unknown as Record<string, ReturnType<typeof vi.fn>>;

const ME = 'user-me';
const THEM = 'u-2';
const CONVO_ID = 'c1';

const CONVO: Conversation = {
  id: CONVO_ID,
  is_group: false,
  group_name: '',
  group_avatar_url: '',
  group_gym_id: null,
  sub_channel: '',
  call_in_progress: false,
  participants_data: [
    { user_id: ME, username: 'me', display_name: 'Me', avatar_url: '', verification_status: '', role: 'user' },
    { user_id: THEM, username: 'dawn', display_name: 'Dawn', avatar_url: '', verification_status: '', role: 'user' },
  ],
  unread_count: 0,
  last_message: null,
  last_message_at: '',
  created_at: '',
  promotion_id: null,
  promotion_requested_by: null,
} as Conversation;

function msg(over: Partial<Message> & { id: string }): Message {
  return {
    conversation_id: CONVO_ID,
    sender_id: ME,
    message_type: 'text',
    body: '',
    media_url: '',
    media_mime: '',
    file_name: '',
    reply_to_id: null,
    metadata: {},
    is_read: false,
    deleted_for: [],
    view_once: false,
    view_once_opened_at: null,
    sender_data: CONVO.participants_data[0],
    reply_data: null,
    reactions: {},
    created_at: '2026-10-06T09:00:00Z',
    ...over,
  } as Message;
}

const MESSAGES: Message[] = [
  msg({ id: 'mine-vo', message_type: 'photo', media_url: 'https://example.com/mine.jpg', view_once: true }),
  msg({
    id: 'theirs-vo',
    sender_id: THEM,
    message_type: 'photo',
    media_url: '',
    view_once: true,
    sender_data: CONVO.participants_data[1],
  }),
  msg({ id: 'mine-text', body: 'mine hello' }),
  msg({ id: 'theirs-text', sender_id: THEM, body: 'theirs hello', sender_data: CONVO.participants_data[1] }),
];

beforeEach(() => {
  vi.clearAllMocks();
  chat.onEvent = null;
  api.getConversations.mockResolvedValue({ data: [CONVO] });
  api.getMessages.mockResolvedValue({ data: MESSAGES });
  api.getConversation.mockResolvedValue({ data: null });
  api.markRead.mockResolvedValue({ data: {} });
  api.linkPreview.mockResolvedValue({ data: {} });
});

function renderMessages() {
  return render(
    <ToastProvider>
      <MemoryRouter initialEntries={[`/messages/${CONVO_ID}`]}>
        <Routes>
          <Route path="/messages" element={<Messages />} />
          <Route path="/messages/:conversationId" element={<Messages />} />
        </Routes>
      </MemoryRouter>
    </ToastProvider>,
  );
}

describe('Messages — view-once socket updates', () => {
  it('turns the sender bubble into an "Opened" tombstone when view_once_opened arrives', async () => {
    renderMessages();

    // Sender still sees their own media with the not-opened badge; the
    // recipient still sees the tap-to-view gate.
    expect(await screen.findByText(/Not opened/, undefined, { timeout: 8000 })).toBeDefined();
    expect(await screen.findByText('View once', undefined, { timeout: 8000 })).toBeDefined();

    await waitFor(() => expect(chat.onEvent).not.toBeNull());
    chat.onEvent?.({
      type: 'view_once_opened',
      conversation_id: CONVO_ID,
      message_id: 'mine-vo',
      view_once_opened_at: '2026-10-06T09:05:00Z',
    });

    const tombstone = await screen.findByTestId('view-once-tombstone');
    expect(tombstone.textContent).toContain('Opened');
    await waitFor(() => expect(screen.queryByText(/Not opened/)).toBeNull());
    // The recipient gate is untouched by the sender-side event.
    expect(screen.getByText('View once')).toBeDefined();
  });

  it('ignores a view_once_opened for another conversation', async () => {
    renderMessages();
    expect(await screen.findByText(/Not opened/, undefined, { timeout: 8000 })).toBeDefined();

    await waitFor(() => expect(chat.onEvent).not.toBeNull());
    chat.onEvent?.({
      type: 'view_once_opened',
      conversation_id: 'someone-else',
      message_id: 'mine-vo',
      view_once_opened_at: '2026-10-06T09:05:00Z',
    });

    expect(screen.queryByTestId('view-once-tombstone')).toBeNull();
    expect(screen.getByText(/Not opened/)).toBeDefined();
  });
});

describe('Messages — Flutter parity chrome', () => {
  it('marks the Messages tab with the green selected pill', async () => {
    renderMessages();
    const tab = await screen.findByRole('button', { name: 'Messages' });
    expect(tab.className).toContain('bg-buddy-green');
    expect(tab.className).toContain('rounded-full');
  });

  it('renders mine as a green-gradient bubble and theirs on the raised surface', async () => {
    renderMessages();
    const mine = await screen.findByText('mine hello', undefined, { timeout: 8000 });
    expect(mine.closest('div')?.className).toContain('from-buddy-green');
    expect(mine.closest('div')?.className).toContain('rounded-br-[5px]');

    const theirs = await screen.findByText('theirs hello', undefined, { timeout: 8000 });
    expect(theirs.closest('div')?.className).toContain('bg-buddy-surface-raised');
    expect(theirs.closest('div')?.className).toContain('rounded-bl-[5px]');
  });

  it('keeps a fixed-height typing slot above the composer and fills it on typing_start', async () => {
    renderMessages();
    await screen.findByPlaceholderText('Message...');

    const slot = screen.getByTestId('typing-slot');
    expect(slot.className).toContain('h-9');
    expect(slot.textContent).toBe('');

    await waitFor(() => expect(chat.onEvent).not.toBeNull());
    chat.onEvent?.({ type: 'typing_start', user_id: THEM, username: 'dawn', display_name: 'Dawn', avatar_url: '' });
    await waitFor(() => expect(screen.getByTestId('typing-slot').textContent).toContain('Dawn is typing'));
  });
});
