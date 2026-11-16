from django.conf import settings
from django.db import models


class Category(models.Model):
    name = models.CharField(max_length=80, unique=True)

    class Meta:
        ordering = ["name"]
        verbose_name_plural = "categories"

    def __str__(self):
        return self.name


class Event(models.Model):
    class Status(models.TextChoices):
        PUBLISHED = "published", "Publié"
        CANCELLED = "cancelled", "Annulé"

    association = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="events")
    category = models.ForeignKey(
        Category, on_delete=models.PROTECT, related_name="events")
    title = models.CharField(max_length=150)
    description = models.TextField(blank=True)
    location = models.CharField(max_length=255, blank=True)
    city = models.CharField(max_length=100)
    start = models.DateTimeField()
    end = models.DateTimeField()
    capacity = models.PositiveIntegerField(default=10)
    auto_confirm = models.BooleanField(default=True)
    status = models.CharField(
        max_length=20, choices=Status.choices, default=Status.PUBLISHED)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["start"]

    @property
    def duration_hours(self):
        return round((self.end - self.start).total_seconds() / 3600, 2)

    def __str__(self):
        return self.title