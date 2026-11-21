"""Données de démonstration : `python manage.py seed_demo`

Crée un administrateur, une association approuvée, 4 bénévoles, des
catégories et trois événements (un passé avec présences à enregistrer, un
passé complet, un à venir). Mot de passe de tous les comptes : Demo1234!x
Relancer la commande ne crée pas de doublons.
"""
from datetime import timedelta

from django.core.management.base import BaseCommand
from django.utils import timezone

from accounts.models import User
from events.models import Category, Event
from participations.models import Registration

PASSWORD = "Demo1234!x"


def get_or_create_user(email, **fields):
    u = User.objects.filter(email=email).first()
    if u:
        return u
    u = User.objects.create_user(email=email, password=PASSWORD, **fields)
    return u


class Command(BaseCommand):
    help = "Crée des données de démonstration (comptes, événements, inscriptions)."

    def handle(self, *args, **options):
        admin = get_or_create_user(
            "admin@demo.tn", role="admin", first_name="Admin", last_name="VM",
            city="Tunis", is_staff=True, is_superuser=True)
        asso = get_or_create_user(
            "asso@demo.tn", role="association", first_name="Sami",
            last_name="Ben Ali", organization_name="Croissant Vert",
            phone="+21620000000", city="Tunis",
            domains="Environnement, Solidarité",
            description="Association de protection de l'environnement.")
        asso.is_approved = True
        asso.save(update_fields=["is_approved"])

        volunteers = []
        for i, (fn, ln) in enumerate(
                [("Amel", "Trabelsi"), ("Youssef", "Gharbi"),
                 ("Nour", "Jlassi"), ("Karim", "Mansour")], start=1):
            volunteers.append(get_or_create_user(
                f"benevole{i}@demo.tn", role="participant", first_name=fn,
                last_name=ln, city="Tunis", skills="Organisation, Premiers secours"))

        cats = {n: Category.objects.get_or_create(name=n)[0] for n in
                ["Plantation d'arbres", "Nettoyage de plage",
                 "Soutien scolaire", "Don de sang"]}

        now = timezone.now()
        past = now - timedelta(days=3)
        e1, c1 = Event.objects.get_or_create(
            association=asso, title="Nettoyage de la plage de La Marsa",
            defaults=dict(category=cats["Nettoyage de plage"], city="La Marsa",
                          location="Plage de La Marsa", start=past,
                          end=past + timedelta(hours=3), capacity=4,
                          description="Ramassage des déchets sur la plage."))
        if c1:
            for v in volunteers[:3]:
                Registration.objects.create(
                    event=e1, user=v, status=Registration.Status.CONFIRMED)

        past2 = now - timedelta(days=10)
        e2, c2 = Event.objects.get_or_create(
            association=asso, title="Plantation d'arbres à Radès",
            defaults=dict(category=cats["Plantation d'arbres"], city="Radès",
                          location="Parc urbain", start=past2,
                          end=past2 + timedelta(hours=4), capacity=3,
                          description="Plantation de 50 arbres."))
        if c2:
            for v in volunteers[:2]:
                Registration.objects.create(
                    event=e2, user=v, status=Registration.Status.CONFIRMED,
                    attendance=Registration.Attendance.PRESENT,
                    validated_hours=4, attendance_marked_at=past2)

        future = now + timedelta(days=1, hours=2)   # demain : pour le rappel
        e3, c3 = Event.objects.get_or_create(
            association=asso, title="Soutien scolaire au centre Ennour",
            defaults=dict(category=cats["Soutien scolaire"], city="Tunis",
                          location="Centre Ennour", start=future,
                          end=future + timedelta(hours=2), capacity=2,
                          description="Aide aux devoirs pour les collégiens."))
        if c3:
            Registration.objects.create(
                event=e3, user=volunteers[0],
                status=Registration.Status.CONFIRMED)
            Registration.objects.create(
                event=e3, user=volunteers[1],
                status=Registration.Status.CONFIRMED)
            Registration.objects.create(
                event=e3, user=volunteers[2],
                status=Registration.Status.WAITLIST, waitlist_position=1)

        self.stdout.write(self.style.SUCCESS(
            "Démo prête. Comptes (mot de passe : %s) :\n"
            "  admin       : admin@demo.tn\n"
            "  association : asso@demo.tn\n"
            "  bénévoles   : benevole1@demo.tn ... benevole4@demo.tn" % PASSWORD))
