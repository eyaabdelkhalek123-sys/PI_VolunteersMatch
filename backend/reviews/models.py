from django.conf import settings
from django.core.validators import MaxValueValidator, MinValueValidator
from django.db import models


class Review(models.Model):
    """Avis dans les deux sens (bénévole <-> association) après un événement.

    Conditions (vérifiées dans les vues) : participation confirmée par la
    présence, et un seul avis par auteur, par cible et par événement.
    """
    event = models.ForeignKey(
        "events.Event", on_delete=models.CASCADE, related_name="reviews")
    author = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE,
        related_name="reviews_given")
    target = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE,
        related_name="reviews_received")
    rating = models.PositiveSmallIntegerField(
        validators=[MinValueValidator(1), MaxValueValidator(5)])
    comment = models.TextField(blank=True)
    # Signalement par la personne notée -> examiné par l'administrateur
    reported = models.BooleanField(default=False)
    report_reason = models.CharField(max_length=255, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["-created_at"]
        constraints = [
            models.UniqueConstraint(
                fields=["event", "author", "target"],
                name="unique_review_per_event"),
        ]

    def __str__(self):
        return f"{self.author} -> {self.target} : {self.rating}/5"
