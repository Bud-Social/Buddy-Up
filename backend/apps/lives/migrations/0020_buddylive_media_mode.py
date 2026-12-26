from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [
        ('lives', '0019_buddylive_watermark_status_and_more'),
    ]

    operations = [
        migrations.AddField(
            model_name='buddylive',
            name='media_mode',
            field=models.CharField(
                choices=[
                    ('audio_only', 'Audio only'),
                    ('host_video', 'Host video; audience listens or requests to speak'),
                    ('speaker_stage', 'Host video; approved speakers may use audio or video'),
                    ('everyone_av', 'Video and audio available to everyone'),
                ],
                default='host_video',
                max_length=20,
            ),
        ),
        migrations.AddField(
            model_name='liveattendee',
            name='is_removed',
            field=models.BooleanField(default=False),
        ),
    ]
