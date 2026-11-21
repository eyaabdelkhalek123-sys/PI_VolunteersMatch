from django.urls import path
from .views import (GivenReviewsView, PendingReviewsView, ReviewCreateView,
                    ReviewDetailView, ReviewReportView)

urlpatterns = [
    path("reviews/", ReviewCreateView.as_view()),
    path("reviews/pending/", PendingReviewsView.as_view()),
    path("reviews/given/", GivenReviewsView.as_view()),
    path("reviews/<int:pk>/", ReviewDetailView.as_view()),
    path("reviews/<int:pk>/report/", ReviewReportView.as_view()),
]
