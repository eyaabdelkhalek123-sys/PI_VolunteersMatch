from rest_framework import serializers

from events.serializers import EventSerializer
from .models import Registration


def _has_reviewed(author_id, target_id, event_id):
    from reviews.models import Review
    return Review.objects.filter(
        author_id=author_id, target_id=target_id, event_id=event_id).exists()


class RegistrationSerializer(serializers.ModelSerializer):
    """Vue du bénévole : son inscription + l'événement."""
    event = EventSerializer(read_only=True)
    status_label = serializers.CharField(
        source="get_status_display", read_only=True)
    waitlist_rank = serializers.SerializerMethodField()
    attendance_label = serializers.CharField(
        source="get_attendance_display", read_only=True)
    validated_hours = serializers.FloatField(read_only=True)
    has_reviewed = serializers.SerializerMethodField()

    class Meta:
        model = Registration
        fields = ["id", "event", "status", "status_label",
                  "decision_reason", "waitlist_rank", "attendance",
                  "attendance_label", "validated_hours", "has_reviewed",
                  "created_at"]

    def get_waitlist_rank(self, obj):
        return obj.waitlist_rank()

    def get_has_reviewed(self, obj):
        # Le bénévole a-t-il déjà noté l'association pour cet événement ?
        return _has_reviewed(obj.user_id, obj.event.association_id,
                             obj.event_id)


class EventRegistrationSerializer(serializers.ModelSerializer):
    """Vue de l'association : une demande d'inscription à son événement.

    Seules les infos utiles à la décision sont exposées (pas d'e-mail ni de
    téléphone, cf. cahier des charges : données sensibles masquées).
    """
    status_label = serializers.CharField(
        source="get_status_display", read_only=True)
    participant = serializers.SerializerMethodField()
    waitlist_rank = serializers.SerializerMethodField()
    attendance_label = serializers.CharField(
        source="get_attendance_display", read_only=True)
    validated_hours = serializers.FloatField(read_only=True)
    has_reviewed = serializers.SerializerMethodField()

    class Meta:
        model = Registration
        fields = ["id", "status", "status_label", "decision_reason",
                  "waitlist_rank", "attendance", "attendance_label",
                  "validated_hours", "has_reviewed", "created_at",
                  "participant"]

    def get_waitlist_rank(self, obj):
        return obj.waitlist_rank()

    def get_has_reviewed(self, obj):
        # L'association a-t-elle déjà noté ce bénévole pour cet événement ?
        return _has_reviewed(obj.event.association_id, obj.user_id,
                             obj.event_id)

    def get_participant(self, obj):
        u = obj.user
        return {
            "id": u.id,
            "name": u.get_full_name() or u.email.split("@")[0],
            "city": u.city,
            "skills": u.skills,
        }
