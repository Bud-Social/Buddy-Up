# Generated for countdown accountability partners

import uuid

import django.db.models.deletion
from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ('countdowns', '0013_rename_countdowns_r_partner_i_1aa7d9_idx_countdowns__partner_d71b40_idx'),
        ('profiles', '0020_profile_auto_routines_enabled'),
    ]

    operations = [
        migrations.AddField(
            model_name='usercountdown',
            name='seeking_partner',
            field=models.BooleanField(
                default=False,
                help_text='Owner is looking for an accountability partner; countdown can be joined directly.',
            ),
        ),
        migrations.CreateModel(
            name='CountdownPartner',
            fields=[
                ('created_at', models.DateTimeField(auto_now_add=True)),
                ('updated_at', models.DateTimeField(auto_now=True)),
                (
                    'id',
                    models.UUIDField(
                        default=uuid.uuid4, editable=False, primary_key=True, serialize=False,
                    ),
                ),
                (
                    'status',
                    models.CharField(
                        choices=[('pending', 'Pending'), ('accepted', 'Accepted'), ('declined', 'Declined')],
                        default='pending',
                        max_length=10,
                    ),
                ),
                ('notify_on_miss', models.BooleanField(default=True)),
                ('last_notified_for', models.DateField(blank=True, null=True)),
                ('joined_at', models.DateTimeField(blank=True, null=True)),
                (
                    'countdown',
                    models.ForeignKey(
                        on_delete=django.db.models.deletion.CASCADE,
                        related_name='partners',
                        to='countdowns.usercountdown',
                    ),
                ),
                (
                    'partner',
                    models.ForeignKey(
                        on_delete=django.db.models.deletion.CASCADE,
                        related_name='accountability_countdowns',
                        to='profiles.profile',
                    ),
                ),
            ],
            options={
                'db_table': 'countdowns_countdown_partner',
                'indexes': [
                    models.Index(fields=['partner', 'status'], name='countdowns_cp_partner_idx'),
                ],
                'constraints': [
                    models.UniqueConstraint(
                        fields=('countdown', 'partner'), name='unique_countdown_partner',
                    ),
                ],
            },
        ),
    ]
