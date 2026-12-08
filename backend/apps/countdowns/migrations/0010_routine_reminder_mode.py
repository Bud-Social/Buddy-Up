from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [('countdowns', '0009_routine_visibility')]

    operations = [
        migrations.AddField(
            model_name='routine',
            name='reminder_mode',
            field=models.CharField(
                choices=[('ping', 'Ping'), ('alarm', 'Alarm')],
                default='ping',
                max_length=10,
            ),
        ),
    ]
