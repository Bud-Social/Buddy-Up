"""Staff roles, two-person approvals, and the record of both.

This app owns the two tables that make ``ScopedPlatformAdmin``'s ``scope``
string *mean* something, the request queue for the handful of actions that must
never be applied by the person who asked for them, and the two tables that
answer "what did staff actually do, and what was actually sent".

Two models do the jobbing:

* :class:`StaffRole` — one row per staff user holding a role and its scopes.
* :class:`AccountActionRequest` — a high-risk action waiting for a second pair
  of eyes.

Two more record what happened, because neither of the above is an audit trail:
a ``StaffRole`` row answers "what role does this person hold *now*", and an
``AccountActionRequest`` answers "what is this request", but neither answers
"what happened at 14:32 on Tuesday".

* :class:`AdminActionLog` — one immutable row per mutating staff action.
* :class:`EmailLog` — one row per message sent to a user, with its outcome.

Why one role per user (:class:`StaffRole` is a ``OneToOne``, not a
``StaffRoleGrant`` join table):

* The live DB has exactly one staff user and zero permission groups. A second
  table would be an unexercised abstraction bought at the cost of an extra
  query on every authorisation check — and authorisation runs on all 27 portal
  routes, so that query is the hot path.
* Every role in ``DEFAULT_SCOPES_BY_ROLE`` is a *job*, not a permission bundle
  a person accumulates. Nobody is "half finance, half logistics" here; if the
  shape is ever needed, ``scopes`` on the row already expresses the union
  without a second table.
* ``scopes`` is the escape hatch. ``role`` sets the floor via
  ``DEFAULT_SCOPES_BY_ROLE``, and the stored list adds to it. Adding a scope
  to a person is a column write, not a row insert, so the common case needs no
  schema change.

Effective scopes
----------------
A role's effective scopes are ``DEFAULT_SCOPES_BY_ROLE[role] | set(row.scopes)``
— the defaults are a floor the role definition owns, the stored list is a
per-person override on top. ``DEFAULT_SCOPES_BY_ROLE[role]`` can therefore never
be *narrowed* by deleting from ``scopes``; to narrow a role you change the
mapping in code, which is reviewable.

Back-compat branch
------------------
A staff user with **no** ``StaffRole`` row keeps unrestricted access — see
:func:`apps.governance.services.effective_scopes`. This app is new; the portal's
scopes were metadata only until now, and locking out the existing operator
because nobody had filled in a table yet would break the console on deploy.
Such a user is treated as holding every scope. ``is_superuser`` bypasses the
check outright.
"""
from uuid import uuid4

from django.conf import settings
from django.db import models
from django.utils import timezone

from common.models import TimestampedModel

# ---------------------------------------------------------------------------
# Scopes
# ---------------------------------------------------------------------------

# Every scope string that is actually declared on a portal route, collected from
# the ``ScopedPlatformAdmin.for_scope(...)`` calls in apps/admin_portal/views.py.
#
# Kept as a frozen literal on purpose: it is the back-compat allow-list for
# role-less staff and the value ``role='admin'`` expands to, so it must not be
# computed from the URL table at import time (a typo in one route would silently
# become a privilege). ``apps.admin_portal.tests.ScopeCoverageTests`` fails if a
# route declares a scope missing from here.
ALL_SCOPES = frozenset({
    # Users
    'users',
    'users.read',
    'users.write',
    # Shops & certification
    'shops',
    'shops.read',
    'shops.certifications',
    'shops.certifications.read',
    # Orders & cases
    'orders.read',
    'orders.write',
    'orders.cases.read',
    'orders.cases.write',
    # Gyms
    'gyms',
    'gyms.read',
    # Communities
    'communities.read',
    # Logistics
    'logistics',
    'logistics.read',
    'logistics.applications.read',
    'logistics.applications.write',
    # Wallet
    'wallet.read',
    'wallet.reconcile',
    # Events
    'events.applications.read',
    'events.applications.write',
    # Guardian / teen safety reviews
    'guardians.verifications.read',
    'guardians.verifications.write',
    # Analytics — the platform-wide staff console at /api/v1/portal/analytics/.
    # `analytics.read` views; `analytics.export` moves data off-platform, so it
    # is deliberately a separate scope from reading it on screen.
    'analytics.read',
    'analytics.export',
})

# Scopes that are defined and grantable but are not (yet) declared on any route.
#
# Tracked separately from ALL_SCOPES rather than mixed in, because mixing them
# would defeat ALL_SCOPES' job: it is the back-compat allow-list, so every entry
# in it is a privilege handed to a role-less staff user. A scope nothing reads
# has no business widening that.
#
# ``moderation.*`` — the moderation routes live at /api/v1/moderation/ and
# apps/moderation/views.py authorises with a bare ``IsAdminUser``; it declares no
# scopes. Defined here so a moderator role is expressible and so adopting them
# later is not a rename.
MODERATION_SCOPES = (
    'moderation.reports.read',
    'moderation.reports.write',
    'moderation.content_flags.read',
    'moderation.content_flags.write',
    'moderation.appeals.read',
    'moderation.appeals.write',
    'moderation.actions.read',
)

# ``users.write-lite`` — the narrow user-write a support agent needs. No route
# declares it, so today it grants nothing on its own: a support agent reaches the
# routes they were given via ``users.read``, and this scope exists to be the
# thing ``apps.admin_portal`` splits ``users.write`` into once it grows a
# profile-edit route that does not also suspend. Naming it now, while it is
# inert, is cheaper than renaming it later once operators depend on it.
UNROUTED_SCOPES = MODERATION_SCOPES + ('users.write-lite',)

# Everything a role may legitimately hold.
KNOWN_SCOPES = frozenset(ALL_SCOPES) | frozenset(UNROUTED_SCOPES)


class StaffRole(TimestampedModel):
    """A staff user's role, and the scopes it grants.

    ``scopes`` is stored *in addition to* the role's defaults, not instead of
    them — see the module docstring. It exists for the occasional extra domain
    (a support lead who also reads logistics) and defaults to empty.
    """

    ROLE_CHOICES = [
        ('admin', 'Administrator'),
        ('moderator', 'Moderator'),
        ('support', 'Support Agent'),
        ('gym_relations', 'Gym Relations'),
        ('supplier_relations', 'Supplier Relations'),
        ('logistics', 'Logistics'),
        ('finance', 'Finance'),
        ('verification_regulator', 'Verification Regulator'),
    ]

    # UUID primary key, matching AccountActionRequest and the repo's convention
    # for staff-facing tables: ids appear in URLs and admin URLs, and a guessable
    # sequential id on the role table would let an unauthenticated prober
    # enumerate how many staff accounts exist.
    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    user = models.OneToOneField(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='staff_role',
    )
    role = models.CharField(max_length=32, choices=ROLE_CHOICES)
    scopes = models.JSONField(default=list, blank=True)
    granted_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='staff_roles_granted',
    )
    granted_at = models.DateTimeField(default=timezone.now)
    notes = models.TextField(blank=True)
    revoked_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'governance_staff_role'
        indexes = [
            models.Index(fields=['role']),
            models.Index(fields=['revoked_at']),
        ]

    def __str__(self):
        return f'{self.user} as {self.role}'

    @property
    def is_active(self):
        """A revoked row grants nothing. It is kept for the audit trail."""
        return self.revoked_at is None


# The role -> default scope floor. See the module docstring for how ``scopes``
# combines with this.
DEFAULT_SCOPES_BY_ROLE = {
    # Everything the portal exposes. The back-compat role-less staff user is
    # equivalent to this.
    'admin': set(ALL_SCOPES),

    # Report/flag/appeal triage. Deliberately excludes users.write: a moderator
    # can decide content, not accounts.
    'moderator': {
        'moderation.reports.read',
        'moderation.reports.write',
        'moderation.content_flags.read',
        'moderation.content_flags.write',
        'moderation.appeals.read',
        'moderation.appeals.write',
        'moderation.actions.read',
    },

    'support': {
        'users.read',
        'orders.read',
        # A support agent can freeze a session, correct a profile field and read
        # an order — not ban, not pay, not approve money. Read-only analytics
        # helps them answer "is this account active?" without granting export.
        'users.write-lite',
        'analytics.read',
    },

    'gym_relations': {
        'gyms',
        'gyms.read',
        'users.read',
    },

    'supplier_relations': {
        'shops',
        'shops.read',
        'orders.read',
        'users.read',
    },

    'logistics': {
        'logistics',
        'logistics.read',
        'logistics.applications.read',
        'logistics.applications.write',
        'orders.read',
    },

    'finance': {
        'wallet.read',
        'wallet.reconcile',
        'orders.read',
        'orders.write',
        'analytics.read',
        'analytics.export',
    },

    # Certifies shops. Note it gets ``shops.certifications`` (the deciding scope)
    # but not plain ``shops`` — a regulator settles a certification queue, it
    # does not rewrite a shop's handle or category.
    'verification_regulator': {
        'shops.certifications',
        'shops.certifications.read',
        'users.read',
    },
}

# Sanity: every choice must have defaults, and every default a role must be
# declared in the choices list. This is cheap and turns a typo into an
# import-time failure rather than a staff member silently holding no scopes.
assert set(DEFAULT_SCOPES_BY_ROLE) == {c[0] for c in StaffRole.ROLE_CHOICES}, (
    'DEFAULT_SCOPES_BY_ROLE and StaffRole.ROLE_CHOICES disagree'
)


# ---------------------------------------------------------------------------
# Two-person approvals
# ---------------------------------------------------------------------------

class AccountActionRequest(TimestampedModel):
    """A high-risk account action awaiting a second, independent approver.

    The point is separation of duties. A requester can *ask* for a ban; they
    cannot grant it, even though they hold the scope it needs. The invariant is
    enforced in the view (:meth:`apps.governance.views.ApprovalViewSet._decide`),
    not here, because it needs the acting user.

    ``requested_by_profile`` is a denormalised snapshot of the requester's
    display name taken at request time. ``requested_by`` is ``SET_NULL``, so
    deleting the actor would otherwise erase who asked — exactly the row you
    most want to still be able to audit.
    """

    ACTION_CHOICES = [
        ('ban', 'Ban Account'),
        ('suspension', 'Suspend Account'),
        ('verification_decision', 'Verification Decision'),
        ('payout', 'Payout'),
        ('staff_role_grant', 'Grant Staff Role'),
    ]

    STATUS_CHOICES = [
        ('pending', 'Pending'),
        ('approved', 'Approved'),
        ('rejected', 'Rejected'),
        ('cancelled', 'Cancelled'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    action = models.CharField(max_length=32, choices=ACTION_CHOICES)
    # Nullable, and deliberately so: a staff *invitation* is addressed to an
    # email address, which may not have an account yet. Every other action this
    # queue carries acts on an existing user, so for those it stays required.
    # The email an approval concerns always lives in ``payload['email']``, so
    # the audit record does not lose the "who is this about" answer that
    # ``requested_by_profile`` already preserves for a deleted requester.
    target_user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='governance_action_requests',
        null=True,
        blank=True,
    )
    payload = models.JSONField(default=dict, blank=True)
    status = models.CharField(max_length=16, choices=STATUS_CHOICES, default='pending')
    requested_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='governance_requests_raised',
    )
    requested_by_profile = models.CharField(max_length=120, blank=True)
    decided_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='governance_requests_decided',
    )
    decided_at = models.DateTimeField(null=True, blank=True)
    decision_note = models.TextField(blank=True)
    requires_second = models.BooleanField(default=True)
    applied_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'governance_account_action_request'
        ordering = ['-created_at']
        indexes = [
            models.Index(fields=['status', '-created_at']),
            models.Index(fields=['target_user', '-created_at']),
        ]

    def __str__(self):
        return f'{self.action} on {self.target_user} ({self.status})'

    # -- scope each action needs from the *approver* -------------------------
    #
    # The requester needs it too (otherwise they could not raise the request),
    # but it is checked on the approve call: a stale grant must not let a
    # request that was queued before a revocation through.
    ACTION_SCOPES = {
        'ban': 'users.write',
        'suspension': 'users.write',
        'payout': 'orders.write',
        'staff_role_grant': 'users',
        # Certifying a shop is the regulator's call, not an order or a user.
        'verification_decision': 'shops.certifications',
    }

    @property
    def is_open(self):
        return self.status == 'pending'

    @property
    def requires_scope(self):
        """The scope an approver must hold, or None for an unknown action."""
        return self.ACTION_SCOPES.get(self.action)


# ---------------------------------------------------------------------------
# The audit trail
# ---------------------------------------------------------------------------

class AdminActionLog(TimestampedModel):
    """One row per mutating staff action. Append-only; never updated in place.

    This is the table that makes ``AdminLayout``'s claim — "Actions here are
    recorded against your staff account" — true. Until it existed that line was
    a lie: a suspended user left no trace of who suspended them, and there was
    no way to answer "what happened to this order".

    Shape
    -----
    ``actor`` is a ``SET_NULL`` FK *and* ``actor_email`` is a snapshot string.
    The redundancy is the point: ``actor_email`` is written at call time, so
    deleting a staff account does not delete the evidence that it acted. Same
    reasoning as ``AccountActionRequest.requested_by_profile``.

    ``action`` is a dotted verb — ``users.suspend``, ``orders.status_change``,
    ``emails.send`` — not a FK. The verbs are declared by the app that performs
    the action, so ``admin_portal`` can add its own without this app knowing
    them. The first token is the domain; the second is the specific verb.

    ``target_type`` + ``target_id`` are a loose pair rather than a FK for the
    same reason: an audit row must outlive the object, and a deleted user must
    still be recallable. ``target_id`` is a ``CharField`` for the same reason —
    a UUID here, an int there, a string handle elsewhere.

    Privacy contract
    ----------------
    ``before`` / ``after`` are for *state deltas*: a role that changed, a
    status that moved, a field that was corrected. They are never for content.
    The same contract ``analytics.AnalyticsEvent`` documents applies and is
    enforced by :func:`apps.governance.services.record_admin_action`, which
    redacts by key name before writing:

    * no message bodies, post bodies or comment bodies
    * no credentials, passwords, tokens, refresh tokens or API keys
    * no TOTP/OTP secrets or one-time codes
    * no raw GPS coordinates

    The redaction is by *key name*, not by inspecting values, because a value
    cannot be recognised as a secret by looking at it. Pass summaries, not
    payloads. ``email`` is the one personal identifier allowed here — the whole
    point of an audit is answering "did staff email this person" — and it is
    deliberately absent from the denylist.
    """

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    actor = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='admin_actions',
    )
    # Snapshot, so the row survives the actor's account being deleted.
    actor_email = models.CharField(max_length=254, blank=True)
    action = models.CharField(max_length=80)
    target_type = models.CharField(max_length=50, blank=True)
    target_id = models.CharField(max_length=64, blank=True)
    summary = models.CharField(max_length=300)
    before = models.JSONField(null=True, blank=True, default=None)
    after = models.JSONField(null=True, blank=True, default=None)
    request_id = models.CharField(max_length=64, blank=True)
    ip_address = models.GenericIPAddressField(null=True, blank=True)
    user_agent = models.CharField(max_length=300, blank=True)

    class Meta:
        db_table = 'governance_admin_action_log'
        # Newest first: the list view is "what just happened", the timeline view
        # reverses this explicitly for chronological reading.
        ordering = ['-created_at']
        indexes = [
            # "everything we did to users this week" — the common question.
            models.Index(fields=['action', '-created_at']),
            # "everything that ever happened to this one object".
            models.Index(fields=['target_type', 'target_id']),
            # "everything one operator has done".
            models.Index(fields=['actor', '-created_at']),
        ]

    def __str__(self):
        return f'{self.action} by {self.actor_email or "system"} @ {self.created_at:%Y-%m-%d %H:%M}'


# ---------------------------------------------------------------------------
# Email delivery
# ---------------------------------------------------------------------------

class EmailLog(TimestampedModel):
    """One row per message this platform sends to a user, with its outcome.

    There was no delivery record anywhere before this: a send either arrived or
    vanished, and "did the platform ever email them?" had no answer. This is
    that answer, and it is deliberately *not* the message.

    ``body_preview`` is the first 500 characters of the rendered body, not the
    body. A log that stored whole messages would become the largest, longest-
    lived copy of everything the platform has ever said to a user — a private
    copy that outlives the user's account deletion, the retention policy and
    every deletion request. A preview is enough to answer "what did we tell
    them"; the full text is in the user's mailbox.

    ``status`` is the delivery lifecycle: ``queued`` when the row is written
    (which happens *before* the worker is handed the message), ``sent`` when
    SMTP accepted it, ``failed`` when the last retry gave up, ``skipped`` when
    a dedupe key suppressed a duplicate.
    """

    STATUS_CHOICES = [
        ('queued', 'Queued'),
        ('sent', 'Sent'),
        ('failed', 'Failed'),
        ('skipped', 'Skipped'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    recipient_user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='email_logs',
    )
    # Denormalised: the row must still say who it was *to* after the account is
    # gone, and the console has to search by address without a join.
    recipient_email = models.CharField(max_length=254)
    subject = models.CharField(max_length=300)
    body_preview = models.CharField(max_length=500, blank=True)
    template_key = models.CharField(max_length=80, blank=True)
    sent_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='emails_sent',
    )
    sent_by_email = models.CharField(max_length=254, blank=True)
    status = models.CharField(max_length=16, choices=STATUS_CHOICES, default='queued')
    error = models.TextField(blank=True)
    # Set by the caller when a duplicate send would be meaningless ("one reset
    # email per hour", "one receipt per order"). Blank means "no dedupe".
    dedupe_key = models.CharField(max_length=200, blank=True)
    related_object_type = models.CharField(max_length=50, blank=True)
    related_object_id = models.CharField(max_length=64, blank=True)

    class Meta:
        db_table = 'governance_email_log'
        ordering = ['-created_at']
        indexes = [
            # The console's "what is failing?" question.
            models.Index(fields=['status', '-created_at']),
            # "What have we sent this person?"
            models.Index(fields=['recipient_email', '-created_at']),
        ]

    def __str__(self):
        return f'{self.status} -> {self.recipient_email}'


class StaffInvitation(TimestampedModel):
    """An offer of staff access to an email address, before they have an account.

    Why this table exists
    --------------------
    ``StaffRole`` could never be the onboarding path. Its serializer refuses any
    role for a user who is not already ``is_staff`` ("Staff roles apply to staff
    accounts only"), and nothing in the codebase ever *set* ``is_staff``. So the
    only way to reach a usable staff account was to edit the database by hand --
    which is exactly what happened, and it left the one real staff account
    holding ``is_superuser`` with no ``StaffRole`` row at all. That is not
    onboarding, and it is not auditable.

    So the invitation is the act that grants ``is_staff``. It is deliberately a
    separate, expiring, revocable object rather than a flag on the user:

    * the offer is addressed to an *email*, and may exist before any account does;
    * it carries the role and scopes that were approved, so accepting does not
      re-decide anything;
    * it can be revoked or allowed to lapse, which is a meaningful outcome that
      "no row was created" cannot express;
    * accepting is idempotent-ish and auditable in a way a bare boolean is not.

    Separation of duties
    --------------------
    Creating an invitation is itself a privileged act, so it goes through the
    same two-person queue as any other grant: with ``requires_second`` (the
    default) nothing is emailed until a second approver settles it. The
    two-person requirement is satisfied *at invite time*, which is why accepting
    applies the role directly rather than raising a second approval -- otherwise
    the second approver would be the invitee.
    """

    STATUS_CHOICES = [
        ('pending', 'Pending'),
        ('accepted', 'Accepted'),
        ('revoked', 'Revoked'),
        ('expired', 'Expired'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    email = models.EmailField(max_length=254, db_index=True)
    role = models.CharField(max_length=32, choices=StaffRole.ROLE_CHOICES)
    scopes = models.JSONField(default=list, blank=True)
    notes = models.TextField(blank=True)

    # The accept secret. UUID rather than a short code so the link cannot be
    # guessed; it is emailed to the addressee and never rendered in staff lists.
    token = models.UUIDField(default=uuid4, unique=True, editable=False)
    status = models.CharField(max_length=12, choices=STATUS_CHOICES, default='pending')

    invited_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='staff_invitations_sent',
    )
    invited_by_email = models.CharField(max_length=254, blank=True)

    expires_at = models.DateTimeField()
    accepted_at = models.DateTimeField(null=True, blank=True)
    accepted_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='staff_invitations_accepted',
    )
    accepted_user_email = models.CharField(max_length=254, blank=True)

    requires_second = models.BooleanField(default=True)

    class Meta:
        db_table = 'governance_staff_invitation'
        ordering = ['-created_at']
        constraints = [
            # One live offer per address. Two pending invitations to the same
            # email means two staff can accept and the second one wins, which is
            # not a race anybody wants to lose.
            models.UniqueConstraint(
                fields=['email'],
                condition=models.Q(status='pending'),
                name='gov_staff_invite_one_pending_per_email',
            ),
        ]
        indexes = [
            models.Index(fields=['status', '-created_at']),
            models.Index(fields=['email', '-created_at']),
        ]

    def __str__(self):
        return f'{self.email} -> {self.role} ({self.status})'

    @property
    def is_live(self):
        """Pending *and* not past its expiry. The only state worth emailing."""
        from django.utils import timezone

        return self.status == 'pending' and self.expires_at > timezone.now()

    def mark_expired_if_stale(self):
        """Flip a lapsed pending row to ``expired``.

        Read-side rather than a scheduled job: the rows are few, and the only
        question anyone asks of them is "is this still good?", so answering it
        correctly at read time is enough. Idempotent.
        """
        from django.utils import timezone

        if self.status == 'pending' and self.expires_at <= timezone.now():
            self.status = 'expired'
            self.save(update_fields=['status', 'updated_at'])
            return True
        return False
