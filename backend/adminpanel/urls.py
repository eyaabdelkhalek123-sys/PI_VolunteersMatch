from django.urls import path
from . import views as v

urlpatterns = [
    # Associations à valider
    path("admin/associations/", v.AssociationListView.as_view()),
    path("admin/associations/<int:pk>/approve/",
         v.AssociationApproveView.as_view()),
    path("admin/associations/<int:pk>/reject/",
         v.AssociationRejectView.as_view()),
    # Utilisateurs
    path("admin/users/", v.UserListView.as_view()),
    path("admin/users/<int:pk>/", v.UserDetailView.as_view()),
    path("admin/users/<int:pk>/block/", v.UserBlockView.as_view()),
    path("admin/users/<int:pk>/unblock/", v.UserUnblockView.as_view()),
    # Modération des avis
    path("admin/reviews/", v.ReviewModerationListView.as_view()),
    path("admin/reviews/<int:pk>/", v.ReviewModerationDetailView.as_view()),
    path("admin/reviews/<int:pk>/dismiss/", v.ReviewDismissView.as_view()),
    # Tableau de bord, rappels, exports, attestations
    path("admin/stats/", v.StatsView.as_view()),
    path("admin/reminders/", v.SendRemindersView.as_view()),
    path("admin/exports/<str:name>/", v.ExportLinkView.as_view()),
    path("admin/registrations/", v.AttestationListView.as_view()),
    path("downloads/<str:token>/", v.DownloadView.as_view()),
]
