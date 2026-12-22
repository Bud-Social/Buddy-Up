from uuid import uuid4

from django.conf import settings
from django.db import models

from common.models import TimestampedModel


def default_permissions():
    """Fresh links start fully permissive; guardians tighten per family."""
    return {'allow_direct_messages': True, 'allow_spends': True}


class GuardianLink(TimestampedModel):
    """Parental co-owner <-> teen connection with per-family permissions."""

    STATUS_CHOICES = [
        ('pending', 'Pending'),
        ('active', 'Active'),
        ('revoked', 'Revoked'),
    ]

    guardian = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='guardian_links_sent',
    )
    teen = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='guardian_links_received',
    )
    status = models.CharField(max_length=10, choices=STATUS_CHOICES, default='pending')
    invite_email = models.EmailField()
    # sha256 hex of the one-time raw invite token; the raw token is never stored.
    invite_token_hash = models.CharField(max_length=64, blank=True, db_index=True)
    permissions = models.JSONField(default=default_permissions)
    accepted_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'guardians_guardian_link'
        constraints = [
            models.UniqueConstraint(
                fields=['guardian', 'teen'], name='guardians_guardian_teen_unique'
            ),
        ]
        indexes = [
            models.Index(fields=['status']),
            models.Index(fields=['teen']),
        ]

    def __str__(self):
        return f'{self.guardian} -> {self.teen} ({self.status})'


class GuardianVerification(TimestampedModel):
    """Evidence that a claimed guardian is who they say and is entitled to act.

    A GuardianLink makes two accounts family; this row is what stands behind
    that claim. Documents are stored URLs (the upload pipeline lives in the
    existing verification/media storage), reviewed by staff, and the decision
    is what may set ``User.guardian_verified`` -- never the teen's own accept.
    """

    STATUS_CHOICES = [
        ('pending', 'Pending review'),
        ('approved', 'Approved'),
        ('rejected', 'Rejected'),
    ]
    RELATIONSHIP_CHOICES = [
        ('parent', 'Parent'),
        ('legal_guardian', 'Legal guardian'),
        ('other', 'Other legal caregiver'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    link = models.OneToOneField(
        GuardianLink, on_delete=models.CASCADE, related_name='verification',
    )
    relationship = models.CharField(max_length=16, choices=RELATIONSHIP_CHOICES, default='parent')
    id_document_url = models.URLField()
    guardianship_document_url = models.URLField()
    status = models.CharField(max_length=10, choices=STATUS_CHOICES, default='pending')
    reviewer_notes = models.TextField(blank=True)
    rejection_reason = models.TextField(blank=True)
    reviewed_by = models.ForeignKey(
        'profiles.Profile', null=True, blank=True, on_delete=models.SET_NULL,
        related_name='guardian_verifications_reviewed',
    )
    reviewed_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'guardians_guardian_verification'
        indexes = [
            models.Index(fields=['status', '-created_at']),
        ]

    def __str__(self):
        return f'Guardian verification for {self.link_id} ({self.status})'
