from django.urls import path
from . import views
from apps.feed.views import MuteAuthorView, UnmuteAuthorView

app_name = 'profiles'
urlpatterns = [
    path('me/', views.MyProfileView.as_view(), name='my_profile'),
    path('me/avatar/', views.AvatarUploadView.as_view(), name='avatar_upload'),
    path('me/cover/', views.CoverUploadView.as_view(), name='cover_upload'),
    path('me/pings/', views.MyPingsView.as_view(), name='my_pings'),
    # AccountabilityPing ids are BigAuto ints today; the uuid route keeps the
    # documented <uuid:ping_id> contract working alongside the int one.
    path('pings/<uuid:ping_id>/respond/', views.PingRespondView.as_view(), name='ping_respond_uuid'),
    path('pings/<int:ping_id>/respond/', views.PingRespondView.as_view(), name='ping_respond'),
    path('pings/<uuid:ping_id>/messages/', views.PingThreadMessagesView.as_view(), name='ping_messages_uuid'),
    path('pings/<int:ping_id>/messages/', views.PingThreadMessagesView.as_view(), name='ping_messages'),
    path('search/', views.ProfileSearchView.as_view(), name='search'),
    path('check-username/', views.CheckUsernameView.as_view(), name='check_username'),
    path('change-username/', views.ChangeUsernameView.as_view(), name='change_username'),
    path('onboarding/', views.OnboardingView.as_view(), name='onboarding'),
    path('blocked/', views.BlockedUsersView.as_view(), name='blocked_users'),
    path('interests/', views.InterestsListView.as_view(), name='interests'),
    path('pending-requests/', views.PendingBuddyRequestsView.as_view(), name='pending_requests'),
    path('buddies/search/', views.BuddySearchView.as_view(), name='buddy_search'),
    path('buddies/nearby/', views.NearbyBuddiesView.as_view(), name='buddies_nearby'),
    path('me/search-profile/', views.MySearchProfileView.as_view(), name='my_search_profile'),
    path('<str:username>/search-profile/', views.UserSearchProfileView.as_view(), name='user_search_profile'),

    # Meetups with a buddy, and how each of you rated them.
    path('buddies/meetups/', views.BuddyMeetupListCreateView.as_view(), name='buddy_meetups'),
    path('buddies/meetups/<uuid:meetup_id>/', views.BuddyMeetupDetailView.as_view(), name='buddy_meetup_detail'),
    path('buddies/meetups/<uuid:meetup_id>/status/', views.BuddyMeetupMarkMetView.as_view(), name='buddy_meetup_status'),
    path('buddies/meetups/<uuid:meetup_id>/rate/', views.BuddyMeetupRatingView.as_view(), name='buddy_meetup_rate'),

    path('presence/', views.PresenceStatusView.as_view(), name='presence'),
    path('recommendations/', views.ProfileRecommendationsView.as_view(), name='recommendations'),
    path('recommendations/feedback/', views.ProfileRecommendationFeedbackView.as_view(), name='recommendation_feedback'),
    path('discover/trending/', views.DiscoverTrendingView.as_view(), name='discover_trending'),
    path('<str:username>/', views.UserProfileView.as_view(), name='user_profile'),
    path('<str:username>/buddy/', views.SendBuddyRequestView.as_view(), name='buddy_request'),
    path('<str:username>/buddy/accept/', views.AcceptBuddyRequestView.as_view(), name='buddy_accept'),
    path('<str:username>/buddy/decline/', views.DeclineBuddyRequestView.as_view(), name='buddy_decline'),
    path('<str:username>/follow/', views.FollowUserView.as_view(), name='follow'),
    path('<str:username>/block/', views.BlockUserView.as_view(), name='block'),
    path('<str:username>/interest/', views.BuddyInterestView.as_view(), name='interest'),
    path('<str:username>/mute/', MuteAuthorView.as_view(), name='mute_author'),
    path('<str:username>/unmute/', UnmuteAuthorView.as_view(), name='unmute_author'),
    path('<str:username>/ping/', views.SendPingView.as_view(), name='ping'),
    path('<str:username>/buddies/', views.BuddiesListView.as_view(), name='buddies'),
    path('<str:username>/followers/', views.FollowersListView.as_view(), name='followers'),
    path('<str:username>/following/', views.FollowingListView.as_view(), name='following'),
    path('<str:username>/posts/', views.UserPostsView.as_view(), name='user_posts'),
    path('<str:username>/reposts/', views.UserRepostsView.as_view(), name='user_reposts'),
    path('<str:username>/shared/', views.UserSharedContentView.as_view(), name='user_shared'),
]
