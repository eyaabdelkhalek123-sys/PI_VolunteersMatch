from django.core.management.base import BaseCommand

from notifications.services import send_event_reminders


class Command(BaseCommand):
    help = ("Envoie le rappel « la veille » aux bénévoles confirmés des "
            "événements de demain. À lancer une fois par jour (cron / "
            "planificateur de tâches).")

    def handle(self, *args, **options):
        n = send_event_reminders()
        self.stdout.write(self.style.SUCCESS(f"{n} rappel(s) envoyé(s)."))
