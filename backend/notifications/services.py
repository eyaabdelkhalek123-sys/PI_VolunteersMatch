"""Envoi des notifications (dans l'application + e-mail).

Toutes les fonctions sont tolérantes : une erreur d'e-mail ne doit jamais
faire échouer l'action de l'utilisateur.
"""
from datetime import timedelta

from django.core.mail import send_mail
from django.utils import timezone

from .models import Notification

# Types de notifications
CONFIRMED = "confirmed"            # inscription confirmée / acceptée
REJECTED = "rejected"              # inscription refusée
PROMOTED = "promoted"              # promu depuis la liste d'attente
WAITLIST = "waitlist"              # placé en liste d'attente
SEAT_FREE = "seat_free"            # place libérée (liste d'attente)
REMINDER = "reminder"              # rappel la veille
EVENT_CHANGED = "event_changed"    # événement modifié
EVENT_CANCELLED = "event_cancelled"
NEW_REQUEST = "new_request"        # côté association
UNREGISTERED = "unregistered"      # côté association
ACCOUNT = "account"                # décision sur un compte association
REVIEW = "review"                  # nouvel avis reçu

ACTIVE = ["pending", "confirmed", "waitlist"]


def fmt_dt(dt):
    d = timezone.localtime(dt)
    return d.strftime("%d/%m/%Y à %Hh%M")


def notify(user, kind, title, message, event=None, email=True):
    """Crée la notification et envoie l'e-mail. Renvoie la notification."""
    if user is None or not user.is_active:
        return None
    n = Notification.objects.create(
        user=user, kind=kind, title=title, message=message, event=event)
    if email and user.email:
        try:
            send_mail(title, message, None, [user.email], fail_silently=True)
        except Exception:  # pragma: no cover - on ne bloque jamais l'action
            pass
    return n


def _registrants(event, statuses=ACTIVE):
    from participations.models import Registration
    regs = (Registration.objects.filter(event=event, status__in=statuses)
            .select_related("user"))
    return [r.user for r in regs]


def notify_event_cancelled(event):
    for u in _registrants(event):
        notify(u, EVENT_CANCELLED, "Événement annulé",
               f"L'événement « {event.title} » prévu le {fmt_dt(event.start)} "
               f"a été annulé par {event.association.public_name}.",
               event=event)


def notify_event_changed(event, changed_labels):
    what = ", ".join(changed_labels)
    for u in _registrants(event):
        notify(u, EVENT_CHANGED, "Événement modifié",
               f"L'événement « {event.title} » a été modifié ({what}). "
               f"Nouvelle date : {fmt_dt(event.start)}. "
               "Vérifiez que cela vous convient, sinon vous pouvez "
               "vous désinscrire.", event=event)


def notify_waitlist_seat_free(event):
    """Prévient le 1er de la liste d'attente si une place est libre."""
    from participations.models import (SEAT_STATUSES, Registration,
                                       waitlist_queryset)
    taken = Registration.objects.filter(
        event=event, status__in=SEAT_STATUSES).count()
    if taken >= event.capacity:
        return None
    first = waitlist_queryset(event).select_related("user").first()
    if not first:
        return None
    return notify(
        first.user, SEAT_FREE, "Une place s'est libérée",
        f"Une place est disponible pour « {event.title} » "
        f"({fmt_dt(event.start)}). Vous êtes en tête de la liste d'attente : "
        "l'association peut confirmer votre inscription.", event=event)


def send_event_reminders(now=None):
    """Rappel la veille : bénévoles confirmés d'un événement de demain.

    Peut être relancé sans risque : un seul rappel par bénévole/événement.
    Renvoie le nombre de rappels envoyés.
    """
    from events.models import Event
    from participations.models import Registration

    now = now or timezone.now()
    tomorrow = (timezone.localtime(now) + timedelta(days=1)).date()
    events = Event.objects.filter(status=Event.Status.PUBLISHED,
                                  start__date=tomorrow)
    sent = 0
    for ev in events:
        regs = (Registration.objects
                .filter(event=ev, status=Registration.Status.CONFIRMED)
                .select_related("user"))
        for r in regs:
            if Notification.objects.filter(
                    user=r.user, event=ev, kind=REMINDER).exists():
                continue
            notify(r.user, REMINDER, "Rappel : mission demain",
                   f"N'oubliez pas : « {ev.title} » a lieu demain, "
                   f"{fmt_dt(ev.start)}"
                   f"{' à ' + ev.location if ev.location else ''}"
                   f" ({ev.city}).", event=ev)
            sent += 1
    return sent
