# test automatique liee au fonctionnalites des comptes
from rest_framework.test import APITestCase

from .models import User


class ProfileTests(APITestCase): #les tests de profils
    def setUp(self):
        self.u = User.objects.create_user(
            email="u@t.com", password="Passw0rd!x", role="participant",
            first_name="Amel", last_name="T", city="Tunis")

    def test_edit_profile(self):
        self.client.force_authenticate(self.u)
        res = self.client.patch("/api/users/me/", {
            "first_name": "Amal", "phone": "+21620123456", "city": "Sfax",
            "skills": "Cuisine"}, format="json")
        self.assertEqual(res.status_code, 200)
        self.u.refresh_from_db()
        self.assertEqual((self.u.first_name, self.u.city), ("Amal", "Sfax"))
        # le rôle et l'approbation ne sont pas modifiables
        self.client.patch("/api/users/me/", {"role": "admin",
                                             "is_approved": False}, format="json")
        self.u.refresh_from_db()
        self.assertEqual(self.u.role, "participant")

    def test_change_password(self):
        self.client.force_authenticate(self.u)
        bad = self.client.post("/api/users/me/password/", {
            "old_password": "faux", "new_password": "NouveauPass12!"}, format="json")
        self.assertEqual(bad.status_code, 400)
        weak = self.client.post("/api/users/me/password/", {
            "old_password": "Passw0rd!x", "new_password": "123"}, format="json")
        self.assertEqual(weak.status_code, 400)
        ok = self.client.post("/api/users/me/password/", {
            "old_password": "Passw0rd!x", "new_password": "NouveauPass12!"},
            format="json")
        self.assertEqual(ok.status_code, 200)
        self.client.force_authenticate(None)
        login = self.client.post("/api/auth/login/", {
            "email": "u@t.com", "password": "NouveauPass12!"}, format="json")
        self.assertEqual(login.status_code, 200)

    def test_login_returns_profile_fields(self):
        res = self.client.post("/api/auth/login/", {
            "email": "u@t.com", "password": "Passw0rd!x"}, format="json")
        user = res.data["user"]
        for k in ("rating_avg", "rating_count", "total_hours",
                  "rejection_reason", "photo"):
            self.assertIn(k, user)

    def test_forgot_and_reset_password_flow(self):
        from django.core import mail
        self.client.post("/api/auth/forgot-password/", {"email": "u@t.com"},
                         format="json")
        body = mail.outbox[0].body
        uid = body.split("uid : ")[1].split("\n")[0].strip()
        token = body.split("token : ")[1].split("\n")[0].strip()
        res = self.client.post("/api/auth/reset-password/", {
            "uid": uid, "token": token, "new_password": "AutreMotDePasse9!"},
            format="json")
        self.assertEqual(res.status_code, 200, res.data)

    def test_seed_demo_is_idempotent(self):
        import io
        from django.core.management import call_command
        call_command("seed_demo", stdout=io.StringIO())
        n = User.objects.count()
        call_command("seed_demo", stdout=io.StringIO())
        self.assertEqual(User.objects.count(), n)


class BackupTests(APITestCase):
    def test_backup_command_creates_file(self):
        import io
        import shutil
        import tempfile
        from pathlib import Path
        from django.core.management import call_command
        from django.test import override_settings

        tmp = Path(tempfile.mkdtemp())
        db = tmp / "src.sqlite3"
        import sqlite3
        con = sqlite3.connect(db)
        con.execute("create table t(x)")
        con.commit()
        con.close()
        cfg = {"default": {"ENGINE": "django.db.backends.sqlite3", "NAME": db}}
        with override_settings(DATABASES=cfg, BASE_DIR=tmp):
            call_command("backup_db", stdout=io.StringIO())
        self.assertEqual(len(list((tmp / "backups").glob("db_*.sqlite3"))), 1)
        shutil.rmtree(tmp, ignore_errors=True)
