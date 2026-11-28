# configure kes route de l'app et leur fichier 
from django.urls import path
from rest_framework_simplejwt.views import TokenRefreshView
from .views import (AssociationDetailView, AssociationListView,
                    ChangePasswordView, ContactView, ForgotPasswordView,
                    LoginView, MeView, PublicProfileView, RegisterView,
                    ResetPasswordView)

urlpatterns = [
    path("auth/register/", RegisterView.as_view()),
    path("auth/login/", LoginView.as_view()),
    path("auth/refresh/", TokenRefreshView.as_view()),
    path("auth/forgot-password/", ForgotPasswordView.as_view()),
    path("auth/reset-password/", ResetPasswordView.as_view()),
    path("users/me/", MeView.as_view()),
    path("users/me/password/", ChangePasswordView.as_view()),
    path("profiles/<int:pk>/", PublicProfileView.as_view()),
    path("associations/", AssociationListView.as_view()),
    path("associations/<int:pk>/", AssociationDetailView.as_view()),
    path("contact/", ContactView.as_view()),
]