# Generated for accountability ping targets/replies

from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ('profiles', '0020_profile_auto_routines_enabled'),
    ]

    operations = [
        migrations.AddField(
            model_name='accountabilityping',
            name='target_type',
            field=models.CharField(
                blank=True,
                choices=[
                    ('routine', 'Routine'),
                    ('countdown', 'Countdown'),
                    ('activity', 'Activity'),
                    ('workout', 'Workout'),
                    ('programme', 'Programme'),
                    ('session', 'Session'),
                    ('general', 'General'),
                ],
                default='',
                max_length=20,
            ),
        ),
        migrations.AddField(
            model_name='accountabilityping',
            name='target_id',
            field=models.CharField(blank=True, default='', max_length=64),
        ),
        migrations.AddField(
            model_name='accountabilityping',
            name='scheduled_at',
            field=models.DateTimeField(blank=True, null=True),
        ),
        migrations.AddField(
            model_name='accountabilityping',
            name='reply_status',
            field=models.CharField(
                blank=True,
                choices=[
                    ('accepted', 'Accepted'),
                    ('declined', 'Declined'),
                    ('done', 'Done'),
                    ('later', 'Later'),
                ],
                default='',
                max_length=20,
            ),
        ),
        migrations.AddField(
            model_name='accountabilityping',
            name='reply_message',
            field=models.CharField(blank=True, default='', max_length=200),
        ),
        migrations.AddField(
            model_name='accountabilityping',
            name='responded_at',
            field=models.DateTimeField(blank=True, null=True),
        ),
    ]
