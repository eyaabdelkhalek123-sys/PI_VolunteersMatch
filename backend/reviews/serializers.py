from rest_framework import serializers

from .models import Review


class ReviewSerializer(serializers.ModelSerializer):
    author_id = serializers.IntegerField(read_only=True)
    author_name = serializers.CharField(
        source="author.public_name", read_only=True)
    author_role = serializers.CharField(source="author.role", read_only=True)
    target_id = serializers.IntegerField(read_only=True)
    target_name = serializers.CharField(
        source="target.public_name", read_only=True)
    event_id = serializers.IntegerField(read_only=True)
    event_title = serializers.CharField(source="event.title", read_only=True)

    class Meta:
        model = Review
        fields = ["id", "event_id", "event_title", "author_id", "author_name",
                  "author_role", "target_id", "target_name", "rating",
                  "comment", "reported", "created_at", "updated_at"]
