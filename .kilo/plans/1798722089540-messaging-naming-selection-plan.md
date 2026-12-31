# Messaging: Fix Confused Names + Selection/Options + Delete/Privacy

## Decisions (resolved with user)
- **Rename**: GROUP conversations only. 1:1 keeps using partner profile name (no custom 1:1 name).
- **Bulk selection (long-press)**: FULL bulk — conversations: pin/unpin, mute/unmute, archive/unarchive, delete-for-me, leave/report/delete group. Messages: multi-select with reactions, bulk forward, bulk delete (for-me + for-everyone).
- **Delete scope**: "delete for me" (viewer-only) + "delete for everyone" (time window and/or admin/owner).
- **E2E encryption**: FULL production E2E is a SEPARATE large program — explicitly OUT of scope for this task. Note it as a roadmap item; do not implement crypto here.
- E2E is NOT implemented in this task; current server-side plaintext storage stands.

## Current state (verified)
- **Naming bug (Flutter)**: `chat_screen.dart:1706` builds `myIds` (both ids); `:1722` computes `other` with the full set (correct); but `:1728` calls `ConversationIdentity.of(convo, myPrimaryId, myUsername:)` with only ONE id and no `myProfileUserId`. So the header title (`identity.name`) and subtitle (`other.username`) use different id sets → can disagree and a 1:1 can resolve to self. Members count (`:1806`) is `participantsData.length` (includes self). Groups fall back to literal 'Group'/'Conversation'.
- **No rename endpoint**: backend `ConversationPreferenceView.patch` (messaging/views.py:483) handles only `is_archived/is_muted/is_pinned`. No rename route. (Community rename exists at :1814 but is communities, not group conversations.) Web `Messages.tsx` `updateConversationPreferences` (~:384) same three fields.
- **Selection/long-press**: Flutter conversation list (`_MessagesTab`, archived reuses it) is tap-only (`ConversationTile` onTap). Flutter message bubble long-press (`message_bubble.dart:255` `_showActions`) has reply/forward/delete/react but no multi-select. Web `Messages.tsx`: no long-press/selection at all.
- **Delete/privacy**: `DeleteMessageView`, `ViewOnceOpenedView`, block/report exist; confirm delete scope (for-me vs everyone) and view-once media blanking on both clients. Non-members get `participants_data: []` + `member_count` (serializers.py:159-176) — good privacy boundary.

## Proposed changes (ordered)

1. **Single identity source of truth (fixes naming bug).** Refactor `ConversationIdentity.of` to accept the full `myIds` set (or both ids + username) and resolve `partner`/`isGroup`/name in one place; expose `partner`, `isGroup`, `displayName`, `memberCount` (excluding self). Update `chat_screen.dart` to use that SAME resolution for title, subtitle, avatar, and the `other` used for profile/block/report so they can never disagree; fix members count to exclude self. Add unit tests (self-exclusion with both ids, group vs 1:1, empty group_name, cold start empty ids). Mirror the robust logic in web `conversationDisplay.ts` for parity.
2. **Group rename (backend + clients).** New `PATCH /conversations/<id>/rename/` (member/owner-scoped) setting `group_name` (≤100 chars); extend `ConversationPreferenceView` or add a dedicated view. Wire into Flutter chat header (long-press/overflow) and web conversation menu. Keep 'Group'/'Conversation' fallback only when genuinely unnamed (prefer an inline "name this group" prompt).
3. **Conversation-list long-press + selection mode (Flutter).** Selection state (set of ids) in `_MessagesTab`/archived (shared widget); long-press enters selection (checkboxes, count, sticky actions: Pin, Mute, Archive, Delete-for-me, Leave/Report for groups); tap toggles; exit via close/confirm. Apply same to web (checkbox + bulk actions). Reuse for archived tab.
4. **Message multi-select (Flutter + web).** Build on bubble long-press: hold/tap a message enters select mode; multi-select enables reactions toggle, bulk forward, bulk delete (for-me + for-everyone with permission/time-window). Single-message action sheet retained for one.
5. **More list/header options.** Long-press/overflow menu on conversation tiles and chat header: Pin, Mute, Archive, Rename (groups), Leave/Report (groups), Block, Delete-chat. Ensure archived tab reuses the fixed list widget.
6. **Delete/privacy hardening.** Confirm/implement delete-for-me vs delete-for-everyone with time-window/admin authorization in `DeleteMessageView` + bulk path; verify view-once media blanking in feeds on Flutter and web; block at list level; rate-limit rename/bulk actions.

## Out of scope (explicit)
- Full production E2E encryption (separate program; roadmap note only). No crypto in this task.
- Message read-receipt/delivery redesign.

## Validation
- Flutter: `flutter analyze` clean; unit tests for identity (both ids, group/1:1, empty name, cold start) and selection-mode actions.
- Web: `tsc --noEmit` clean; rename round-trip + bulk selection tests.
- Backend: `manage.py test` in docker backend container — rename authorization, delete scopes (for-me/everyone), archive/pin/mute bulk, non-member roster privacy.
- Manual: Flutter 1:1 and group — header title/subtitle/avatar agree, never show self; archived names correct; long-press opens selection with full actions.

## Note on commit
User asked to commit prior changes first. This planning agent cannot run mutating commands. An implementation agent should commit the working-tree IntaSend/currency/marketplace/flutter-card fixes as a separate commit before/alongside this messaging work.