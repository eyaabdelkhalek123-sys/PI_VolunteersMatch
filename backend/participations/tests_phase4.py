"""Tests phases 4 à 6 : présences, historique, attestation, notifications."""
from datetime import timedelta

from django.core import mail
from django.utils import timezone
from rest_framework.test import APITestCase

from accounts.models import User
from events.models import Category, Event
from notifications.models import Notification
from notifications.services import send_event_reminders
from .models import Registration


class Base(APITestCase):
    def setUp(self):
        self.cat = Category.objects.create(name="Test")
        self.asso = User.objects.create_user(
            email="asso@test.com", password="Passw0rd!x", role="association",
            city="Tunis", organization_name="Asso Test")
        self.asso.is_approved = True
        self.asso.save()
        self.other_asso = User.objects.create_user(
            email="asso2@test.com", password="Passw0rd!x", role="association",
            city="Tunis", organization_name="Autre")
        self.other_asso.is_approved = True
        self.other_asso.save()
        self.vols = [User.objects.create_user(
            email=f"v{i}@test.com", password="Passw0rd!x", role="participant",
            first_name=f"Prénom{i}", last_name=f"Nom{i}", city="Tunis")
            for i in range(3)]

    def event(self, start_delta=timedelta(days=-1), hours=3, capacity=5,
              auto_confirm=True, title="Mission"):
        start = timezone.now() + start_delta
        return Event.objects.create(
            association=self.asso, category=self.cat, title=title,
            city="Tunis", start=start, end=start + timedelta(hours=hours),
            capacity=capacity, auto_confirm=auto_confirm)

    def reg(self, event, user, status="confirmed", **kw):
        return Registration.objects.create(
            event=event, user=user, status=status, **kw)

    def as_(self, user):
        self.client.force_authenticate(user)


class AttendanceTests(Base):
    def test_mark_present_uses_event_duration(self):
        e = self.event(hours=3)
        r = self.reg(e, self.vols[0])
        self.as_(self.asso)
        res = self.client.post(f"/api/registrations/{r.id}/attendance/",
                               {"attendance": "present"}, format="json")
        self.assertEqual(res.status_code, 200, res.data)
        r.refresh_from_db()
        self.assertEqual(r.attendance, "present")
        self.assertEqual(float(r.validated_hours), 3.0)
        self.assertIsNotNone(r.attendance_marked_at)

    def test_custom_hours_and_limits(self):
        e = self.event(hours=3)
        r = self.reg(e, self.vols[0])
        self.as_(self.asso)
        ok = self.client.post(f"/api/registrations/{r.id}/attendance/",
                              {"attendance": "present", "hours": 2.5},
                              format="json")
        self.assertEqual(ok.status_code, 200)
        self.assertEqual(ok.data["validated_hours"], 2.5)
        too_much = self.client.post(f"/api/registrations/{r.id}/attendance/",
                                    {"attendance": "present", "hours": 9},
                                    format="json")
        self.assertEqual(too_much.status_code, 400)
        zero = self.client.post(f"/api/registrations/{r.id}/attendance/",
                                {"attendance": "present", "hours": 0},
                                format="json")
        self.assertEqual(zero.status_code, 400)

    def test_absent_gets_zero_hours(self):
        r = self.reg(self.event(), self.vols[0])
        self.as_(self.asso)
        self.client.post(f"/api/registrations/{r.id}/attendance/",
                         {"attendance": "present"}, format="json")
        self.client.post(f"/api/registrations/{r.id}/attendance/",
                         {"attendance": "absent"}, format="json")
        r.refresh_from_db()
        self.assertEqual(r.attendance, "absent")
        self.assertEqual(float(r.validated_hours), 0)

    def test_not_before_event_starts(self):
        r = self.reg(self.event(start_delta=timedelta(days=2)), self.vols[0])
        self.as_(self.asso)
        res = self.client.post(f"/api/registrations/{r.id}/attendance/",
                               {"attendance": "present"}, format="json")
        self.assertEqual(res.status_code, 400)

    def test_only_confirmed_and_owner(self):
        e = self.event()
        waiting = self.reg(e, self.vols[0], status="waitlist",
                           waitlist_position=1)
        confirmed = self.reg(e, self.vols[1])
        self.as_(self.asso)
        res = self.client.post(f"/api/registrations/{waiting.id}/attendance/",
                               {"attendance": "present"}, format="json")
        self.assertEqual(res.status_code, 400)
        self.as_(self.other_asso)
        res = self.client.post(f"/api/registrations/{confirmed.id}/attendance/",
                               {"attendance": "present"}, format="json")
        self.assertEqual(res.status_code, 404)
        self.as_(self.vols[1])
        res = self.client.post(f"/api/registrations/{confirmed.id}/attendance/",
                               {"attendance": "present"}, format="json")
        self.assertEqual(res.status_code, 403)

    def test_invalid_value(self):
        r = self.reg(self.event(), self.vols[0])
        self.as_(self.asso)
        res = self.client.post(f"/api/registrations/{r.id}/attendance/",
                               {"attendance": "maybe"}, format="json")
        self.assertEqual(res.status_code, 400)

    def test_present_all(self):
        e = self.event(hours=2)
        a = self.reg(e, self.vols[0])
        b = self.reg(e, self.vols[1], attendance="absent")
        self.reg(e, self.vols[2], status="waitlist", waitlist_position=1)
        self.as_(self.asso)
        res = self.client.post(f"/api/events/{e.id}/attendance/present-all/")
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.data["updated"], 1)
        a.refresh_from_db()
        b.refresh_from_db()
        self.assertEqual(a.attendance, "present")
        self.assertEqual(b.attendance, "absent")   # inchangé


class HistoryAndCertificateTests(Base):
    def test_history_counts_only_present_hours(self):
        e1 = self.event(start_delta=timedelta(days=-5), hours=3, title="A")
        e2 = self.event(start_delta=timedelta(days=-4), hours=2, title="B")
        e3 = self.event(start_delta=timedelta(days=-3), hours=4, title="C")
        e4 = self.event(start_delta=timedelta(days=3), title="Futur")
        self.reg(e1, self.vols[0], attendance="present", validated_hours=3)
        self.reg(e2, self.vols[0], attendance="absent")
        self.reg(e3, self.vols[0])            # passé, présence non renseignée
        self.reg(e4, self.vols[0])            # à venir : pas dans l'historique
        self.as_(self.vols[0])
        res = self.client.get("/api/registrations/history/")
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.data["total_hours"], 3.0)
        self.assertEqual(res.data["attended_count"], 1)
        self.assertEqual(len(res.data["results"]), 3)

    def test_history_reserved_to_participants(self):
        self.as_(self.asso)
        self.assertEqual(self.client.get("/api/registrations/history/").status_code, 403)

    def test_certificate_flow(self):
        e = self.event(hours=3)
        r = self.reg(e, self.vols[0], attendance="present", validated_hours=3)
        self.as_(self.vols[0])
        link = self.client.get(f"/api/registrations/{r.id}/certificate-link/")
        self.assertEqual(link.status_code, 200)
        url = link.data["url"]
        self.assertIn("/api/downloads/", url)
        self.client.force_authenticate(None)
        pdf = self.client.get(url[url.index("/api/"):])
        self.assertEqual(pdf.status_code, 200)
        self.assertEqual(pdf["Content-Type"], "application/pdf")
        self.assertTrue(pdf.content.startswith(b"%PDF"))

    def test_certificate_needs_presence_and_owner(self):
        e = self.event()
        absent = self.reg(e, self.vols[0], attendance="absent")
        present = self.reg(e, self.vols[1], attendance="present",
                           validated_hours=3)
        self.as_(self.vols[0])
        self.assertEqual(self.client.get(
            f"/api/registrations/{absent.id}/certificate-link/").status_code, 400)
        self.assertEqual(self.client.get(
            f"/api/registrations/{present.id}/certificate-link/").status_code, 403)

    def test_certificate_with_unicode_names_does_not_crash(self):
        self.vols[0].first_name = "أمل"
        self.vols[0].last_name = "Trabelsi’s"
        self.vols[0].save()
        e = self.event()
        r = self.reg(e, self.vols[0], attendance="present", validated_hours=3)
        self.as_(self.vols[0])
        url = self.client.get(
            f"/api/registrations/{r.id}/certificate-link/").data["url"]
        self.client.force_authenticate(None)
        self.assertEqual(self.client.get(url[url.index("/api/"):]).status_code, 200)

    def test_bad_token(self):
        self.assertEqual(self.client.get("/api/downloads/abc/").status_code, 403)


class NotificationTests(Base):
    def setUp(self):
        super().setUp()
        mail.outbox = []

    def notes(self, user, kind=None):
        qs = Notification.objects.filter(user=user)
        return qs.filter(kind=kind) if kind else qs

    def test_register_notifies_participant_and_association(self):
        e = self.event(start_delta=timedelta(days=2))
        self.as_(self.vols[0])
        self.client.post(f"/api/events/{e.id}/register/")
        self.assertEqual(self.notes(self.vols[0], "confirmed").count(), 1)
        self.assertEqual(self.notes(self.asso, "new_request").count(), 1)
        self.assertGreaterEqual(len(mail.outbox), 2)

    def test_accept_reject_promote_notify_participant(self):
        e = self.event(start_delta=timedelta(days=2), auto_confirm=False,
                       capacity=1)
        p = self.reg(e, self.vols[0], status="pending")
        w = self.reg(e, self.vols[1], status="waitlist", waitlist_position=1)
        self.as_(self.asso)
        self.client.post(f"/api/registrations/{p.id}/accept/")
        self.assertEqual(self.notes(self.vols[0], "confirmed").count(), 1)
        # place pleine : on libère puis on promeut
        p.status = "cancelled"
        p.save()
        self.client.post(f"/api/registrations/{w.id}/promote/")
        self.assertEqual(self.notes(self.vols[1], "promoted").count(), 1)

    def test_reject_notifies_with_reason_and_frees_waitlist(self):
        e = self.event(start_delta=timedelta(days=2), auto_confirm=False,
                       capacity=1)
        p = self.reg(e, self.vols[0], status="pending")
        self.reg(e, self.vols[1], status="waitlist", waitlist_position=1)
        self.as_(self.asso)
        self.client.post(f"/api/registrations/{p.id}/reject/",
                         {"reason": "Profil non adapté"}, format="json")
        n = self.notes(self.vols[0], "rejected").first()
        self.assertIn("Profil non adapté", n.message)
        self.assertEqual(self.notes(self.vols[1], "seat_free").count(), 1)

    def test_cancel_notifies_association_and_first_waiting(self):
        e = self.event(start_delta=timedelta(days=2), capacity=1)
        r = self.reg(e, self.vols[0])
        self.reg(e, self.vols[1], status="waitlist", waitlist_position=1)
        self.reg(e, self.vols[2], status="waitlist", waitlist_position=2)
        self.as_(self.vols[0])
        self.client.post(f"/api/registrations/{r.id}/cancel/")
        self.assertEqual(self.notes(self.asso, "unregistered").count(), 1)
        self.assertEqual(self.notes(self.vols[1], "seat_free").count(), 1)
        self.assertEqual(self.notes(self.vols[2], "seat_free").count(), 0)

    def test_event_cancel_notifies_all_registrants_once(self):
        e = self.event(start_delta=timedelta(days=2), capacity=1)
        self.reg(e, self.vols[0])
        self.reg(e, self.vols[1], status="waitlist", waitlist_position=1)
        self.reg(e, self.vols[2], status="cancelled")
        self.as_(self.asso)
        self.client.post(f"/api/events/{e.id}/cancel/")
        self.client.post(f"/api/events/{e.id}/cancel/")   # 2e appel : rien
        self.assertEqual(Notification.objects.filter(
            kind="event_cancelled").count(), 2)
        self.assertEqual(self.notes(self.vols[2]).count(), 0)

    def test_event_update_notifies_only_on_important_change(self):
        e = self.event(start_delta=timedelta(days=2))
        self.reg(e, self.vols[0])
        self.as_(self.asso)
        self.client.patch(f"/api/events/{e.id}/",
                          {"description": "Nouveau texte"}, format="json")
        self.assertEqual(Notification.objects.filter(
            kind="event_changed").count(), 0)
        self.client.patch(f"/api/events/{e.id}/",
                          {"city": "Sousse"}, format="json")
        self.assertEqual(Notification.objects.filter(
            kind="event_changed").count(), 1)

    def test_capacity_increase_notifies_waitlist(self):
        e = self.event(start_delta=timedelta(days=2), capacity=1)
        self.reg(e, self.vols[0])
        self.reg(e, self.vols[1], status="waitlist", waitlist_position=1)
        self.as_(self.asso)
        self.client.patch(f"/api/events/{e.id}/", {"capacity": 2},
                          format="json")
        self.assertEqual(self.notes(self.vols[1], "seat_free").count(), 1)

    def test_reminders_day_before_only_once(self):
        tomorrow = self.event(start_delta=timedelta(days=1), title="Demain")
        later = self.event(start_delta=timedelta(days=4), title="Plus tard")
        self.reg(tomorrow, self.vols[0])
        self.reg(tomorrow, self.vols[1], status="waitlist", waitlist_position=1)
        self.reg(later, self.vols[0])
        # fige « maintenant » à midi pour éviter les effets de minuit
        now = timezone.localtime().replace(hour=12, minute=0)
        tomorrow.start = now + timedelta(days=1)
        tomorrow.end = tomorrow.start + timedelta(hours=2)
        tomorrow.save()
        self.assertEqual(send_event_reminders(now), 1)
        self.assertEqual(send_event_reminders(now), 0)
        self.assertEqual(self.notes(self.vols[0], "reminder").count(), 1)
        self.assertEqual(self.notes(self.vols[1], "reminder").count(), 0)

    def test_notification_api(self):
        n = Notification.objects.create(
            user=self.vols[0], kind="x", title="T", message="M")
        Notification.objects.create(
            user=self.vols[1], kind="x", title="T2", message="M2")
        self.as_(self.vols[0])
        res = self.client.get("/api/notifications/")
        self.assertEqual(res.data["unread"], 1)
        self.assertEqual(len(res.data["results"]), 1)
        self.assertEqual(
            self.client.get("/api/notifications/unread-count/").data["unread"], 1)
        # impossible de lire celle d'un autre
        other = Notification.objects.get(user=self.vols[1])
        self.assertEqual(self.client.post(
            f"/api/notifications/{other.id}/read/").status_code, 404)
        self.client.post(f"/api/notifications/{n.id}/read/")
        self.assertEqual(
            self.client.get("/api/notifications/unread-count/").data["unread"], 0)
        Notification.objects.create(
            user=self.vols[0], kind="x", title="T3", message="M3")
        self.client.post("/api/notifications/read-all/")
        self.assertEqual(
            self.client.get("/api/notifications/unread-count/").data["unread"], 0)
        self.client.force_authenticate(None)
        self.assertEqual(self.client.get("/api/notifications/").status_code, 401)
