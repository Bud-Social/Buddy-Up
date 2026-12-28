from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ('profiles', '0025_buddysearchprofile_show_distance'),
    ]

    operations = [
        migrations.AlterField(
            model_name='profile',
            name='bio',
            field=models.CharField(blank=True, max_length=500),
        ),
        migrations.AlterField(
            model_name='buddysearchprofile',
            name='bio',
            field=models.CharField(blank=True, max_length=500),
        ),
    ]
