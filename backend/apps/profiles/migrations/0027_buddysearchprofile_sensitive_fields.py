from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ('profiles', '0026_expand_bio_lengths'),
    ]

    operations = [
        migrations.AddField(
            model_name='buddysearchprofile',
            name='dietary_preference',
            field=models.CharField(blank=True, max_length=120),
        ),
        migrations.AddField(
            model_name='buddysearchprofile',
            name='ethnicity',
            field=models.CharField(blank=True, max_length=120),
        ),
        migrations.AddField(
            model_name='buddysearchprofile',
            name='political_leaning',
            field=models.CharField(blank=True, max_length=120),
        ),
        migrations.AddField(
            model_name='buddysearchprofile',
            name='religion',
            field=models.CharField(blank=True, max_length=120),
        ),
        migrations.AddField(
            model_name='buddysearchprofile',
            name='show_age_range',
            field=models.BooleanField(default=True),
        ),
        migrations.AddField(
            model_name='buddysearchprofile',
            name='show_dietary_preference',
            field=models.BooleanField(default=True),
        ),
        migrations.AddField(
            model_name='buddysearchprofile',
            name='show_ethnicity',
            field=models.BooleanField(default=True),
        ),
        migrations.AddField(
            model_name='buddysearchprofile',
            name='show_political_leaning',
            field=models.BooleanField(default=True),
        ),
        migrations.AddField(
            model_name='buddysearchprofile',
            name='show_religion',
            field=models.BooleanField(default=True),
        ),
    ]
