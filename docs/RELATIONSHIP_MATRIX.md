# Relationship matrix: accounts, gyms, communities, shops, professionals

Who belongs to what, how the rows overlap, and where the boundary is enforced.
This is the audit of item 4; it is also the checklist permission tests are
written against.

## Core identities

| Thing | Row | Notes |
|---|---|---|
| Person | `accounts.User` + `profiles.Profile` | Email-only login; the profile carries `username`, `role`, `verification_status`. |
| Gym | `gyms.Gym` | Business entity. A person relates to it only through a membership row. |
| Community | `messaging.Conversation` (`is_community=True`) | A group thread with a membership roster. |
| Shop | `marketplace.Shop` | Linked to gyms through `ShopGymLink`. |
| Professional | `sessions.TrainerProfile` | 1:1 with a profile; the profile's `role`/`verification_status` certify it. |

## Membership tables (the source of truth)

| Relationship | Row | Roles / states |
|---|---|---|
| Person ↔ Gym | `GymMembership` | `owner`, `co_owner`, `moderator`, `trainer`, `member`; `subscription_active` gates access. |
| Person ↔ Community | `ConversationMembership` | `owner`, `admin`, `member`. |
| Shop ↔ Gym | `ShopGymLink` | `pending` / `accepted` (shop console reads `active` — see finding 1). |
| Professional ↔ Gym | `TrainerProfile.serving_gym` (primary) + `GymMembership(role='trainer')` (roster) + `GymTrainerEndorsement` + `GymOnlineCoach` | One primary gym, many roster/endorsement relations. |
| Person ↔ Session | `BookingSession(client, trainer)` | Both are profiles; the trainer must be a directory professional. |

## Overlap rules

- A person may be a member of many gyms and many communities at once. Roles are
  per-row, never global: being a gym owner grants nothing in another gym.
- `Profile.role` is the *professional* identity (user/trainer/coach/therapist/…);
  `GymMembership.role` is the *local* role in one gym. They are independent.
- A trainer serving a gym does not need a gym membership to be listed, but the
  roster/endorsement need the membership row. `serving_gym` is the primary gym
  shown on the profile; the roster is where they actually work.
- Community posts belong to the community, not to the gym that may be linked to
  it. Gym-console engagement on a community post is recorded with the acting
  gym (`gym` FK on like/repost/save rows) while the post's author stays the
  human profile.

## Security invariants and where they are enforced

1. Gym writes require an owner/co-owner membership of *that* gym
   (`gyms/views.py`, per-view `GymMembership` lookups).
2. Trainer availability is editable by the professional themselves or by an
   owner/co-owner of a gym they serve or belong to (`sessions/views.py
   _can_manage_trainer`).
3. Community posts and memberships are scoped to the conversation; community
   admins cannot act outside their community (`messaging/views.py`).
4. Shop operations are scoped to the shop's own membership rows; shop staff
   cannot read another shop's orders.
5. Limited/removed community posts are filtered for everyone except their
   author and staff (`messaging/views.py _hide_limited_posts`).
6. A booking that claims a published slot is validated against it (day, date
   range, exceptions, hours) server-side; prices are resolved server-side.

## Findings (to fix / decide)

1. **Shop link status vocabulary disagrees.** `marketplace` treats a link as
   `accepted`, `gyms/shop_views.py` treats it as `active`, and the public gym
   shops endpoint reads `accepted`. One canonical state is needed, or a shop
   linked through one path will disappear from the other.
2. **`serving_gym` is singular** while roster and endorsements are many. Keep it
   as the primary gym (recommended) and document it on the profile page.
3. **Gym acting identity.** Engagement rows carry both the acting profile and
   the gym; the UI must render the human author and the gym separately (this was
   the "gym as composer" bug already fixed in the feed serializers).
4. **Professional appearance.** `Profile.role`/`verification_status` already
   drive badges elsewhere; the profile screen should switch to the professional
   layout when certified and back to the regular layout when demoted. No
   separate "is professional" flag is stored.
5. **Portfolio data.** Gym-served time, live/session counts and client
   retention are derivable from `GymMembership`, `BookingSession`,
   `BuddyLive` and attendance rows; they need an aggregation endpoint and a
   trainer analytics panel rather than new storage.
