from django.conf import settings
from django.db import models
from django.db.models import Q

from events.models import Event

# Statuts qui occupent une place sur l'événement
SEAT_STATUSES = ["pending", "confirmed"]
# Statuts d'une inscription "en cours" (pas annulée, pas refusée)
ACTIVE_STATUSES = ["pending", "confirmed", "waitlist"]


class Registration(models.Model):
    class Status(models.TextChoices):
        PENDING = "pending", "En attente"
        CONFIRMED = "confirmed", "Confirmée"
        REJECTED = "rejected", "Refusée"
        WAITLIST = "waitlist", "Liste d'attente"
        CANCELLED = "cancelled", "Annulée"

    class Attendance(models.TextChoices):
        UNKNOWN = "unknown", "Non renseignée"
        PRESENT = "present", "Présent"
        ABSENT = "absent", "Absent"

    event = models.ForeignKey(
        Event, on_delete=models.CASCADE, related_name="registrations")
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE,
        related_name="registrations")
    status = models.CharField(
        max_length=20, choices=Status.choices, default=Status.PENDING)
    # Motif saisi par l'association lors d'un refus (facultatif)
    decision_reason = models.CharField(max_length=255, blank=True)
    # Rang dans la liste d'attente (1, 2, 3...). 0 = pas encore classé :
    # dans ce cas l'ordre d'arrivée (created_at) fait foi.
    waitlist_position = models.PositiveIntegerField(default=0)
    # Phase 4 : présence enregistrée par l'association après l'événement.
    # Seules les participations « present » comptent dans les heures.
    attendance = models.CharField(
        max_length=10, choices=Attendance.choices,
        default=Attendance.UNKNOWN)
    validated_hours = models.DecimalField(
        max_digits=5, decimal_places=2, default=0)
    attendance_marked_at = models.DateTimeField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["created_at"]
        constraints = [
            # Un bénévole ne peut avoir qu'une inscription "en cours"
            # par événement (il peut se réinscrire après une annulation).
            models.UniqueConstraint(
                fields=["event", "user"],
                condition=Q(status__in=ACTIVE_STATUSES),
                name="unique_active_registration",
            )
        ]

    def __str__(self):
        return f"{self.user} -> {self.event} ({self.status})"

    def waitlist_rank(self):
        """Position (1 = premier) dans la liste d'attente, sinon None."""
        if self.status != self.Status.WAITLIST:
            return None
        pos, created = self.waitlist_position, self.created_at
        ahead = Registration.objects.filter(
            event_id=self.event_id, status=self.Status.WAITLIST
        ).filter(
            Q(waitlist_position__lt=pos)
            | Q(waitlist_position=pos, created_at__lt=created)
            | Q(waitlist_position=pos, created_at=created, id__lt=self.id)
        ).count()
        return ahead + 1


def waitlist_queryset(event):
    """Liste d'attente d'un événement, dans l'ordre de passage."""
    return (Registration.objects
            .filter(event=event, status=Registration.Status.WAITLIST)
            .order_by("waitlist_position", "created_at", "id"))


def next_waitlist_position(event):
    """Position à donner à un nouvel arrivant en liste d'attente."""
    last = (Registration.objects
            .filter(event=event, status=Registration.Status.WAITLIST)
            .aggregate(m=models.Max("waitlist_position"))["m"] or 0)
    return last + 1