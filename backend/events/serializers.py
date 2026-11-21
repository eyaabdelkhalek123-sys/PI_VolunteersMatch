from django.utils import timezone
from rest_framework import serializers

from participations.models import SEAT_STATUSES, Registration
from .models import Category, Event


class CategorySerializer(serializers.ModelSerializer):
    class Meta:
        model = Category
        fields = ["id", "name"]


class EventSerializer(serializers.ModelSerializer):
    association_id = serializers.IntegerField(read_only=True)
    association_name = serializers.CharField(
        source="association.public_name", read_only=True)
    category_name = serializers.CharField(source="category.name", read_only=True)
    duration_hours = serializers.FloatField(read_only=True)
    registered_count = serializers.SerializerMethodField()
    places_left = serializers.SerializerMethodField()
    my_registration = serializers.SerializerMethodField()

    class Meta:
        model = Event
        fields = [
            "id", "title", "description", "location", "city", "start", "end",
            "capacity", "auto_confirm", "status", "category", "category_name",
            "association_id", "association_name", "duration_hours",
            "registered_count", "places_left", "my_registration",
        ]
        read_only_fields = ["status"]

    def get_registered_count(self, obj):
        # Places occupées = inscriptions en attente + confirmées
        return obj.registrations.filter(status__in=SEAT_STATUSES).count()

    def get_places_left(self, obj):
        # Une place libérée est réservée à la liste d'attente : on la
        # retire du nombre de places proposées aux nouveaux inscrits.
        waiting = obj.registrations.filter(
            status=Registration.Status.WAITLIST).count()
        return max(obj.capacity - self.get_registered_count(obj) - waiting, 0)

    def get_my_registration(self, obj):
        """Inscription de l'utilisateur connecté (None si aucune)."""
        request = self.context.get("request")
        user = getattr(request, "user", None)
        if not user or not user.is_authenticated:
            return None
        reg = (obj.registrations.filter(user=user)
               .exclude(status=Registration.Status.CANCELLED)
               .order_by("-created_at").first())
        if not reg:
            return None
        return {"id": reg.id, "status": reg.status,
                "decision_reason": reg.decision_reason,
                "waitlist_rank": reg.waitlist_rank(),
                "attendance": reg.attendance}

    def validate_capacity(self, value):
        if value < 1:
            raise serializers.ValidationError("Au moins 1 place.")
        return value

    def validate(self, attrs):
        start = attrs.get("start", getattr(self.instance, "start", None))
        end = attrs.get("end", getattr(self.instance, "end", None))
        if start and end and end <= start:
            raise serializers.ValidationError(
                {"end": "La fin doit être après le début."})
        if not self.instance and start and start < timezone.now():
            raise serializers.ValidationError(
                {"start": "La date de début doit être dans le futur."})
        return attrs