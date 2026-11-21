"""Exports CSV / Excel pour l'administrateur."""
import csv
import io

from django.utils import timezone
from openpyxl import Workbook

from accounts.models import User
from events.models import Event
from participations.models import Registration

LABELS = {
    "users": "utilisateurs",
    "events": "evenements",
    "registrations": "inscriptions",
}


def _dt(value):
    return timezone.localtime(value).strftime("%Y-%m-%d %H:%M") if value else ""


def table(name):
    """Renvoie (en-têtes, lignes) pour l'export demandé."""
    if name == "users":
        head = ["ID", "E-mail", "Prénom", "Nom", "Rôle", "Association",
                "Ville", "Téléphone", "Actif", "Approuvé", "Inscrit le"]
        rows = [[u.id, u.email, u.first_name, u.last_name, u.role,
                 u.organization_name, u.city, u.phone,
                 "oui" if u.is_active else "non",
                 "oui" if u.is_approved else "non", _dt(u.date_joined)]
                for u in User.objects.order_by("id")]
    elif name == "events":
        head = ["ID", "Titre", "Association", "Catégorie", "Ville", "Début",
                "Fin", "Durée (h)", "Places", "Inscrits (en attente + "
                "confirmés)", "Statut"]
        rows = []
        for e in Event.objects.select_related(
                "association", "category").order_by("-start"):
            taken = e.registrations.filter(
                status__in=["pending", "confirmed"]).count()
            rows.append([e.id, e.title, e.association.public_name,
                         e.category.name, e.city, _dt(e.start), _dt(e.end),
                         e.duration_hours, e.capacity, taken, e.status])
    elif name == "registrations":
        head = ["ID", "Événement", "Association", "Bénévole", "E-mail",
                "Statut", "Présence", "Heures validées", "Inscrit le"]
        rows = [[r.id, r.event.title, r.event.association.public_name,
                 r.user.get_full_name(), r.user.email, r.status,
                 r.attendance, float(r.validated_hours), _dt(r.created_at)]
                for r in Registration.objects.select_related(
                    "event__association", "user").order_by("-created_at")]
    else:
        raise KeyError(name)
    return head, rows


def build(name, fmt):
    """Renvoie (octets, type MIME, nom de fichier)."""
    head, rows = table(name)
    stamp = timezone.localtime().strftime("%Y%m%d")
    base = f"{LABELS[name]}_{stamp}"
    if fmt == "xlsx":
        wb = Workbook()
        ws = wb.active
        ws.title = LABELS[name].capitalize()
        ws.append(head)
        for r in rows:
            ws.append(r)
        for col in ws.columns:
            width = max(len(str(c.value or "")) for c in col) + 2
            ws.column_dimensions[col[0].column_letter].width = min(width, 45)
        buf = io.BytesIO()
        wb.save(buf)
        return (buf.getvalue(),
                "application/vnd.openxmlformats-officedocument."
                "spreadsheetml.sheet", f"{base}.xlsx")
    # CSV (séparateur « ; » et BOM UTF-8 pour s'ouvrir correctement
    # dans Excel en français)
    out = io.StringIO()
    w = csv.writer(out, delimiter=";")
    w.writerow(head)
    w.writerows(rows)
    return (("\ufeff" + out.getvalue()).encode("utf-8"),
            "text/csv; charset=utf-8", f"{base}.csv")
