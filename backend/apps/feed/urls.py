from django.urls import path
from . import views

app_name = 'feed'
urlpatterns = [
    path('', views.FeedView.as_view(), name='feed'),
    path('create/', views.CreatePostView.as_view(), name='create_post'),
    path('saved/', views.SavedPostsView.as_view(), name='saved_posts'),
    path('creator/insights/', views.CreatorInsightsView.as_view(), name='creator_insights'),
    path('<uuid:post_id>/', views.PostDetailView.as_view(), name='post_detail'),
    path('<uuid:post_id>/comments/', views.CommentsView.as_view(), name='comments'),
    # Comment PK is an int AutoField (no explicit id field on the model),
    # so the converter must be int — uuid here never matched real ids.
    path('<uuid:post_id>/comments/<int:comment_id>/', views.CommentDetailView.as_view(), name='comment_detail'),
    # Thread replies. The Flutter client has always called this path; it was
    # never registered, so expanding a thread 404'd.
    path('<uuid:post_id>/comments/<int:comment_id>/replies/', views.CommentRepliesView.as_view(), name='comment_replies'),
    path('<uuid:post_id>/comments/<int:comment_id>/react/', views.CommentReactionView.as_view(), name='comment_react'),
    path('<uuid:post_id>/comments/<str:comment_id>/report/', views.CommentReportView.as_view(), name='comment_report'),
    # Web client shape: /feed/posts/<post_id>/comments/<comment_id>/report/
    path('posts/<uuid:post_id>/comments/<str:comment_id>/report/', views.CommentReportView.as_view(), name='comment_report_posts'),
    path('<uuid:post_id>/react/', views.ReactionView.as_view(), name='react'),
    path('<uuid:post_id>/repost/', views.RepostView.as_view(), name='repost'),
    path('<uuid:post_id>/save/', views.SaveView.as_view(), name='save'),
    path('<uuid:post_id>/share/', views.PostShareView.as_view(), name='share'),
    path('<uuid:post_id>/shares/', views.PostSharesListView.as_view(), name='share_list'),
    path('<uuid:post_id>/hide/', views.PostHideView.as_view(), name='hide'),
    # Bud Press "Don't suggest this creator". Canonical paths are
    # /api/v1/profiles/<username>/mute|unmute/ — remount these two views in
    # apps/profiles/urls.py (2-line follow-up, outside this workstream's
    # owned files). Until then they are served under this feed namespace
    # with identical trailing shapes.
    path('<str:username>/mute/', views.MuteAuthorView.as_view(), name='mute_author'),
    path('<str:username>/unmute/', views.UnmuteAuthorView.as_view(), name='unmute_author'),
    path('<uuid:post_id>/view/', views.PostViewRecordView.as_view(), name='record_view'),
    path('<uuid:post_id>/pin/', views.PostPinView.as_view(), name='pin'),
    path('<uuid:post_id>/poll/vote/', views.PollVoteView.as_view(), name='poll_vote'),
    path('drafts/', views.DraftListCreateView.as_view(), name='draft_list_create'),
    path('drafts/<uuid:draft_id>/', views.DraftDetailView.as_view(), name='draft_detail'),
    path('workout/analyze/', views.WorkoutAnalysisView.as_view(), name='workout_analyze'),
    path('health-insights/', views.HealthInsightsView.as_view(), name='health_insights'),
    path('workout-form/', views.WorkoutFormAnalysisView.as_view(), name='workout_form'),
    path('studio/transcribe/', views.StudioTranscribeView.as_view(), name='studio_transcribe'),
    path('studio/captions/<str:item_id>/', views.StudioCaptionsView.as_view(), name='studio_captions'),
    path('comments/media/', views.CommentMediaUploadView.as_view(), name='comment_media_upload'),
    path('comments/sticker-from-video/', views.StickerFromVideoView.as_view(), name='comment_sticker_from_video'),
    path('comments/gif-search/', views.GifSearchView.as_view(), name='comment_gif_search'),
    path('trending-hashtags/', views.TrendingHashtagsView.as_view(), name='trending_hashtags'),
    path('location-consent/', views.UserLocationConsentView.as_view(), name='location_consent'),
    path('<uuid:post_id>/download/', views.PostDownloadView.as_view(), name='download'),
    path('<uuid:post_id>/video-card/', views.PostVideoCardView.as_view(), name='video_card'),
    path('<uuid:post_id>/video-card/<str:job_id>/', views.PostVideoCardStatusView.as_view(), name='video_card_status'),
]
