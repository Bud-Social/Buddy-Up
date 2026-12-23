from django.urls import path

from . import views

app_name = 'guardians'
urlpatterns = [
    path('invite/', views.GuardianInviteView.as_view(), name='guardian_invite'),
    path('links/', views.GuardianLinksListView.as_view(), name='guardian_links'),
    path('links/<int:link_id>/accept/', views.GuardianLinkAcceptView.as_view(), name='guardian_link_accept'),
    path('links/<int:link_id>/permissions/', views.GuardianLinkPermissionsView.as_view(), name='guardian_link_permissions'),
    path('links/<int:link_id>/', views.GuardianLinkDeleteView.as_view(), name='guardian_link_delete'),
    path('links/<int:link_id>/verification/', views.GuardianVerificationView.as_view(),
         name='guardian_verification'),
    path('links/<int:link_id>/verification/documents/', views.GuardianVerificationDocumentView.as_view(),
         name='guardian_verification_documents'),
    path('verifications/<uuid:verification_id>/', views.GuardianVerificationReviewView.as_view(),
         name='guardian_verification_review'),
    path('dashboard/', views.GuardianDashboardView.as_view(), name='guardian_dashboard'),
    path('accept-invite/', views.GuardianAcceptInviteView.as_view(), name='guardian_accept_invite'),
]
