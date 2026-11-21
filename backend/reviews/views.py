from django.db import transaction
from django.shortcuts import get_object_or_404
from rest_framework.exceptions import PermissionDenied, ValidationError
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from accounts.models import User
from events.models import Event
from notifications import services as notif
from participations.models import Registration
from .models import Review
from .serializers import ReviewSerializer


def _present(event, user):
    """Le bénévole était-il présent (confirmé par l'association) ?"""
    return Registration.objects.filter(
        event=event, user=user, status=Registration.Status.CONFIRMED,
        attendance=Registration.Attendance.PRESENT).exists()


def _clean_rating(value):
    try:
        rating = int(value)
    except (TypeError, ValueError):
        raise ValidationError({"detail": "La note doit être entre 1 et 5."})
    if not 1 <= rating <= 5:
        raise ValidationError({"detail": "La note doit être entre 1 et 5."})
    return rating


class ReviewCreateView(APIView):
    """POST /api/reviews/ {event, target, rating, comment}

    - bénévole -> association : il faut avoir été présent à l'événement ;
    - association -> bénévole : le bénévole doit avoir été présent à
      un événement de l'association.
    Un seul avis par auteur, cible et événement.
    """
    permission_classes = [IsAuthenticated]

    @transaction.atomic
    def post(self, request):
        me = request.user
        if me.role not in (User.Role.PARTICIPANT, User.Role.ASSOCIATION):
            raise PermissionDenied("Votre rôle ne permet pas de laisser un avis.")
        event = get_object_or_404(Event, pk=request.data.get("event"))
        target = get_object_or_404(User, pk=request.data.get("target"))
        rating = _clean_rating(request.data.get("rating"))
        comment = str(request.data.get("comment") or "").strip()[:1000]

        if me.role == User.Role.PARTICIPANT:
            if target.id != event.association_id:
                raise ValidationError({"detail": "Cible invalide."})
            if not _present(event, me):
                raise ValidationError({
                    "detail": "Vous ne pouvez noter qu'une association "
                              "dont vous avez effectué une mission "
                              "(présence confirmée)."})
        else:
            if event.association_id != me.id:
                raise ValidationError({"detail": "Cet événement n'est pas le vôtre."})
            if target.role != User.Role.PARTICIPANT or not _present(event, target):
                raise ValidationError({
                    "detail": "Vous ne pouvez noter qu'un bénévole présent "
                              "à votre événement."})

        if Review.objects.filter(event=event, author=me, target=target).exists():
            raise ValidationError({
                "detail": "Vous avez déjà laissé un avis pour cet événement."})

        review = Review.objects.create(
            event=event, author=me, target=target,
            rating=rating, comment=comment)
        notif.notify(
            target, notif.REVIEW, "Nouvel avis reçu",
            f"{me.public_name} vous a noté(e) {rating}/5 "
            f"pour « {event.title} ».", event=event, email=False)
        return Response(
            ReviewSerializer(review, context={"request": request}).data,
            status=201)


class ReviewDetailView(APIView):
    """PATCH /api/reviews/<id>/ (modifier) ; DELETE (supprimer).
    Réservé à l'auteur de l'avis."""
    permission_classes = [IsAuthenticated]

    def _get(self, request, pk):
        return get_object_or_404(
            Review.objects.select_related("author", "target", "event"),
            pk=pk, author=request.user)

    def patch(self, request, pk):
        review = self._get(request, pk)
        if "rating" in request.data:
            review.rating = _clean_rating(request.data.get("rating"))
        if "comment" in request.data:
            review.comment = str(request.data.get("comment") or "").strip()[:1000]
        review.save()
        return Response(
            ReviewSerializer(review, context={"request": request}).data)

    def delete(self, request, pk):
        self._get(request, pk).delete()
        return Response(status=204)


class ReviewReportView(APIView):
    """POST /api/reviews/<id>/report/ {reason} : la personne notée signale
    un avis qu'elle juge abusif ; l'administrateur l'examinera."""
    permission_classes = [IsAuthenticated]

    def post(self, request, pk):
        review = get_object_or_404(Review, pk=pk, target=request.user)
        review.reported = True
        review.report_reason = str(
            request.data.get("reason") or "").strip()[:255]
        review.save(update_fields=["reported", "report_reason", "updated_at"])
        return Response(
            ReviewSerializer(review, context={"request": request}).data)


class GivenReviewsView(APIView):
    """GET /api/reviews/given/ : les avis que j'ai laissés."""
    permission_classes = [IsAuthenticated]

    def get(self, request):
        qs = (Review.objects.filter(author=request.user)
              .select_related("author", "target", "event"))
        return Response(
            ReviewSerializer(qs, many=True, context={"request": request}).data)


class PendingReviewsView(APIView):
    """GET /api/reviews/pending/ : ce que je peux encore noter.

    Bénévole : les associations dont j'ai effectué une mission.
    Association : les bénévoles présents à mes événements.
    """
    permission_classes = [IsAuthenticated]

    def get(self, request):
        me = request.user
        items = []
        if me.role == User.Role.PARTICIPANT:
            regs = (Registration.objects.filter(
                user=me, status=Registration.Status.CONFIRMED,
                attendance=Registration.Attendance.PRESENT)
                .select_related("event__association")
                .order_by("-event__start"))
            for r in regs:
                a = r.event.association
                if Review.objects.filter(
                        event=r.event, author=me, target=a).exists():
                    continue
                items.append({"event_id": r.event_id,
                              "event_title": r.event.title,
                              "event_start": r.event.start,
                              "target_id": a.id,
                              "target_name": a.public_name})
        elif me.role == User.Role.ASSOCIATION:
            regs = (Registration.objects.filter(
                event__association=me, status=Registration.Status.CONFIRMED,
                attendance=Registration.Attendance.PRESENT)
                .select_related("event", "user")
                .order_by("-event__start"))
            for r in regs:
                if Review.objects.filter(
                        event=r.event, author=me, target=r.user).exists():
                    continue
                items.append({"event_id": r.event_id,
                              "event_title": r.event.title,
                              "event_start": r.event.start,
                              "target_id": r.user_id,
                              "target_name": r.user.public_name})
        return Response(items)
