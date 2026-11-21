from decimal import Decimal, InvalidOperation

from django.db import transaction
from django.db.models import Q
from django.shortcuts import get_object_or_404
from django.utils import timezone
from rest_framework import generics
from rest_framework.exceptions import ValidationError
from rest_framework.permissions import BasePermission, IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from accounts.signed import download_url
from events.models import Event
from events.permissions import IsApprovedAssociation
from notifications import services as notif
from .models import (ACTIVE_STATUSES, SEAT_STATUSES, Registration,
                     next_waitlist_position, waitlist_queryset)
from .serializers import EventRegistrationSerializer, RegistrationSerializer
from .utils import total_hours


class IsParticipant(BasePermission):
    def has_permission(self, request, view):
        u = request.user
        return bool(u and u.is_authenticated and u.role == "participant")


def ensure_event_open(event):
    """Refuse toute décision de l'association sur un événement annulé/terminé."""
    if event.status != Event.Status.PUBLISHED:
        raise ValidationError({"detail": "Cet événement est annulé."})
    if event.end <= timezone.now():
        raise ValidationError({"detail": "Cet événement est terminé."})


def own_registration_or_404(request, pk):
    """Inscription d'un événement appartenant à l'association connectée.

    404 si elle n'existe pas OU si l'événement n'est pas à l'association
    (on ne révèle pas l'existence).
    """
    return get_object_or_404(
        Registration.objects.select_related("event", "user"),
        pk=pk, event__association=request.user)


class RegisterView(APIView):
    """POST /api/events/<id>/register/ : s'inscrire (ou liste d'attente)."""
    permission_classes = [IsParticipant]

    @transaction.atomic
    def post(self, request, event_id):
        event = get_object_or_404(Event, pk=event_id)
        user = request.user

        if event.status != Event.Status.PUBLISHED:
            raise ValidationError({"detail": "Cet événement est annulé."})
        if event.start <= timezone.now():
            raise ValidationError(
                {"detail": "Cet événement a déjà commencé ou est terminé."})

        mine = Registration.objects.filter(event=event, user=user)
        if mine.filter(status=Registration.Status.REJECTED).exists():
            raise ValidationError(
                {"detail": "Votre demande pour cet événement a été refusée."})
        if mine.filter(status__in=ACTIVE_STATUSES).exists():
            raise ValidationError(
                {"detail": "Vous êtes déjà inscrit(e) à cet événement."})

        # Conflit d'horaires avec une autre inscription en cours
        overlap = (Registration.objects
                   .filter(user=user, status__in=ACTIVE_STATUSES,
                           event__status=Event.Status.PUBLISHED,
                           event__start__lt=event.end,
                           event__end__gt=event.start)
                   .exclude(event=event)
                   .exists())
        if overlap:
            raise ValidationError({
                "detail": "Vous êtes déjà inscrit(e) à un événement "
                          "dont l'horaire chevauche celui-ci."})

        taken = event.registrations.filter(status__in=SEAT_STATUSES).count()
        # Phase 3 : une place libérée est réservée à la liste d'attente.
        # Tant que quelqu'un attend, un nouvel arrivant ne passe pas devant.
        has_queue = waitlist_queryset(event).exists()

        if taken < event.capacity and not has_queue:
            status = (Registration.Status.CONFIRMED if event.auto_confirm
                      else Registration.Status.PENDING)
            position = 0
        else:
            status = Registration.Status.WAITLIST
            position = next_waitlist_position(event)

        reg = Registration.objects.create(
            event=event, user=user, status=status, waitlist_position=position)

        # Notifications : bénévole (confirmation / liste d'attente) et
        # association (nouvelle demande)
        name = user.get_full_name() or user.email
        if status == Registration.Status.CONFIRMED:
            notif.notify(
                user, notif.CONFIRMED, "Inscription confirmée",
                f"Votre inscription à « {event.title} » "
                f"({notif.fmt_dt(event.start)}) est confirmée.", event=event)
        elif status == Registration.Status.WAITLIST:
            notif.notify(
                user, notif.WAITLIST, "Liste d'attente",
                f"« {event.title} » est complet : vous êtes sur la liste "
                f"d'attente (n°{reg.waitlist_rank()}).",
                event=event, email=False)
        notif.notify(
            event.association, notif.NEW_REQUEST,
            "Nouvelle demande d'inscription",
            f"{name} s'est inscrit(e) à « {event.title} » "
            f"({reg.get_status_display().lower()}).", event=event)
        return Response(
            RegistrationSerializer(reg, context={"request": request}).data,
            status=201)


class CancelRegistrationView(APIView):
    """POST /api/registrations/<id>/cancel/ : se désinscrire."""
    permission_classes = [IsParticipant]

    @transaction.atomic
    def post(self, request, pk):
        reg = get_object_or_404(
            Registration.objects.select_related("event"),
            pk=pk, user=request.user)
        if reg.status not in ACTIVE_STATUSES:
            raise ValidationError(
                {"detail": "Cette inscription n'est plus active."})
        if reg.event.start <= timezone.now():
            raise ValidationError(
                {"detail": "Impossible de se désinscrire : l'événement a commencé."})
        had_seat = reg.status in SEAT_STATUSES
        reg.status = Registration.Status.CANCELLED
        reg.save(update_fields=["status", "updated_at"])

        name = request.user.get_full_name() or request.user.email
        notif.notify(
            reg.event.association, notif.UNREGISTERED, "Désinscription",
            f"{name} s'est désinscrit(e) de « {reg.event.title} ».",
            event=reg.event)
        if had_seat:
            # La place libérée est proposée à la liste d'attente
            notif.notify_waitlist_seat_free(reg.event)
        return Response(
            RegistrationSerializer(reg, context={"request": request}).data)


class MyRegistrationsView(generics.ListAPIView):
    """GET /api/registrations/mine/ : mes inscriptions (plus récentes d'abord)."""
    serializer_class = RegistrationSerializer
    permission_classes = [IsParticipant]

    def get_queryset(self):
        return (Registration.objects.filter(user=self.request.user)
                .select_related("event__association", "event__category")
                .order_by("-created_at"))


# ---------------------------------------------------------------------------
# Phase 2 : l'association traite les demandes d'inscription
# ---------------------------------------------------------------------------

class EventRegistrationsView(APIView):
    """GET /api/events/<id>/registrations/ : demandes reçues pour un événement.

    Réservé à l'association propriétaire de l'événement. Les inscriptions
    annulées par le bénévole ne sont pas listées. La liste d'attente est
    renvoyée dans son ordre de passage (phase 3).
    """
    permission_classes = [IsApprovedAssociation]

    def get(self, request, event_id):
        event = get_object_or_404(Event, pk=event_id, association=request.user)
        others = (event.registrations
                  .exclude(status__in=[Registration.Status.CANCELLED,
                                       Registration.Status.WAITLIST])
                  .select_related("user").order_by("created_at"))
        queue = waitlist_queryset(event).select_related("user")
        regs = list(others) + list(queue)
        return Response(EventRegistrationSerializer(regs, many=True).data)


class DecideRegistrationView(APIView):
    """Base : accepter ou refuser une demande « en attente »."""
    permission_classes = [IsApprovedAssociation]
    decision = None  # Registration.Status.CONFIRMED ou REJECTED

    @transaction.atomic
    def post(self, request, pk):
        reg = own_registration_or_404(request, pk)
        ensure_event_open(reg.event)
        if reg.status != Registration.Status.PENDING:
            raise ValidationError({
                "detail": "Cette demande n'est plus en attente de validation."})

        reg.status = self.decision
        if self.decision == Registration.Status.REJECTED:
            reason = request.data.get("reason", "")
            reg.decision_reason = str(reason or "").strip()[:255]
        reg.save(update_fields=["status", "decision_reason", "updated_at"])

        event = reg.event
        if self.decision == Registration.Status.CONFIRMED:
            notif.notify(
                reg.user, notif.CONFIRMED, "Inscription acceptée",
                f"L'association a accepté votre inscription à "
                f"« {event.title} » ({notif.fmt_dt(event.start)}).",
                event=event)
        else:
            extra = f" Motif : {reg.decision_reason}" if reg.decision_reason else ""
            notif.notify(
                reg.user, notif.REJECTED, "Inscription refusée",
                f"Votre demande pour « {event.title} » a été refusée."
                f"{extra}", event=event)
            # Le refus libère une place : proposée à la liste d'attente
            notif.notify_waitlist_seat_free(event)
        return Response(EventRegistrationSerializer(reg).data)


class AcceptRegistrationView(DecideRegistrationView):
    """POST /api/registrations/<id>/accept/

    Pas de contrôle de capacité : une demande « en attente » occupe déjà une
    place (SEAT_STATUSES), la confirmer ne change pas le nombre de places.
    """
    decision = Registration.Status.CONFIRMED


class RejectRegistrationView(DecideRegistrationView):
    """POST /api/registrations/<id>/reject/  {"reason": "..."} (facultatif)

    Le refus libère la place : elle est réservée à la liste d'attente.
    """
    decision = Registration.Status.REJECTED


# ---------------------------------------------------------------------------
# Phase 3 : l'association gère la liste d'attente
# ---------------------------------------------------------------------------

class PromoteRegistrationView(APIView):
    """POST /api/registrations/<id>/promote/ : liste d'attente -> inscrits.

    L'association choisit elle-même le bénévole à promouvoir (pas besoin de
    respecter l'ordre) ; la promotion est une décision manuelle, donc la
    demande devient directement « Confirmée ». Une place doit être libre.
    """
    permission_classes = [IsApprovedAssociation]

    @transaction.atomic
    def post(self, request, pk):
        reg = own_registration_or_404(request, pk)
        ensure_event_open(reg.event)
        if reg.status != Registration.Status.WAITLIST:
            raise ValidationError(
                {"detail": "Ce bénévole n'est pas sur la liste d'attente."})

        taken = reg.event.registrations.filter(
            status__in=SEAT_STATUSES).count()
        if taken >= reg.event.capacity:
            raise ValidationError({
                "detail": "Aucune place libre. Augmentez le nombre de places "
                          "de l'événement ou libérez une place d'abord."})

        reg.status = Registration.Status.CONFIRMED
        reg.waitlist_position = 0
        reg.decision_reason = ""
        reg.save(update_fields=["status", "waitlist_position",
                                "decision_reason", "updated_at"])
        notif.notify(
            reg.user, notif.PROMOTED, "Une place vous est attribuée",
            f"Bonne nouvelle : vous êtes confirmé(e) pour "
            f"« {reg.event.title} » ({notif.fmt_dt(reg.event.start)}).",
            event=reg.event)
        return Response(EventRegistrationSerializer(reg).data)


class MoveWaitlistView(APIView):
    """POST /api/registrations/<id>/move/  {"direction": "up" | "down"}

    Réorganise la liste d'attente : monte ou descend d'un rang.
    """
    permission_classes = [IsApprovedAssociation]

    @transaction.atomic
    def post(self, request, pk):
        reg = own_registration_or_404(request, pk)
        ensure_event_open(reg.event)
        if reg.status != Registration.Status.WAITLIST:
            raise ValidationError(
                {"detail": "Ce bénévole n'est pas sur la liste d'attente."})

        direction = request.data.get("direction")
        if direction not in ("up", "down"):
            raise ValidationError(
                {"detail": "Direction invalide (up ou down)."})

        queue = list(waitlist_queryset(reg.event))
        i = [r.id for r in queue].index(reg.id)
        j = i - 1 if direction == "up" else i + 1
        if 0 <= j < len(queue):
            queue[i], queue[j] = queue[j], queue[i]

        # On renumérote proprement 1..n (update() : pas de changement de
        # updated_at, la date de demande reste inchangée).
        for pos, r in enumerate(queue, start=1):
            if r.waitlist_position != pos:
                Registration.objects.filter(pk=r.pk).update(
                    waitlist_position=pos)

        reg.refresh_from_db()
        return Response(EventRegistrationSerializer(reg).data)


# ---------------------------------------------------------------------------
# Phase 4 : présences et heures de bénévolat
# ---------------------------------------------------------------------------

class AttendanceView(APIView):
    """POST /api/registrations/<id>/attendance/

    Corps : {"attendance": "present" | "absent" | "unknown",
             "hours": 2.5}   (hours facultatif ; par défaut = durée)

    Réservé à l'association propriétaire, pour un bénévole confirmé, à
    partir du début de l'événement. Les heures validées ne peuvent pas
    dépasser la durée de l'événement ; un absent n'a aucune heure.
    """
    permission_classes = [IsApprovedAssociation]

    @transaction.atomic
    def post(self, request, pk):
        reg = own_registration_or_404(request, pk)
        event = reg.event
        if event.status != Event.Status.PUBLISHED:
            raise ValidationError({"detail": "Cet événement est annulé."})
        if event.start > timezone.now():
            raise ValidationError({
                "detail": "La présence s'enregistre à partir du début "
                          "de l'événement."})
        if reg.status != Registration.Status.CONFIRMED:
            raise ValidationError({
                "detail": "Seuls les bénévoles confirmés peuvent être "
                          "marqués présents ou absents."})

        value = request.data.get("attendance")
        valid = [c for c, _ in Registration.Attendance.choices]
        if value not in valid:
            raise ValidationError(
                {"detail": "Valeur invalide (present, absent ou unknown)."})

        hours = Decimal(str(event.duration_hours))
        if value == Registration.Attendance.PRESENT:
            raw = request.data.get("hours")
            if raw not in (None, ""):
                try:
                    h = Decimal(str(raw)).quantize(Decimal("0.01"))
                except InvalidOperation:
                    raise ValidationError({"detail": "Nombre d'heures invalide."})
                if h <= 0 or h > hours:
                    raise ValidationError({
                        "detail": f"Les heures doivent être entre 0,01 "
                                  f"et {hours:g} (durée de l'événement)."})
                hours = h
            reg.validated_hours = hours
        else:
            reg.validated_hours = Decimal("0")

        reg.attendance = value
        reg.attendance_marked_at = (
            timezone.now() if value != Registration.Attendance.UNKNOWN
            else None)
        reg.save(update_fields=["attendance", "validated_hours",
                                "attendance_marked_at", "updated_at"])
        return Response(EventRegistrationSerializer(reg).data)


class MarkAllPresentView(APIView):
    """POST /api/events/<id>/attendance/present-all/

    Marque « présents » tous les confirmés dont la présence n'est pas
    encore renseignée (durée complète). Pratique pour gagner du temps.
    """
    permission_classes = [IsApprovedAssociation]

    @transaction.atomic
    def post(self, request, event_id):
        event = get_object_or_404(Event, pk=event_id, association=request.user)
        if event.status != Event.Status.PUBLISHED:
            raise ValidationError({"detail": "Cet événement est annulé."})
        if event.start > timezone.now():
            raise ValidationError({
                "detail": "La présence s'enregistre à partir du début "
                          "de l'événement."})
        updated = event.registrations.filter(
            status=Registration.Status.CONFIRMED,
            attendance=Registration.Attendance.UNKNOWN,
        ).update(attendance=Registration.Attendance.PRESENT,
                 validated_hours=Decimal(str(event.duration_hours)),
                 attendance_marked_at=timezone.now())
        return Response({"updated": updated})


class HistoryView(APIView):
    """GET /api/registrations/history/ : participations passées du bénévole.

    Total d'heures : seules les présences confirmées sont comptabilisées.
    """
    permission_classes = [IsParticipant]

    def get(self, request):
        now = timezone.now()
        regs = (Registration.objects
                .filter(user=request.user,
                        status=Registration.Status.CONFIRMED,
                        event__status=Event.Status.PUBLISHED)
                .filter(Q(event__end__lt=now)
                        | ~Q(attendance=Registration.Attendance.UNKNOWN))
                .select_related("event__association", "event__category")
                .order_by("-event__start"))
        attended = regs.filter(
            attendance=Registration.Attendance.PRESENT).count()
        return Response({
            "total_hours": total_hours(request.user),
            "attended_count": attended,
            "results": RegistrationSerializer(
                regs, many=True, context={"request": request}).data,
        })


class CertificateLinkView(APIView):
    """GET /api/registrations/<id>/certificate-link/ -> {"url": "..."}

    Lien signé (valable quelques minutes) vers l'attestation PDF.
    Accessible au bénévole concerné et à l'administrateur.
    """
    permission_classes = [IsAuthenticated]

    def get(self, request, pk):
        reg = get_object_or_404(
            Registration.objects.select_related("event", "user"), pk=pk)
        if request.user.role != "admin" and reg.user_id != request.user.id:
            return Response({"detail": "Accès refusé."}, status=403)
        if (reg.status != Registration.Status.CONFIRMED
                or reg.attendance != Registration.Attendance.PRESENT):
            raise ValidationError({
                "detail": "L'attestation est disponible uniquement pour une "
                          "participation confirmée par la présence."})
        return Response(
            {"url": download_url(request, {"k": "cert", "reg": reg.id})})
