import ipaddress
import os
import sys
import tempfile
import unittest
import uuid
from pathlib import Path
from datetime import datetime, timedelta, timezone
from types import SimpleNamespace
from unittest.mock import patch

_test_directory = tempfile.TemporaryDirectory(prefix="cmrg-country-access-api-tests-")
_test_path = Path(_test_directory.name)
os.environ["DATABASE_URL"] = "sqlite:///" + str(_test_path / "country-access-api.sqlite").replace("\\", "/")
os.environ["UPLOAD_DIR"] = str(_test_path / "uploads")
os.environ["SECRET_KEY"] = "test-country-access-api-secret-long-enough"
os.environ["OWNER_EMAIL"] = "owner@example.test"
os.environ["ENVIRONMENT"] = "development"
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from fastapi.testclient import TestClient
from starlette.websockets import WebSocketDisconnect

from app import main
from app.db import SessionLocal, engine
from app.models import AuditLog, CountryAccessException, CountryAccessPolicy, Organization, User


class CountryAccessApiTests(unittest.TestCase):
    @classmethod
    def tearDownClass(cls):
        engine.dispose()

    def setUp(self):
        main._rate_events.clear()
        main.app.dependency_overrides.clear()
        self.trusted_proxy_patch = patch.object(main.settings, "trusted_proxy_ips", "127.0.0.1/32")
        self.trusted_proxy_patch.start()
        self.proxy_networks_patch = patch.object(
            main,
            "_trusted_proxy_networks",
            (ipaddress.ip_network("127.0.0.1/32"),),
        )
        self.proxy_networks_patch.start()
        self.emergency_bypass_patch = patch.object(
            main.settings, "country_access_emergency_bypass", False,
        )
        self.emergency_bypass_patch.start()
        with SessionLocal() as db:
            organization = Organization(
                name="Country Access Test",
                slug=f"country-access-{uuid.uuid4().hex}",
            )
            db.add(organization)
            db.flush()
            admin = User(
                organization_id=organization.id,
                full_name="Test Admin",
                email=f"admin-{uuid.uuid4().hex}@example.test",
                password_hash=main.hash_password("Correct-Test-Password-123!"),
                access_code="123456",
                role="org_admin",
                email_verified=True,
                active=True,
            )
            enumerator = User(
                organization_id=organization.id,
                full_name="Test Enumerator",
                email=f"enumerator-{uuid.uuid4().hex}@example.test",
                password_hash=main.hash_password("Correct-Test-Password-123!"),
                access_code="654321",
                role="enumerator",
                email_verified=True,
                active=True,
            )
            db.add_all([admin, enumerator])
            db.flush()
            policy = CountryAccessPolicy(
                organization_id=organization.id,
                enabled=True,
                mode="allow",
                countries=["NG"],
            )
            db.add(policy)
            db.commit()
            self.organization_id = organization.id
            self.admin_id = admin.id
            self.admin_email = admin.email
            self.enumerator_id = enumerator.id
            self.enumerator_email = enumerator.email
        self.client = TestClient(main.app, client=("127.0.0.1", 50000))

    def tearDown(self):
        self.client.close()
        main.app.dependency_overrides.clear()
        self.emergency_bypass_patch.stop()
        self.proxy_networks_patch.stop()
        self.trusted_proxy_patch.stop()

    def login(self, email, country="NG"):
        return self.client.post(
            "/api/auth/login",
            headers={"CF-IPCountry": country},
            json={"email": email, "password": "Correct-Test-Password-123!"},
        )

    def test_login_and_authenticated_requests_allow_nigeria_and_deny_other_countries(self):
        response = self.login(self.enumerator_email)
        self.assertEqual(response.status_code, 200)
        token = response.json()["token"]

        rejected = self.client.get(
            "/api/me",
            headers={"Authorization": f"Bearer {token}", "CF-IPCountry": "GH"},
        )
        self.assertEqual(rejected.status_code, 403)
        self.assertIn("country access policy", rejected.json()["detail"])

        with SessionLocal() as db:
            denial = db.query(AuditLog).filter_by(
                organization_id=self.organization_id,
                actor_id=self.enumerator_id,
                action="auth.country_access.denied",
            ).one()
            self.assertEqual(denial.details["country"], "GH")

    def test_country_header_from_untrusted_peer_does_not_grant_access(self):
        response = self.login(self.enumerator_email, "NG")
        token = response.json()["token"]
        untrusted_client = TestClient(main.app, client=("198.51.100.8", 50000))
        try:
            denied = untrusted_client.get(
                "/api/me",
                headers={"Authorization": f"Bearer {token}", "CF-IPCountry": "NG"},
            )
        finally:
            untrusted_client.close()

        self.assertEqual(denied.status_code, 403)
        self.assertIn("could not be verified", denied.json()["detail"])

    def test_emergency_bypass_only_skips_country_gate_and_is_audited(self):
        with patch.object(main.settings, "country_access_emergency_bypass", True):
            invalid_credentials = self.client.post(
                "/api/auth/login",
                headers={"CF-IPCountry": "GH"},
                json={"email": self.enumerator_email, "password": "wrong-password"},
            )
            accepted = self.login(self.enumerator_email, "GH")

        self.assertEqual(invalid_credentials.status_code, 401)
        self.assertEqual(accepted.status_code, 200)
        with SessionLocal() as db:
            self.assertTrue(db.query(AuditLog).filter_by(
                organization_id=self.organization_id,
                actor_id=self.enumerator_id,
                action="auth.country_access.emergency_bypass",
            ).count())

    def test_admin_cannot_enable_a_policy_that_blocks_current_country(self):
        response = self.login(self.admin_email)
        token = response.json()["token"]
        denied_update = self.client.patch(
            "/api/admin/security/country-access",
            headers={"Authorization": f"Bearer {token}", "CF-IPCountry": "NG"},
            json={"enabled": True, "mode": "allow", "countries": ["GH"]},
        )
        self.assertEqual(denied_update.status_code, 409)

        accepted_update = self.client.patch(
            "/api/admin/security/country-access",
            headers={"Authorization": f"Bearer {token}", "CF-IPCountry": "NG"},
            json={"enabled": True, "mode": "allow", "countries": ["NG", "GH"]},
        )
        self.assertEqual(accepted_update.status_code, 200)
        self.assertEqual(accepted_update.json()["countries"], ["NG", "GH"])

        with SessionLocal() as db:
            audit = db.query(AuditLog).filter_by(
                organization_id=self.organization_id,
                actor_id=self.admin_id,
                action="security.country_access.updated",
            ).one()
            self.assertEqual(audit.details["verified_admin_country"], "NG")

    @unittest.skip("Live WebSocket channels are intentionally disabled in this CMRG stabilization build")
    def test_websocket_country_denial_is_audited(self):
        response = self.login(self.admin_email)
        token = response.json()["token"]

        with self.assertRaises(WebSocketDisconnect):
            with self.client.websocket_connect(
                f"/api/live/{self.organization_id}",
                subprotocols=["cmrg-auth", token],
                headers={"CF-IPCountry": "GH"},
            ) as websocket:
                websocket.receive_text()

        with SessionLocal() as db:
            self.assertTrue(db.query(AuditLog).filter_by(
                organization_id=self.organization_id,
                actor_id=self.admin_id,
                action="auth.country_access.denied",
            ).count())

    def test_temporary_admin_approved_exception_handles_mislocated_ip_and_is_revocable(self):
        admin_response = self.login(self.admin_email)
        admin_token = admin_response.json()["token"]
        expiry = (datetime.now(timezone.utc) + timedelta(days=7)).isoformat()
        exception_url = (
            f"/api/admin/security/country-access/users/{self.enumerator_id}/exception"
        )
        approved = self.client.put(
            exception_url,
            headers={"Authorization": f"Bearer {admin_token}", "CF-IPCountry": "NG"},
            json={
                "expires_at": expiry,
                "reason": "Verified travel and mobile network country mismatch",
            },
        )
        self.assertEqual(approved.status_code, 200)

        self.client.cookies.clear()
        enumerator_response = self.login(self.enumerator_email, "GH")
        self.assertEqual(enumerator_response.status_code, 200, enumerator_response.text)
        enumerator_token = enumerator_response.json()["token"]
        allowed = self.client.get(
            "/api/me",
            headers={"Authorization": f"Bearer {enumerator_token}", "CF-IPCountry": "GH"},
        )
        self.assertEqual(allowed.status_code, 200)

        revoked = self.client.delete(
            exception_url,
            headers={"Authorization": f"Bearer {admin_token}", "CF-IPCountry": "NG"},
        )
        self.assertEqual(revoked.status_code, 200)
        denied = self.client.get(
            "/api/me",
            headers={"Authorization": f"Bearer {enumerator_token}", "CF-IPCountry": "GH"},
        )
        self.assertEqual(denied.status_code, 403)

        with SessionLocal() as db:
            self.assertTrue(db.query(AuditLog).filter_by(
                organization_id=self.organization_id,
                actor_id=self.enumerator_id,
                action="auth.country_access.exception_used",
            ).count())
            self.assertTrue(db.query(AuditLog).filter_by(
                organization_id=self.organization_id,
                actor_id=self.admin_id,
                action="security.country_access.exception.revoked",
            ).count())

    def test_expired_exception_does_not_grant_access(self):
        with SessionLocal() as db:
            db.add(CountryAccessException(
                organization_id=self.organization_id,
                user_id=self.enumerator_id,
                reason="Previously approved network exception",
                expires_at=datetime.now(timezone.utc) - timedelta(minutes=1),
                approved_by=self.admin_id,
            ))
            db.commit()

        rejected = self.login(self.enumerator_email, "GH")
        self.assertEqual(rejected.status_code, 403)

    def test_exception_requires_timezone_and_expires_within_thirty_days(self):
        admin_response = self.login(self.admin_email)
        token = admin_response.json()["token"]
        url = f"/api/admin/security/country-access/users/{self.enumerator_id}/exception"
        headers = {"Authorization": f"Bearer {token}", "CF-IPCountry": "NG"}

        naive_expiry = self.client.put(
            url,
            headers=headers,
            json={
                "expires_at": datetime.now().isoformat(),
                "reason": "Verified travel mismatch",
            },
        )
        distant_expiry = self.client.put(
            url,
            headers=headers,
            json={
                "expires_at": (datetime.now(timezone.utc) + timedelta(days=31)).isoformat(),
                "reason": "Verified travel mismatch",
            },
        )

        self.assertEqual(naive_expiry.status_code, 422)
        self.assertEqual(distant_expiry.status_code, 422)

    @patch("app.main.send_email")
    def test_assignment_notification_uses_central_sender_for_personal_email(self, mock_send):
        assignment = SimpleNamespace(
            id=5,
            status="active",
            target_count=12,
            due_at=None,
        )
        project = SimpleNamespace(name="Synthetic assignment project")
        questionnaire = SimpleNamespace(title="Synthetic field questionnaire")
        enumerator = SimpleNamespace(
            email=self.enumerator_email,
            email_verified=True,
        )

        status = main.send_assignment_notification(
            assignment, project, questionnaire, enumerator,
        )

        self.assertEqual(status, "sent")
        self.assertEqual(mock_send.call_args.args[0], self.enumerator_email)
        self.assertEqual(mock_send.call_args.kwargs["category"], "assignment")
        self.assertIn("Synthetic assignment project", mock_send.call_args.args[1])


if __name__ == "__main__":
    unittest.main()
