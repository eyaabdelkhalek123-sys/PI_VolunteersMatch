from rest_framework import serializers
from .models import Notification


class NotificationSerializer(serializers.ModelSerializer):
    event_id = serializers.IntegerField(read_only=True)

    class Meta:
        model = Notification
        fields = ["id", "kind", "title", "message", "event_id",
                  "is_read", "created_at"]
