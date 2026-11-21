from django.shortcuts import get_object_or_404
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from .models import Notification
from .serializers import NotificationSerializer


class NotificationListView(APIView):
    """GET /api/notifications/ : les 100 dernières + nombre de non lues."""
    permission_classes = [IsAuthenticated]

    def get(self, request):
        qs = Notification.objects.filter(user=request.user)
        return Response({
            "unread": qs.filter(is_read=False).count(),
            "results": NotificationSerializer(qs[:100], many=True).data,
        })


class UnreadCountView(APIView):
    """GET /api/notifications/unread-count/ (pastille de la cloche)."""
    permission_classes = [IsAuthenticated]

    def get(self, request):
        n = Notification.objects.filter(
            user=request.user, is_read=False).count()
        return Response({"unread": n})


class MarkReadView(APIView):
    """POST /api/notifications/<id>/read/"""
    permission_classes = [IsAuthenticated]

    def post(self, request, pk):
        n = get_object_or_404(Notification, pk=pk, user=request.user)
        if not n.is_read:
            n.is_read = True
            n.save(update_fields=["is_read"])
        return Response(NotificationSerializer(n).data)


class MarkAllReadView(APIView):
    """POST /api/notifications/read-all/"""
    permission_classes = [IsAuthenticated]

    def post(self, request):
        updated = Notification.objects.filter(
            user=request.user, is_read=False).update(is_read=True)
        return Response({"updated": updated})
