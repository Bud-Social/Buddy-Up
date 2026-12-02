from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [
        ('lives', '0017_liversvp_reminder_sent'),
    ]

    operations = [
        migrations.AddField(
            model_name='buddylive',
            name='audience_note',
            field=models.CharField(
                blank=True,
                help_text='Optional prompt or short overlay shown to the live audience.',
                max_length=240,
            ),
        ),
    ]
