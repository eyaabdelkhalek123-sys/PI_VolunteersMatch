from datetime import timedelta

from django.utils import timezone
from rest_framework.test import APITestCase

from accounts.models import User
from events.models import Category, Event
from participations.models import Registration
from .models import Review


class ReviewTests(APITestCase):
    def setUp(self):
        cat = Category.objects.create(name="T")
        self.asso = User.objects.create_user(
            email="a@t.com", password="Passw0rd!x", role="association",
            organization_name="Asso", city="Tunis")
        self.asso.is_approved = True
        self.asso.save()
        self.v_present = User.objects.create_user(
            email="p@t.com", password="Passw0rd!x", role="participant",
            first_name="Present", last_name="Un", city="Tunis")
        self.v_absent = User.objects.create_user(
            email="b@t.com", password="Passw0rd!x", role="participant",
            first_name="Absent", city="Tunis")
        self.admin = User.objects.create_user(
            email="ad@t.com", password="Passw0rd!x", role="admin")
        start = timezone.now() - timedelta(days=2)
        self.event = Event.objects.create(
            association=self.asso, category=cat, title="E", city="Tunis",
            start=start, end=start + timedelta(hours=2), capacity=5)
        Registration.objects.create(
            event=self.event, user=self.v_present, status="confirmed",
            attendance="present", validated_hours=2)
        Registration.objects.create(
            event=self.event, user=self.v_absent, status="confirmed",
            attendance="absent")

    def post(self, user, target, rating=5, comment="Super", event=None):
        self.client.force_authenticate(user)
        return self.client.post("/api/reviews/", {
            "event": (event or self.event).id, "target": target.id,
            "rating": rating, "comment": comment}, format="json")

    def test_volunteer_rates_association(self):
        r = self.post(self.v_present, self.asso, 4)
        self.assertEqual(r.status_code, 201, r.data)
        self.assertEqual(r.data["rating"], 4)

    def test_absent_volunteer_cannot_review(self):
        self.assertEqual(self.post(self.v_absent, self.asso).status_code, 400)

    def test_one_review_per_event(self):
        self.assertEqual(self.post(self.v_present, self.asso).status_code, 201)
        self.assertEqual(self.post(self.v_present, self.asso).status_code, 400)

    def test_rating_bounds(self):
        self.assertEqual(self.post(self.v_present, self.asso, 0).status_code, 400)
        self.assertEqual(self.post(self.v_present, self.asso, 6).status_code, 400)
        self.assertEqual(self.post(self.v_present, self.asso, "x").status_code, 400)

    def test_wrong_target(self):
        self.assertEqual(self.post(self.v_present, self.v_absent).status_code, 400)

    def test_association_rates_present_volunteer_only(self):
        self.assertEqual(self.post(self.asso, self.v_present, 5).status_code, 201)
        self.assertEqual(self.post(self.asso, self.v_absent, 5).status_code, 400)
        self.assertEqual(self.post(self.asso, self.v_present, 5).status_code, 400)

    def test_admin_cannot_review(self):
        self.assertEqual(self.post(self.admin, self.asso).status_code, 403)

    def test_edit_and_delete_only_by_author(self):
        rid = self.post(self.v_present, self.asso, 3).data["id"]
        self.client.force_authenticate(self.asso)
        self.assertEqual(self.client.patch(
            f"/api/reviews/{rid}/", {"rating": 1}, format="json").status_code, 404)
        self.client.force_authenticate(self.v_present)
        res = self.client.patch(f"/api/reviews/{rid}/",
                                {"rating": 5, "comment": "Mieux"}, format="json")
        self.assertEqual(res.data["rating"], 5)
        self.assertEqual(self.client.delete(f"/api/reviews/{rid}/").status_code, 204)
        self.assertEqual(Review.objects.count(), 0)

    def test_report_by_target_only(self):
        rid = self.post(self.v_present, self.asso).data["id"]
        self.client.force_authenticate(self.v_present)
        self.assertEqual(self.client.post(
            f"/api/reviews/{rid}/report/").status_code, 404)
        self.client.force_authenticate(self.asso)
        res = self.client.post(f"/api/reviews/{rid}/report/",
                               {"reason": "Abusif"}, format="json")
        self.assertEqual(res.status_code, 200)
        self.assertTrue(Review.objects.get(pk=rid).reported)

    def test_pending_lists(self):
        self.client.force_authenticate(self.v_present)
        self.assertEqual(len(self.client.get("/api/reviews/pending/").data), 1)
        self.post(self.v_present, self.asso)
        self.client.force_authenticate(self.v_present)
        self.assertEqual(len(self.client.get("/api/reviews/pending/").data), 0)
        self.assertEqual(len(self.client.get("/api/reviews/given/").data), 1)
        self.client.force_authenticate(self.asso)
        pend = self.client.get("/api/reviews/pending/").data
        self.assertEqual(len(pend), 1)
        self.assertEqual(pend[0]["target_id"], self.v_present.id)

    def test_average_on_public_profile_and_me(self):
        self.post(self.v_present, self.asso, 5)
        self.client.force_authenticate(self.asso)
        a = self.client.get(f"/api/profiles/{self.asso.id}/").data
        self.assertEqual(a["rating_avg"], 5.0)
        self.assertEqual(a["rating_count"], 1)
        self.assertEqual(len(a["reviews"]), 1)
        self.assertNotIn("email", a)
        me = self.client.get("/api/users/me/").data
        self.assertEqual(me["rating_avg"], 5.0)

    def test_participant_profile_visibility(self):
        self.client.force_authenticate(None)
        self.assertEqual(self.client.get(
            f"/api/profiles/{self.v_present.id}/").status_code, 401)
        self.client.force_authenticate(self.v_absent)
        self.assertEqual(self.client.get(
            f"/api/profiles/{self.v_present.id}/").status_code, 403)
        self.client.force_authenticate(self.asso)
        res = self.client.get(f"/api/profiles/{self.v_present.id}/")
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.data["total_hours"], 2.0)
        self.assertNotIn("email", res.data)
        self.assertNotIn("phone", res.data)
        # association visible par les visiteurs
        self.client.force_authenticate(None)
        self.assertEqual(self.client.get(
            f"/api/profiles/{self.asso.id}/").status_code, 200)
