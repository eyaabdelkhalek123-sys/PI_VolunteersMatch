import io
from datetime import timedelta

from django.core import mail
from django.utils import timezone
from openpyxl import load_workbook
from rest_framework.test import APITestCase

from accounts.models import User
from events.models import Category, Event
from notifications.models import Notification
from participations.models import Registration
from reviews.models import Review


class AdminTests(APITestCase):
    def setUp(self):
        self.admin = User.objects.create_user(
            email="admin@t.com", password="Passw0rd!x", role="admin",
            first_name="Ad")
        self.pending = User.objects.create_user(
            email="new@t.com", password="Passw0rd!x", role="association",
            organization_name="Nouvelle", city="Tunis", phone="+21620000000")
        self.vol = User.objects.create_user(
            email="v@t.com", password="Passw0rd!x", role="participant",
            first_name="Vol", last_name="Un", city="Tunis")
        self.client.force_authenticate(self.admin)

    # --- accès
    def test_admin_only(self):
        self.client.force_authenticate(self.vol)
        for url in ("/api/admin/stats/", "/api/admin/users/",
                    "/api/admin/associations/", "/api/admin/reviews/"):
            self.assertEqual(self.client.get(url).status_code, 403, url)
        self.client.force_authenticate(None)
        self.assertEqual(self.client.get("/api/admin/stats/").status_code, 401)

    # --- associations
    def test_pending_list_then_approve(self):
        res = self.client.get("/api/admin/associations/")
        self.assertEqual([a["id"] for a in res.data], [self.pending.id])
        mail.outbox = []
        res = self.client.post(f"/api/admin/associations/{self.pending.id}/approve/")
        self.assertEqual(res.data["state"], "approved")
        self.pending.refresh_from_db()
        self.assertTrue(self.pending.is_approved)
        self.assertEqual(len(mail.outbox), 1)
        self.assertEqual(Notification.objects.filter(
            user=self.pending, kind="account").count(), 1)
        self.assertEqual(self.client.get("/api/admin/associations/").data, [])

    def test_reject_requires_reason_and_emails(self):
        url = f"/api/admin/associations/{self.pending.id}/reject/"
        self.assertEqual(self.client.post(url, {}, format="json").status_code, 400)
        mail.outbox = []
        res = self.client.post(url, {"reason": "Dossier incomplet"}, format="json")
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.data["state"], "rejected")
        self.assertIn("Dossier incomplet", mail.outbox[0].body)
        self.assertEqual(self.client.get("/api/admin/associations/").data, [])
        rej = self.client.get("/api/admin/associations/?status=rejected").data
        self.assertEqual(len(rej), 1)
        # l'association voit le motif dans son profil
        self.pending.refresh_from_db()
        self.client.force_authenticate(self.pending)
        me = self.client.get("/api/users/me/").data
        self.assertEqual(me["rejection_reason"], "Dossier incomplet")
        self.assertFalse(me["is_approved"])

    def test_unapproved_association_cannot_publish(self):
        cat = Category.objects.create(name="C")
        self.client.force_authenticate(self.pending)
        start = (timezone.now() + timedelta(days=2)).isoformat()
        end = (timezone.now() + timedelta(days=2, hours=2)).isoformat()
        res = self.client.post("/api/events/", {
            "title": "X", "city": "Tunis", "start": start, "end": end,
            "capacity": 3, "category": cat.id}, format="json")
        self.assertEqual(res.status_code, 403)

    # --- utilisateurs
    def test_search_and_filter_users(self):
        res = self.client.get("/api/admin/users/?q=vol")
        self.assertEqual([u["id"] for u in res.data], [self.vol.id])
        res = self.client.get("/api/admin/users/?role=association")
        self.assertEqual([u["id"] for u in res.data], [self.pending.id])
        res = self.client.get("/api/admin/users/?q=nouvelle")
        self.assertEqual(len(res.data), 1)

    def test_block_prevents_login_with_clear_message(self):
        res = self.client.post(f"/api/admin/users/{self.vol.id}/block/")
        self.assertFalse(res.data["is_active"])
        self.client.force_authenticate(None)
        login = self.client.post("/api/auth/login/", {
            "email": "v@t.com", "password": "Passw0rd!x"}, format="json")
        self.assertEqual(login.status_code, 403)
        self.assertIn("bloqué", login.data["detail"])
        wrong = self.client.post("/api/auth/login/", {
            "email": "v@t.com", "password": "mauvais"}, format="json")
        self.assertEqual(wrong.status_code, 401)
        # débloquer
        self.client.force_authenticate(self.admin)
        self.client.post(f"/api/admin/users/{self.vol.id}/unblock/")
        self.client.force_authenticate(None)
        ok = self.client.post("/api/auth/login/", {
            "email": "v@t.com", "password": "Passw0rd!x"}, format="json")
        self.assertEqual(ok.status_code, 200)

    def test_blocked_user_token_stops_working(self):
        token = self.client.post("/api/auth/login/", {
            "email": "v@t.com", "password": "Passw0rd!x"}, format="json"
            ).data["access"]
        self.client.force_authenticate(self.admin)
        self.client.post(f"/api/admin/users/{self.vol.id}/block/")
        self.client.force_authenticate(None)
        res = self.client.get("/api/users/me/",
                              HTTP_AUTHORIZATION=f"Bearer {token}")
        self.assertEqual(res.status_code, 401)

    def test_edit_and_delete_user_and_self_protection(self):
        res = self.client.patch(f"/api/admin/users/{self.vol.id}/",
                                {"city": "Sfax", "first_name": "Neo"},
                                format="json")
        self.assertEqual(res.data["city"], "Sfax")
        self.assertEqual(self.client.post(
            f"/api/admin/users/{self.admin.id}/block/").status_code, 400)
        self.assertEqual(self.client.delete(
            f"/api/admin/users/{self.admin.id}/").status_code, 400)
        self.assertEqual(self.client.delete(
            f"/api/admin/users/{self.vol.id}/").status_code, 204)
        self.assertFalse(User.objects.filter(pk=self.vol.id).exists())

    # --- avis
    def _review(self, reported=False):
        asso = self.pending
        asso.is_approved = True
        asso.save()
        cat = Category.objects.create(name="C2")
        start = timezone.now() - timedelta(days=1)
        ev = Event.objects.create(
            association=asso, category=cat, title="E", city="Tunis",
            start=start, end=start + timedelta(hours=1), capacity=2)
        return Review.objects.create(
            event=ev, author=self.vol, target=asso, rating=1,
            comment="Nul", reported=reported, report_reason="Insulte")

    def test_moderation(self):
        r1 = self._review(reported=True)
        res = self.client.get("/api/admin/reviews/?reported=1")
        self.assertEqual(len(res.data), 1)
        self.assertEqual(res.data[0]["report_reason"], "Insulte")
        self.assertEqual(self.client.post(
            f"/api/admin/reviews/{r1.id}/dismiss/").status_code, 200)
        self.assertEqual(
            len(self.client.get("/api/admin/reviews/?reported=1").data), 0)
        self.assertEqual(self.client.delete(
            f"/api/admin/reviews/{r1.id}/").status_code, 204)
        self.assertEqual(Review.objects.count(), 0)

    # --- stats / exports
    def _data(self):
        asso = self.pending
        asso.is_approved = True
        asso.save()
        cat = Category.objects.create(name="Plage")
        start = timezone.now() - timedelta(days=2)
        ev = Event.objects.create(
            association=asso, category=cat, title="Past", city="Tunis",
            start=start, end=start + timedelta(hours=2), capacity=5)
        v2 = User.objects.create_user(
            email="v2@t.com", password="Passw0rd!x", role="participant",
            city="Tunis")
        Registration.objects.create(event=ev, user=self.vol, status="confirmed",
                                    attendance="present", validated_hours=2)
        Registration.objects.create(event=ev, user=v2, status="confirmed",
                                    attendance="absent")
        return ev

    def test_stats(self):
        self._data()
        s = self.client.get("/api/admin/stats/").data
        self.assertEqual(s["participants"], 2)
        self.assertEqual(s["associations"], 1)
        self.assertEqual(s["events_total"], 1)
        self.assertEqual(s["expected_total"], 2)
        self.assertEqual(s["present_total"], 1)
        self.assertEqual(s["participation_rate"], 50.0)
        self.assertEqual(s["total_hours"], 2.0)
        self.assertEqual(s["events_by_category"][0]["name"], "Plage")

    def test_stats_empty_rate_is_none(self):
        self.assertIsNone(self.client.get("/api/admin/stats/").data["participation_rate"])

    def _download(self, name, fmt):
        url = self.client.get(f"/api/admin/exports/{name}/?fmt={fmt}").data["url"]
        self.client.force_authenticate(None)
        res = self.client.get(url[url.index("/api/"):])
        self.client.force_authenticate(self.admin)
        return res

    def test_csv_and_xlsx_exports(self):
        self._data()
        for name in ("users", "events", "registrations"):
            csv = self._download(name, "csv")
            self.assertEqual(csv.status_code, 200, name)
            self.assertIn("attachment", csv["Content-Disposition"])
        users = self._download("users", "csv").content.decode("utf-8-sig")
        self.assertIn("v@t.com", users)
        xl = self._download("registrations", "xlsx")
        wb = load_workbook(io.BytesIO(xl.content))
        rows = list(wb.active.iter_rows(values_only=True))
        self.assertEqual(len(rows), 3)   # en-tête + 2 inscriptions

    def test_export_validation(self):
        self.assertEqual(self.client.get("/api/admin/exports/secret/").status_code, 400)
        self.assertEqual(self.client.get(
            "/api/admin/exports/users/?fmt=pdf").status_code, 400)

    def test_attestations_list_and_admin_certificate(self):
        self._data()
        lst = self.client.get("/api/admin/registrations/").data
        self.assertEqual(len(lst), 1)      # seul le présent
        link = self.client.get(f"/api/registrations/{lst[0]['id']}/certificate-link/")
        self.assertEqual(link.status_code, 200)

    def test_send_reminders_endpoint(self):
        self.assertEqual(self.client.post("/api/admin/reminders/").data["sent"], 0)
