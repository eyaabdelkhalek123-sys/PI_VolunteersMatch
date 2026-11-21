"""Génération de l'attestation de bénévolat (PDF) avec fpdf2."""
from django.utils import timezone
from fpdf import FPDF

_MONTHS = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet",
           "août", "septembre", "octobre", "novembre", "décembre"]


def _t(value):
    """Les polices PDF de base ne gèrent que le latin-1 (accents français
    inclus). Les autres caractères sont remplacés par « ? »."""
    text = str(value).replace("\u2019", "'").replace("\u2013", "-")
    return text.encode("latin-1", "replace").decode("latin-1")


def _date(dt):
    d = timezone.localtime(dt)
    return f"{d.day} {_MONTHS[d.month - 1]} {d.year}"


def build_certificate(reg) -> bytes:
    """Attestation d'une participation (présence confirmée)."""
    event = reg.event
    asso = event.association
    user = reg.user
    person = user.get_full_name() or user.email
    hours = float(reg.validated_hours)

    pdf = FPDF(orientation="P", unit="mm", format="A4")
    pdf.set_auto_page_break(False)
    pdf.add_page()

    # Cadre
    pdf.set_draw_color(15, 118, 110)
    pdf.set_line_width(1.2)
    pdf.rect(10, 10, 190, 277)
    pdf.set_line_width(0.3)
    pdf.rect(14, 14, 182, 269)

    # En-tête
    pdf.set_y(30)
    pdf.set_text_color(15, 118, 110)
    pdf.set_font("Helvetica", "B", 14)
    pdf.cell(0, 8, "VolunteersMatch", align="C",
             new_x="LMARGIN", new_y="NEXT")
    pdf.set_text_color(15, 23, 42)
    pdf.set_font("Helvetica", "B", 26)
    pdf.ln(14)
    pdf.cell(0, 14, _t("ATTESTATION DE BÉNÉVOLAT"), align="C",
             new_x="LMARGIN", new_y="NEXT")
    pdf.set_draw_color(245, 158, 11)
    pdf.set_line_width(0.8)
    pdf.line(75, pdf.get_y() + 2, 135, pdf.get_y() + 2)

    # Corps
    pdf.ln(22)
    pdf.set_font("Helvetica", "", 13)
    pdf.set_x(25)
    pdf.multi_cell(160, 8, _t(
        f"L'association {asso.public_name} certifie que"),
        align="C", new_x="LMARGIN", new_y="NEXT")
    pdf.ln(6)
    pdf.set_font("Helvetica", "B", 22)
    pdf.set_text_color(15, 118, 110)
    pdf.set_x(25)
    pdf.multi_cell(160, 12, _t(person), align="C",
                   new_x="LMARGIN", new_y="NEXT")
    pdf.set_text_color(15, 23, 42)
    pdf.ln(6)
    pdf.set_font("Helvetica", "", 13)
    place = f"{event.location}, {event.city}" if event.location else event.city
    pdf.set_x(25)
    pdf.multi_cell(160, 8, _t(
        f"a participé en tant que bénévole à la mission "
        f"« {event.title} », organisée le {_date(event.start)} "
        f"à {place}."), align="C", new_x="LMARGIN", new_y="NEXT")
    pdf.ln(8)
    pdf.set_font("Helvetica", "B", 15)
    label = "heure" if hours <= 1 else "heures"
    pdf.set_x(25)
    pdf.multi_cell(160, 10, _t(
        f"Durée de bénévolat validée : {hours:g} {label}"),
        align="C", new_x="LMARGIN", new_y="NEXT")

    # Pied
    pdf.set_y(225)
    pdf.set_font("Helvetica", "", 11)
    pdf.set_x(25)
    pdf.cell(80, 7, _t(f"Fait le {_date(timezone.now())}"))
    pdf.cell(80, 7, _t("Signature de l'association"), align="R",
             new_x="LMARGIN", new_y="NEXT")
    pdf.set_y(262)
    pdf.set_font("Helvetica", "I", 9)
    pdf.set_text_color(100, 116, 139)
    pdf.cell(0, 6, _t(f"Référence : VM-{reg.id:06d}"), align="C",
             new_x="LMARGIN", new_y="NEXT")

    return bytes(pdf.output())
