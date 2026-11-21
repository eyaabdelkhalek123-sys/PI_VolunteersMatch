from django.db.models import ProtectedError, Q
from django.utils import timezone
from django.utils.dateparse import parse_date
from rest_framework import serializers, viewsets
from rest_framework.decorators import action
from rest_framework.permissions import AllowAny
from rest_framework.response import Response

from notifications import services as notif
from .models import Category, Event
from .permissions import IsAdminRole, IsApprovedAssociation
from .serializers import CategorySerializer, EventSerializer


class CategoryViewSet(viewsets.ModelViewSet):
    queryset = Category.objects.all()
    serializer_class = CategorySerializer

    def get_permissions(self):
        if self.action in ("list", "retrieve"):
            return [AllowAny()]
        return [IsAdminRole()]

    def destroy(self, request, *args, **kwargs):
        try:
            return super().destroy(request, *args, **kwargs)
        except ProtectedError:
            return Response(
                {"detail": "Cette catégorie est utilisée par des événements."},
                status=400)


class EventViewSet(viewsets.ModelViewSet):
    serializer_class = EventSerializer
    http_method_names = ["get", "post", "put", "patch", "head", "options"]

    def get_permissions(self):
        if self.action in ("list", "retrieve"):
            return [AllowAny()]
        return [IsApprovedAssociation()]

    def get_queryset(self):
        qs = Event.objects.select_related("association", "category")

        if self.action == "list":
            p = self.request.query_params
            qs = qs.filter(status=Event.Status.PUBLISHED,
                           end__gte=timezone.now())
            if p.get("search"):
                s = p["search"]
                qs = qs.filter(Q(title__icontains=s)
                               | Q(description__icontains=s)
                               | Q(location__icontains=s))
            if p.get("category", "").isdigit():
                qs = qs.filter(category_id=int(p["category"]))
            if p.get("association", "").isdigit():
                qs = qs.filter(association_id=int(p["association"]))
            if p.get("city"):
                qs = qs.filter(city__icontains=p["city"])
            try:
                d = parse_date(p.get("date", ""))
            except ValueError:
                d = None
            if d:
                qs = qs.filter(start__date__gte=d)
            return qs.order_by("start")

        if self.action in ("update", "partial_update", "cancel"):
            return qs.filter(association=self.request.user)
        return qs

    def perform_create(self, serializer):
        serializer.save(association=self.request.user)

    def perform_update(self, serializer):
        if serializer.instance.status == Event.Status.CANCELLED:
            raise serializers.ValidationError(
                {"detail": "Un événement annulé ne peut plus être modifié."})
        before = {f: getattr(serializer.instance, f)
                  for f in ("title", "start", "end", "location", "city",
                            "capacity")}
        event = serializer.save()
        labels = {"title": "titre", "start": "début", "end": "fin",
                  "location": "lieu", "city": "ville"}
        changed = [lab for f, lab in labels.items()
                   if before[f] != getattr(event, f)]
        if changed:
            notif.notify_event_changed(event, changed)
        if event.capacity > before["capacity"]:
            # Plus de places : le 1er de la liste d'attente est prévenu
            notif.notify_waitlist_seat_free(event)

    @action(detail=False, methods=["get"])
    def mine(self, request):
        """Historique : tous les événements de l'association connectée."""
        qs = (Event.objects.filter(association=request.user)
              .select_related("association", "category").order_by("-start"))
        return Response(self.get_serializer(qs, many=True).data)

    @action(detail=True, methods=["post"])
    def cancel(self, request, pk=None):
        event = self.get_object()
        if event.status != Event.Status.CANCELLED:
            event.status = Event.Status.CANCELLED
            event.save(update_fields=["status"])
            # Prévenir tous les inscrits (confirmés, en attente, liste d'attente)
            notif.notify_event_cancelled(event)
        return Response(self.get_serializer(event).data)