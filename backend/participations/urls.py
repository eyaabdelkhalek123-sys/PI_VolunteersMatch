from django.urls import path
from .views import (AcceptRegistrationView, AttendanceView,
                    CancelRegistrationView, CertificateLinkView,
                    EventRegistrationsView, HistoryView, MarkAllPresentView,
                    MoveWaitlistView, MyRegistrationsView,
                    PromoteRegistrationView, RegisterView,
                    RejectRegistrationView)

urlpatterns = [
    # Bénévole
    path("events/<int:event_id>/register/", RegisterView.as_view()),
    path("registrations/mine/", MyRegistrationsView.as_view()),
    path("registrations/history/", HistoryView.as_view()),
    path("registrations/<int:pk>/cancel/", CancelRegistrationView.as_view()),
    # Association (phase 2)
    path("events/<int:event_id>/registrations/",
         EventRegistrationsView.as_view()),
    path("registrations/<int:pk>/accept/", AcceptRegistrationView.as_view()),
    path("registrations/<int:pk>/reject/", RejectRegistrationView.as_view()),
    # Association : liste d'attente (phase 3)
    path("registrations/<int:pk>/promote/", PromoteRegistrationView.as_view()),
    path("registrations/<int:pk>/move/", MoveWaitlistView.as_view()),
    # Association : présences et heures (phase 4)
    path("registrations/<int:pk>/attendance/", AttendanceView.as_view()),
    path("events/<int:event_id>/attendance/present-all/",
         MarkAllPresentView.as_view()),
    # Attestation PDF (phase 5) : lien signé
    path("registrations/<int:pk>/certificate-link/",
         CertificateLinkView.as_view()),
]
