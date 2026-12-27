from uuid import uuid4

from django.db import models
from django.conf import settings

from common.models import TimestampedModel


class VerificationDocument(TimestampedModel):
    # Canonical document types accepted by the upload endpoint. Earlier
    # clients (Flutter's id_document / professional_license, web's
    # "certification") sent legacy names; normalize_document_type maps
    # them onto these before the value is validated.
    DOCUMENT_TYPES = [
        ('id_card', 'ID Card'),
        ('passport', 'Passport'),
        ('drivers_license', "Driver's License"),
        ('certificate', 'Certificate'),
        ('practitioner_id', 'Practitioner ID'),
        ('credential', 'Credential'),
        ('proof_of_address', 'Proof of Address'),
        ('selfie', 'Selfie'),
        ('other', 'Other'),
        ('professional_license', 'Professional License'),
        ('insurance', 'Insurance'),
        ('gym_business_registration', 'Gym Business Registration'),
        ('gym_proof_of_address', 'Gym Proof of Address'),
        ('gym_other', 'Gym Other'),
    ]

    #: Legacy wire names the upload endpoint and clients accept.
    DOCUMENT_TYPE_ALIASES = {
        'certification': 'certificate',
        'id_document': 'id_card',
    }

    STATUS_CHOICES = [
        ('pending', 'Pending'),
        ('approved', 'Approved'),
        ('rejected', 'Rejected'),
        ('expired', 'Expired'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    profile = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE,
        related_name='verification_documents',
    )
    document_type = models.CharField(max_length=25, choices=DOCUMENT_TYPES)
    file_url = models.URLField(blank=True)
    status = models.CharField(max_length=10, choices=STATUS_CHOICES, default='pending')
    rejection_reason = models.TextField(blank=True, max_length=500)
    reviewed_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.SET_NULL,
        null=True, blank=True, related_name='document_reviews',
    )
    reviewed_at = models.DateTimeField(null=True, blank=True)
    expires_at = models.DateTimeField(null=True, blank=True)
    purge_after = models.DateTimeField(
        null=True, blank=True,
        help_text='Operations deadline for deleting the underlying sensitive file.',
    )
    purged_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'verification_document'
        indexes = [
            models.Index(fields=['profile', 'document_type']),
            models.Index(fields=['status']),
            models.Index(fields=['purge_after', 'purged_at']),
        ]
        ordering = ['-created_at']

    def __str__(self):
        return f'{self.document_type} — {self.status}'


def normalize_document_type(value):
    """Map legacy document type names onto the canonical choices.

    Older clients sent 'certification' and 'id_document'; the canonical
    choices are 'certificate' and 'id_card'. Unknown values pass through
    unchanged so validation rejects them.
    """
    if not value:
        return value
    return VerificationDocument.DOCUMENT_TYPE_ALIASES.get(value, value)


def all_document_types():
    """Every canonical document type, as a set of keys."""
    return {choice[0] for choice in VerificationDocument.DOCUMENT_TYPES}


class VerificationDocumentAccess(TimestampedModel):
    """Audit every sensitive verification-document retrieval."""

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    document = models.ForeignKey(
        VerificationDocument, on_delete=models.CASCADE, related_name='access_events',
    )
    actor = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.SET_NULL,
        null=True, blank=True, related_name='verification_document_accesses',
    )
    purpose = models.CharField(max_length=120)
    request_id = models.CharField(max_length=64, blank=True)
    ip_address = models.GenericIPAddressField(null=True, blank=True)

    class Meta:
        db_table = 'verification_document_access'
        ordering = ['-created_at']


class VerificationSubmission(TimestampedModel):
    # The auditable vehicle for every claim of professional standing.
    #
    # The first five predate the category-application flow: `id` is identity,
    # `trainer`/`practitioner` are professional certifications, and `shop`/`gym`
    # are business verifications. The last three were missing while the platform
    # already had gym owners, shop owners and delivery partners as real
    # participants — they had no route to be verified at all, so they were
    # either unverified or, worse, self-declared.
    VERIFICATION_TYPES = [
        ('id', 'ID Verification'),
        ('trainer', 'Trainer Certification'),
        ('coach', 'Coach Certification'),
        ('practitioner', 'Health Practitioner'),
        ('therapist', 'Therapist Certification'),
        ('distributor', 'Product Distributor'),
        ('shop', 'Shop / Seller Verification'),
        ('gym', 'Gym Verification'),
        ('gym_owner', 'Gym Owner'),
        ('shop_owner', 'Shop Owner'),
        ('delivery_partner', 'Delivery Partner'),
    ]
    STATUS_CHOICES = [
        ('draft', 'Draft'),
        ('submitted', 'Submitted'),
        ('under_review', 'Under Review'),
        ('approved', 'Approved'),
        ('rejected', 'Rejected'),
        ('expired', 'Expired'),
    ]
    # Wizard steps — only used by the multistep 'id' flow.
    STEPS = [
        ('id_document', 'ID Document'),
        ('selfie_liveness', 'Selfie / Liveness Check'),
        ('face_match', 'Face Match'),
        ('review', 'Review & Submit'),
        ('done', 'Done'),
    ]
    FACE_MATCH_STATUSES = [
        ('pending', 'Pending'),
        ('auto_matched', 'Auto Matched'),
        ('manual_review', 'Manual Review'),
        ('failed', 'Failed'),
        ('skipped', 'Skipped'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid4, editable=False)
    profile = models.ForeignKey(
        'profiles.Profile', on_delete=models.CASCADE,
        related_name='verification_submissions',
    )
    # Gym verification links to a specific gym so approval can flip that
    # gym's verified flag (previously only the person's status changed).
    gym = models.ForeignKey(
        'gyms.Gym', on_delete=models.SET_NULL, null=True, blank=True,
        related_name='verification_submissions',
    )
    verification_type = models.CharField(max_length=20, choices=VERIFICATION_TYPES)
    status = models.CharField(max_length=12, choices=STATUS_CHOICES, default='draft')
    documents = models.ManyToManyField(VerificationDocument, related_name='submissions')
    notes = models.TextField(blank=True, max_length=1000)

    # ── Multistep wizard state (type='id') ────────────────────────────────
    current_step = models.CharField(max_length=20, choices=STEPS, blank=True)
    completed_steps = models.JSONField(default=list, blank=True)
    face_match_status = models.CharField(
        max_length=15, choices=FACE_MATCH_STATUSES, default='pending',
    )
    face_match_score = models.FloatField(
        null=True, blank=True, help_text='Similarity confidence from the face-match backend (0-100)',
    )
    reviewed_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.SET_NULL,
        null=True, blank=True, related_name='verification_reviews',
    )
    reviewed_at = models.DateTimeField(null=True, blank=True)
    submitted_at = models.DateTimeField(null=True, blank=True)

    # Credential + scope-of-practice fields (trainers / practitioners / shops).
    credential_title = models.CharField(max_length=120, blank=True)
    credential_issuer = models.CharField(max_length=200, blank=True)
    credential_id = models.CharField(max_length=120, blank=True)
    issued_date = models.DateField(null=True, blank=True)
    scope_of_practice = models.CharField(max_length=30, blank=True, choices=[
        ('general_fitness', 'General Fitness Coaching'),
        ('nutrition_wellness', 'General Wellness Nutrition'),
        ('meal_planning', 'Meal Planning (General Wellness)'),
        ('medical_nutrition', 'Medical Nutrition Therapy'),
        ('physical_therapy', 'Physiotherapy / Rehab'),
        ('clinical', 'Clinical Practice'),
    ])

    # ── Gym-endorsed fast track ───────────────────────────────────────────
    # A verified registered gym can endorse a trainer/practitioner it works
    # with. That puts the submission in the priority queue and lets the
    # reviewer accept the gym reference in place of part of the credential
    # pack. It never auto-approves: a human still decides.
    fast_track = models.BooleanField(default=False)
    endorsed_by_gym = models.ForeignKey(
        'gyms.Gym', on_delete=models.SET_NULL, null=True, blank=True,
        related_name='endorsed_submissions',
    )

    # ── Serving location (category applications) ────────────────────────
    # Where the applicant serves clients in person. On approval of a
    # trainer/coach/practitioner/therapist application these are copied onto
    # the applicant's TrainerProfile (see apps.verification.decisions).
    location_label = models.CharField(max_length=200, blank=True)
    latitude = models.DecimalField(max_digits=9, decimal_places=6, null=True, blank=True)
    longitude = models.DecimalField(max_digits=9, decimal_places=6, null=True, blank=True)
    serving_gym = models.ForeignKey(
        'gyms.Gym', on_delete=models.SET_NULL, null=True, blank=True,
        related_name='serving_applications',
    )
    serving_venue = models.ForeignKey(
        'gyms.VenueLocation', on_delete=models.SET_NULL, null=True, blank=True,
        related_name='serving_applications',
    )

    class Meta:
        db_table = 'verification_submission'
        indexes = [
            models.Index(fields=['profile', 'status']),
            models.Index(fields=['verification_type']),
            models.Index(fields=['-created_at']),
        ]
        ordering = ['-created_at']

    def __str__(self):
        return f'{self.verification_type} — {self.status}'
