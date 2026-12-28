from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ('profiles', '0024_alter_profile_role_alter_profile_verification_status'),
    ]

    operations = [
        migrations.AddField(
            model_name='buddysearchprofile',
            name='show_distance',
            field=models.BooleanField(default=True),
        ),
    ]
