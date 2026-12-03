from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [('countdowns', '0008_routine_auto_generated')]

    operations = [
        migrations.AddField(
            model_name='routine',
            name='visibility',
            field=models.CharField(
                choices=[('private', 'Private'), ('public', 'Public')],
                default='private',
                max_length=10,
            ),
        ),
    ]
