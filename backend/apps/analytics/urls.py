from django.urls import path
from . import views

app_name = 'analytics'

urlpatterns = [
    path('summary/', views.AnalyticsSummaryView.as_view(), name='summary'),
    path('wrapped/', views.AnalyticsWrappedView.as_view(), name='wrapped'),
    path('today/', views.TodayDashboardView.as_view(), name='today'),
    path('highlights/', views.RecentActivityHighlightsView.as_view(), name='highlights'),
    path('activities/', views.ActivityRecordView.as_view(), name='activities'),
    path('activities/<uuid:pk>/', views.ActivityRecordView.as_view(), name='activity_detail'),
    path(
        'activities/<uuid:pk>/highlights/',
        views.ActivityHighlightListView.as_view(), name='activity_highlights',
    ),
    path(
        'activities/<uuid:pk>/highlights/<uuid:highlight_id>/',
        views.ActivityHighlightDetailView.as_view(), name='activity_highlight_detail',
    ),
    path('workouts/', views.WorkoutLogView.as_view(), name='workouts'),
    path('workouts/<uuid:pk>/', views.WorkoutLogView.as_view(), name='workout_detail'),
    path(
        'workouts/<uuid:pk>/highlights/',
        views.WorkoutHighlightListView.as_view(), name='workout_highlights',
    ),
    path(
        'workouts/<uuid:pk>/highlights/<uuid:highlight_id>/',
        views.WorkoutHighlightDetailView.as_view(), name='workout_highlight_detail',
    ),
    path('workout-types/', views.WorkoutTypeTaxonomyView.as_view(), name='workout_types'),
    path('body/read-weight/', views.BodyReadWeightView.as_view(), name='body_read_weight'),
    path('body/', views.BodyMetricView.as_view(), name='body'),
    path('body/<uuid:pk>/', views.BodyMetricView.as_view(), name='body_detail'),
    path('report/', views.AnalyticsReportView.as_view(), name='report'),
    path('report/download/', views.AnalyticsReportDownloadView.as_view(), name='report_download'),
    path('report/share/', views.AnalyticsReportShareView.as_view(), name='report_share'),
    path('<str:kind>/<uuid:obj_id>/share/', views.ActivityShareView.as_view(), name='activity_share'),
    path('share/prepare/', views.PrepareShareView.as_view(), name='share_prepare'),
    path('share/draft/<uuid:draft_id>/publish/', views.PublishDraftView.as_view(), name='share_publish'),
    path('caption/correct/', views.CaptionCorrectView.as_view(), name='caption_correct'),
    path('video/<uuid:post_id>/download/', views.VideoDownloadView.as_view(), name='video_download'),
    path('activity/detect/', views.ActivityDetectionView.as_view(), name='activity_detect'),
    path('events/', views.IngestEventsView.as_view(), name='events'),
]
