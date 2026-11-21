from django.db.models import Avg, Count, Q, Sum
from django.http import HttpResponse
from django.shortcuts import get_object_or_404
from django.utils import timezone
from rest_framework.exceptions import ValidationError
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework.views import APIView

from accounts.models import User
from accounts.signed import download_url, read_token
from events.models import Category, Event
from events.permissions import IsAdminRole
from notifications import services as notif
from participations.certificates import build_certificate
from participations.models import Registration
from reviews.models import Review
from reviews.serializers import ReviewSerializer
from . import exports


# ---------------------------------------------------------------------------
# Validation des associations
# ---------------------------------------------------------------------------

def _asso_dict(u):
    if u.is_approved:
        state = "approved"
    elif u.rejection_reason:
        state = "rejected"
    else:
        state = "pending"
    return {
        "id": u.id, "name": u.organization_name or u.email,
        "email": u.email, "phone": u.phone, "city": u.city,
        "address": u.address, "registration_number": u.registration_number,
        "domains": u.domains, "description": u.description,
        "website": u.website,
        "contact": u.get_full_name(),
        "date_joined": u.date_joined, "state": state,
        "rejection_reason": u.rejection_reason, "is_active": u.is_active,
    }


class AssociationListView(APIView):
    """GET /api/admin/associations/?status=pending|rejected|approved|all"""
    permission_classes = [IsAdminRole]

    def get(self, request):
        status = request.query_params.get("status", "pending")
        qs = User.objects.filter(role=User.Role.ASSOCIATION)
        if status == "pending":
            qs = qs.filter(is_approved=False, rejection_reason="")
        elif status == "rejected":
            qs = qs.filter(is_approved=False).exclude(rejection_reason="")
        elif status == "approved":
            qs = qs.filter(is_approved=True)
        qs = qs.order_by("date_joined")
        return Response([_asso_dict(u) for u in qs])


class AssociationApproveView(APIView):
    """POST /api/admin/associations/<id>/approve/"""
    permission_classes = [IsAdminRole]

    def post(self, request, pk):
        u = get_object_or_404(User, pk=pk, role=User.Role.ASSOCIATION)
        u.is_approved = True
        u.rejection_reason = ""
        u.save(update_fields=["is_approved", "rejection_reason"])
        notif.notify(
            u, notif.ACCOUNT, "Votre association est approuvée",
            "Bonne nouvelle : votre compte association a été validé. "
            "Vous pouvez maintenant publier des événements.")
        return Response(_asso_dict(u))


class AssociationRejectView(APIView):
    """POST /api/admin/associations/<id>/reject/ {reason} (obligatoire)"""
    permission_classes = [IsAdminRole]

    def post(self, request, pk):
        u = get_object_or_404(User, pk=pk, role=User.Role.ASSOCIATION)
        reason = str(request.data.get("reason") or "").strip()[:255]
        if not reason:
            raise ValidationError({"detail": "Le motif du refus est obligatoire."})
        u.is_approved = False
        u.rejection_reason = reason
        u.save(update_fields=["is_approved", "rejection_reason"])
        notif.notify(
            u, notif.ACCOUNT, "Demande d'association refusée",
            f"Votre demande de compte association a été refusée. "
            f"Motif : {reason}")
        return Response(_asso_dict(u))


# ---------------------------------------------------------------------------
# Gestion des utilisateurs
# ---------------------------------------------------------------------------

def _user_dict(u):
    return {
        "id": u.id, "email": u.email, "first_name": u.first_name,
        "last_name": u.last_name, "name": u.public_name, "role": u.role,
        "city": u.city, "phone": u.phone,
        "organization_name": u.organization_name,
        "is_active": u.is_active, "is_approved": u.is_approved,
        "date_joined": u.date_joined,
    }


class UserListView(APIView):
    """GET /api/admin/users/?q=&role=&blocked=1"""
    permission_classes = [IsAdminRole]

    def get(self, request):
        p = request.query_params
        qs = User.objects.all()
        q = (p.get("q") or "").strip()
        if q:
            qs = qs.filter(
                Q(email__icontains=q) | Q(first_name__icontains=q)
                | Q(last_name__icontains=q)
                | Q(organization_name__icontains=q))
        if p.get("role") in ("participant", "association", "admin"):
            qs = qs.filter(role=p["role"])
        if p.get("blocked") in ("1", "true"):
            qs = qs.filter(is_active=False)
        return Response([_user_dict(u) for u in qs.order_by("-date_joined")[:200]])


class UserDetailView(APIView):
    """PATCH /api/admin/users/<id>/ (modifier) ; DELETE (supprimer)."""
    permission_classes = [IsAdminRole]
    EDITABLE = ["first_name", "last_name", "phone", "city",
                "organization_name"]

    def patch(self, request, pk):
        u = get_object_or_404(User, pk=pk)
        for f in self.EDITABLE:
            if f in request.data:
                setattr(u, f, str(request.data.get(f) or "").strip())
        u.save()
        return Response(_user_dict(u))

    def delete(self, request, pk):
        u = get_object_or_404(User, pk=pk)
        if u.id == request.user.id:
            raise ValidationError({"detail": "Vous ne pouvez pas supprimer votre propre compte."})
        u.delete()
        return Response(status=204)


class _BlockBase(APIView):
    permission_classes = [IsAdminRole]
    active = False

    def post(self, request, pk):
        u = get_object_or_404(User, pk=pk)
        if u.id == request.user.id:
            raise ValidationError({"detail": "Vous ne pouvez pas bloquer votre propre compte."})
        u.is_active = self.active
        u.save(update_fields=["is_active"])
        return Response(_user_dict(u))


class UserBlockView(_BlockBase):
    """POST /api/admin/users/<id>/block/ : le compte ne peut plus se connecter."""
    active = False


class UserUnblockView(_BlockBase):
    """POST /api/admin/users/<id>/unblock/"""
    active = True


# ---------------------------------------------------------------------------
# Modération des avis
# ---------------------------------------------------------------------------

class ReviewModerationListView(APIView):
    """GET /api/admin/reviews/?reported=1"""
    permission_classes = [IsAdminRole]

    def get(self, request):
        qs = Review.objects.select_related("author", "target", "event")
        if request.query_params.get("reported") in ("1", "true"):
            qs = qs.filter(reported=True)
        data = ReviewSerializer(qs[:200], many=True,
                                context={"request": request}).data
        # Le motif du signalement n'est visible que par l'administrateur
        reasons = {r.id: r.report_reason for r in qs[:200]}
        for d in data:
            d["report_reason"] = reasons.get(d["id"], "")
        return Response(data)


class ReviewModerationDetailView(APIView):
    """DELETE /api/admin/reviews/<id>/ : supprimer un avis abusif."""
    permission_classes = [IsAdminRole]

    def delete(self, request, pk):
        get_object_or_404(Review, pk=pk).delete()
        return Response(status=204)


class ReviewDismissView(APIView):
    """POST /api/admin/reviews/<id>/dismiss/ : garder l'avis, lever le signalement."""
    permission_classes = [IsAdminRole]

    def post(self, request, pk):
        r = get_object_or_404(Review, pk=pk)
        r.reported = False
        r.report_reason = ""
        r.save(update_fields=["reported", "report_reason", "updated_at"])
        return Response({"detail": "Signalement levé."})


# ---------------------------------------------------------------------------
# Tableau de bord
# ---------------------------------------------------------------------------

class StatsView(APIView):
    """GET /api/admin/stats/ : chiffres du tableau de bord.

    Taux de participation = présents / bénévoles confirmés dont
    l'événement a déjà commencé (les « attendus »).
    """
    permission_classes = [IsAdminRole]

    def get(self, request):
        now = timezone.now()
        R = Registration
        regs = R.objects.all()
        expected = regs.filter(status=R.Status.CONFIRMED,
                               event__status=Event.Status.PUBLISHED,
                               event__start__lte=now)
        present = expected.filter(attendance=R.Attendance.PRESENT).count()
        n_expected = expected.count()
        rate = round(present * 100 / n_expected, 1) if n_expected else None
        hours = regs.filter(status=R.Status.CONFIRMED,
                            attendance=R.Attendance.PRESENT
                            ).aggregate(t=Sum("validated_hours"))["t"] or 0
        rv = Review.objects.aggregate(avg=Avg("rating"), n=Count("id"))
        by_cat = (Category.objects
                  .annotate(n=Count("events"))
                  .order_by("-n", "name").values("name", "n"))
        assos = User.objects.filter(role=User.Role.ASSOCIATION)
        return Response({
            "participants": User.objects.filter(
                role=User.Role.PARTICIPANT).count(),
            "associations": assos.filter(is_approved=True).count(),
            "associations_pending": assos.filter(
                is_approved=False, rejection_reason="").count(),
            "events_total": Event.objects.count(),
            "events_upcoming": Event.objects.filter(
                status=Event.Status.PUBLISHED, end__gte=now).count(),
            "events_cancelled": Event.objects.filter(
                status=Event.Status.CANCELLED).count(),
            "registrations_total": regs.exclude(
                status=R.Status.CANCELLED).count(),
            "expected_total": n_expected,
            "present_total": present,
            "participation_rate": rate,
            "total_hours": float(hours),
            "reviews_total": rv["n"],
            "reviews_avg": round(float(rv["avg"]), 1) if rv["avg"] else None,
            "reviews_reported": Review.objects.filter(reported=True).count(),
            "events_by_category": [
                {"name": c["name"], "count": c["n"]} for c in by_cat],
        })


class SendRemindersView(APIView):
    """POST /api/admin/reminders/ : lance les rappels « la veille »
    (équivalent de `python manage.py send_reminders`)."""
    permission_classes = [IsAdminRole]

    def post(self, request):
        return Response({"sent": notif.send_event_reminders()})


# ---------------------------------------------------------------------------
# Exports et attestations
# ---------------------------------------------------------------------------

class ExportLinkView(APIView):
    """GET /api/admin/exports/<users|events|registrations>/?fmt=csv|xlsx
    -> {"url": "..."} (lien signé à ouvrir dans le navigateur)."""
    permission_classes = [IsAdminRole]

    def get(self, request, name):
        if name not in exports.LABELS:
            raise ValidationError({"detail": "Export inconnu."})
        fmt = request.query_params.get("fmt", "csv")
        if fmt not in ("csv", "xlsx"):
            raise ValidationError({"detail": "Format invalide (csv ou xlsx)."})
        return Response({"url": download_url(
            request, {"k": "export", "name": name, "fmt": fmt})})


class AttestationListView(APIView):
    """GET /api/admin/registrations/?q= : participations avec présence
    confirmée (pour générer les attestations)."""
    permission_classes = [IsAdminRole]

    def get(self, request):
        qs = (Registration.objects
              .filter(status=Registration.Status.CONFIRMED,
                      attendance=Registration.Attendance.PRESENT)
              .select_related("event__association", "user")
              .order_by("-event__start"))
        q = (request.query_params.get("q") or "").strip()
        if q:
            qs = qs.filter(
                Q(user__first_name__icontains=q) | Q(user__last_name__icontains=q)
                | Q(user__email__icontains=q) | Q(event__title__icontains=q))
        return Response([{
            "id": r.id, "participant": r.user.public_name,
            "event_title": r.event.title,
            "association": r.event.association.public_name,
            "event_start": r.event.start,
            "hours": float(r.validated_hours),
        } for r in qs[:100]])


class DownloadView(APIView):
    """GET /api/downloads/<jeton>/ : sert le fichier désigné par le lien
    signé (attestation PDF ou export). Le jeton fait office d'autorisation."""
    permission_classes = [AllowAny]
    authentication_classes = []

    def get(self, request, token):
        data = read_token(token)
        if not data:
            return HttpResponse("Lien invalide ou expiré.", status=403,
                                content_type="text/plain; charset=utf-8")
        if data.get("k") == "cert":
            reg = get_object_or_404(
                Registration.objects.select_related(
                    "event__association", "user"), pk=data.get("reg"))
            if reg.attendance != Registration.Attendance.PRESENT:
                return HttpResponse("Attestation indisponible.", status=404)
            resp = HttpResponse(build_certificate(reg),
                                content_type="application/pdf")
            resp["Content-Disposition"] = (
                f'attachment; filename="attestation_{reg.id}.pdf"')
            return resp
        if data.get("k") == "export":
            try:
                content, mime, filename = exports.build(
                    data.get("name"), data.get("fmt"))
            except KeyError:
                return HttpResponse("Export inconnu.", status=404)
            resp = HttpResponse(content, content_type=mime)
            resp["Content-Disposition"] = f'attachment; filename="{filename}"'
            return resp
        return HttpResponse("Lien invalide.", status=400)
