from django.db import migrations, models
import django.db.models.deletion
import uuid


class Migration(migrations.Migration):
    dependencies = [
        ('countdowns', '0010_routine_reminder_mode'),
        ('profiles', '0001_initial'),
    ]

    operations = [
        migrations.CreateModel(
            name='RoutinePartner',
            fields=[
                ('id', models.UUIDField(default=uuid.uuid4, primary_key=True, serialize=False, editable=False)),
                ('created_at', models.DateTimeField(auto_now_add=True)),
                ('updated_at', models.DateTimeField(auto_now=True)),
                ('status', models.CharField(choices=[('pending', 'Pending'), ('accepted', 'Accepted'), ('declined', 'Declined')], default='pending', max_length=10)),
                ('notify_on_miss', models.BooleanField(default=True)),
                ('last_notified_for', models.DateField(blank=True, null=True)),
                ('joined_at', models.DateTimeField(blank=True, null=True)),
                ('partner', models.ForeignKey(on_delete=django.db.models.deletion.CASCADE, related_name='accountability_routines', to='profiles.profile')),
                ('routine', models.ForeignKey(on_delete=django.db.models.deletion.CASCADE, related_name='partners', to='countdowns.routine')),
            ],
            options={'db_table': 'countdowns_routine_partner'},
        ),
        migrations.AddConstraint(
            model_name='routinepartner',
            constraint=models.UniqueConstraint(fields=('routine', 'partner'), name='unique_routine_partner'),
        ),
        migrations.AddIndex(
            model_name='routinepartner',
            index=models.Index(fields=['partner', 'status'], name='countdowns_r_partner_i_1aa7d9_idx'),
        ),
    ]
