from django.conf import settings
from django.db import models


class Notification(models.Model):
    """Notification dans l'espace personnel (en plus de l'e-mail)."""
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE,
        related_name="notifications")
    kind = models.CharField(max_length=30)
    title = models.CharField(max_length=150)
    message = models.TextField()
    event = models.ForeignKey(
        "events.Event", on_delete=models.SET_NULL, null=True, blank=True,
        related_name="notifications")
    is_read = models.BooleanField(default=False)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-created_at", "-id"]

    def __str__(self):
        return f"{self.user} - {self.title}"
