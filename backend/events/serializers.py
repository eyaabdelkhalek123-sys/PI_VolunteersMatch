from django.utils import timezone
from rest_framework import serializers
from .models import Category, Event


class CategorySerializer(serializers.ModelSerializer):
    class Meta:
        model = Category
        fields = ["id", "name"]


class EventSerializer(serializers.ModelSerializer):
    association_id = serializers.IntegerField(read_only=True)
    association_name = serializers.CharField(
        source="association.display_name", read_only=True)
    category_name = serializers.CharField(source="category.name", read_only=True)
    duration_hours = serializers.FloatField(read_only=True)
    registered_count = serializers.SerializerMethodField()
    places_left = serializers.SerializerMethodField()

    class Meta:
        model = Event
        fields = [
            "id", "title", "description", "location", "city", "start", "end",
            "capacity", "auto_confirm", "status", "category", "category_name",
            "association_id", "association_name", "duration_hours",
            "registered_count", "places_left",
        ]
        read_only_fields = ["status"]

    def get_registered_count(self, obj):
        return 0  # remplacé au Sprint 3 (inscriptions)

    def get_places_left(self, obj):
        return max(obj.capacity - self.get_registered_count(obj), 0)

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