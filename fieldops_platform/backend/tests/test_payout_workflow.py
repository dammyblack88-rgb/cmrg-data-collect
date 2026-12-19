"""Payout approval, bank-detail privacy and export-stability tests."""
import csv
import io
import os
import sys
import tempfile
import unittest
import uuid
from pathlib import Path

import pyreadstat

_temp_dir = tempfile.TemporaryDirectory(prefix="cmrg-payout-tests-")
_temp_path = Path(_temp_dir.name)
# Set CMRG_TEST_DATABASE_URL to run this module against a migrated PostgreSQL schema.
os.environ["DATABASE_URL"] = os.environ.get("CMRG_TEST_DATABASE_URL") or (
    "sqlite:///" + str(_temp_path / "test.sqlite").replace("\\", "/")
)
os.environ["UPLOAD_DIR"] = str(_temp_path / "uploads")
os.environ["SECRET_KEY"] = "test-payout-secret-key-that-is-long-enough"
os.environ["OWNER_EMAIL"] = "owner@example.test"
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from fastapi.testclient import TestClient

from app import main
from app.db import SessionLocal, engine
from app.models import (
    CmrClient, FieldOverride, Form, FormVersion, Organization, PayoutItem,
    Project, Study, Submission, User, Wave,
)

ACCOUNT = "0123456789"


class PayoutWorkflowTests(unittest.TestCase):
    @classmethod
    def tearDownClass(cls):
        engine.dispose()
        _temp_dir.cleanup()

    def _user(self, db, org, role, name):
        user = User(
            organization_id=org.id, full_name=name,
            email=f"{uuid.uuid4().hex}@example.test", password_hash="unused",
            access_code=uuid.uuid4().hex[:6], role=role,
        )
        db.add(user)
        db.flush()
        return user

    def setUp(self):
        main._rate_events.clear()
        with SessionLocal() as db:
            org = Organization(name="Payout workspace", slug=f"pay-{uuid.uuid4().hex}")
            db.add(org)
            db.flush()
            self.org_id = org.id
            self.finance = self._user(db, org, "finance", "Finance One").id
            self.admin_a = self._user(db, org, "org_admin", "Admin A").id
            self.admin_b = self._user(db, org, "org_admin", "Admin B").id
            self.supervisor = self._user(db, org, "supervisor", "Supervisor").id
            self.analyst = self._user(db, org, "data_analyst", "Analyst").id
            self.enum1 = self._user(db, org, "enumerator", "Enum One").id
            self.enum2 = self._user(db, org, "enumerator", "Enum Two").id
            client = CmrClient(organization_id=org.id, code="C1", name="Client")
            db.add(client); db.flush()
            study = Study(organization_id=org.id, client_id=client.id, study_code="ST1", name="Study")
            db.add(study); db.flush()
            self.wave = Wave(organization_id=org.id, study_id=study.id, wave_code="W1", name="W1", rate_per_submission_ngn=1500)
            self.zero_wave = Wave(organization_id=org.id, study_id=study.id, wave_code="W0", name="W0", rate_per_submission_ngn=0)
            db.add_all([self.wave, self.zero_wave]); db.flush()
            project = Project(organization_id=org.id, project_code=f"P-{uuid.uuid4().hex[:6]}", name="P", created_by=self.admin_a, wave_id=self.wave.id)
            db.add(project); db.flush()
            form = Form(organization_id=org.id, title="F", schema={"schema_version": 1, "fields": [], "groups": []}, project_id=project.id, active=True)
            db.add(form); db.flush()
            version = FormVersion(form_id=form.id, version_number=1, title="F v1", schema={"fields": [
                {"name": "zeta", "type": "text"}, {"name": "alpha", "type": "text"}, {"name": "latitude", "type": "text"},
            ]})
            db.add(version); db.flush()
            self.project_id, self.form_id, self.version_id = project.id, form.id, version.id
            self.wave_id, self.zero_wave_id = self.wave.id, self.zero_wave.id
            self.sub_ids = []
            for i, (enum_id, status) in enumerate([(self.enum1, "approved"), (self.enum1, "approved"), (self.enum2, "approved"), (self.enum2, "pending")]):
                sub = Submission(
                    organization_id=org.id, project_id=project.id, form_id=form.id, form_version_id=version.id,
                    enumerator_id=enum_id, instance_id=f"inst-{uuid.uuid4().hex}", review_status=status,
                    answers={"alpha": "=HYPERLINK(\"http://evil\")" if i == 0 else "ok", "zeta": "z", "latitude": "lat-answer"},
                )
                db.add(sub); db.flush()
                self.sub_ids.append(sub.id)
            db.commit()
        self.active = self.finance
        self.client = TestClient(main.app)
        main.app.dependency_overrides[main.current_user] = self._current

    def tearDown(self):
        self.client.close()
        main.app.dependency_overrides.pop(main.current_user, None)

    def _current(self):
        with SessionLocal() as db:
            return db.get(User, self.active)

    def _as(self, user_id):
        self.active = user_id

    def _bank(self, enum_id, number=ACCOUNT):
        self._as(self.finance)
        return self.client.put(f"/api/enumerators/{enum_id}/bank-details", json={
            "bank_name": "Example Bank", "bank_code": "058", "account_number": number, "account_name": "Test Person"})

    def _batch(self):
        self._as(self.finance)
        return self.client.post("/api/payout-batches", json={"wave_id": self.wave_id})

    # ---- batch creation
    def test_batch_requires_wave_with_a_rate(self):
        self._as(self.finance)
        self.assertEqual(self.client.post("/api/payout-batches", json={}).status_code, 422)
        self.assertEqual(self.client.post("/api/payout-batches", json={"wave_id": self.zero_wave_id}).status_code, 422)
        self.assertEqual(self.client.post("/api/payout-batches", json={"wave_id": 99999}).status_code, 404)

    def test_batch_includes_only_approved_submissions_once(self):
        res = self._batch()
        self.assertEqual(res.status_code, 200, res.text)
        body = res.json()
        self.assertEqual((body["item_count"], body["total_ngn"], body["status"]), (3, 4500, "pending_approval"))
        again = self._batch()  # nothing left to pay: no empty batch, no double pay
        self.assertEqual(again.status_code, 409)

    def test_duplicates_are_excluded(self):
        with SessionLocal() as db:
            db.get(Submission, self.sub_ids[1]).duplicate_of = self.sub_ids[0]
            db.commit()
        self.assertEqual(self._batch().json()["item_count"], 2)

    # ---- two-person approval
    def test_creator_cannot_approve_and_only_admins_can(self):
        batch_id = self._batch().json()["id"]
        self._as(self.finance)
        self.assertEqual(self.client.post(f"/api/payout-batches/{batch_id}/approve").status_code, 403)
        self._as(self.admin_a)
        ok = self.client.post(f"/api/payout-batches/{batch_id}/approve")
        self.assertEqual(ok.status_code, 200)
        self.assertEqual(ok.json()["status"], "approved")
        self.assertEqual(self.client.post(f"/api/payout-batches/{batch_id}/approve").status_code, 409)

    def test_admin_who_created_batch_cannot_self_approve(self):
        self._as(self.admin_a)
        batch_id = self.client.post("/api/payout-batches", json={"wave_id": self.wave_id}).json()["id"]
        self.assertEqual(self.client.post(f"/api/payout-batches/{batch_id}/approve").status_code, 403)
        self._as(self.admin_b)
        self.assertEqual(self.client.post(f"/api/payout-batches/{batch_id}/approve").status_code, 200)

    def test_cannot_pay_or_export_before_approval(self):
        batch_id = self._batch().json()["id"]
        self._bank(self.enum1); self._bank(self.enum2, "0987654321")
        item_id = self.client.get(f"/api/payout-batches/{batch_id}").json()["items"][0]["id"]
        self.assertEqual(self.client.post(f"/api/payout-items/{item_id}/mark-paid", json={"payment_reference": "R1"}).status_code, 409)
        self.assertEqual(self.client.get(f"/api/payout-batches/{batch_id}/export.csv").status_code, 409)

    # ---- item state machine
    def _approved_batch(self):
        batch_id = self._batch().json()["id"]
        self._as(self.admin_a)
        self.client.post(f"/api/payout-batches/{batch_id}/approve")
        self._as(self.finance)
        return batch_id, self.client.get(f"/api/payout-batches/{batch_id}").json()["items"]

    def test_payout_tracker_shows_paid_unpaid_and_held_people(self):
        self._bank(self.enum1)
        batch_id, items = self._approved_batch()
        first = next(item for item in items if item["enumerator_id"] == self.enum1)
        second = next(item for item in items if item["enumerator_id"] == self.enum2)
        mark_paid = self.client.post(
            f"/api/payout-items/{first['id']}/mark-paid",
            json={"payment_reference": "TRACKER-REF"},
        )
        self.assertEqual(mark_paid.status_code, 200)
        hold = self.client.post(
            f"/api/payout-items/{second['id']}/hold",
            json={"reason": "Account verification"},
        )
        self.assertEqual(hold.status_code, 200)

        tracker = self.client.get(
            f"/api/payout-tracker?project_id={self.project_id}",
        )
        self.assertEqual(tracker.status_code, 200, tracker.text)
        people = {row["enumerator_id"]: row for row in tracker.json()["people"]}
        enum1 = people[self.enum1]
        enum2 = people[self.enum2]
        self.assertGreaterEqual(enum1["paid_count"], 1)
        self.assertEqual(enum1["last_payment_reference"], "TRACKER-REF")
        self.assertEqual(enum1["account_number_last4"], "6789")
        self.assertGreaterEqual(enum2["held_count"], 1)
        self.assertGreaterEqual(enum2["unpaid_count"], 0)

        paid_only = self.client.get("/api/payout-tracker?status=paid")
        self.assertEqual(paid_only.status_code, 200)
        self.assertIn(self.enum1, {row["enumerator_id"] for row in paid_only.json()["people"]})
        invalid = self.client.get("/api/payout-tracker?status=unknown")
        self.assertEqual(invalid.status_code, 422)

    def test_paid_items_are_immutable_and_held_items_need_release(self):
        batch_id, items = self._approved_batch()
        first, second = items[0]["id"], items[1]["id"]
        self.assertEqual(self.client.post(f"/api/payout-items/{first}/mark-paid", json={"payment_reference": "  REF-1 "}).json()["payment_reference"], "REF-1")
        self.assertEqual(self.client.post(f"/api/payout-items/{first}/mark-paid", json={"payment_reference": "REF-2"}).status_code, 409)
        self.assertEqual(self.client.post(f"/api/payout-items/{first}/hold", json={"reason": "oops"}).status_code, 409)
        self.assertEqual(self.client.post(f"/api/payout-items/{second}/hold", json={"reason": "audio query"}).status_code, 200)
        self.assertEqual(self.client.post(f"/api/payout-items/{second}/mark-paid", json={"payment_reference": "R"}).status_code, 409)
        self.assertEqual(self.client.post(f"/api/payout-items/{second}/release").status_code, 200)
        self.assertEqual(self.client.post(f"/api/payout-items/{second}/mark-paid", json={"payment_reference": "R"}).status_code, 200)

    def test_batch_completes_when_every_item_is_paid(self):
        batch_id, items = self._approved_batch()
        for item in items:
            res = self.client.post(f"/api/payout-items/{item['id']}/mark-paid", json={"payment_reference": "BULK-1"})
        self.assertEqual(res.json()["batch_status"], "completed")
        self.assertEqual(self.client.get(f"/api/payout-batches/{batch_id}/export.csv").status_code, 409)

    # ---- bank export
    def test_export_aggregates_per_enumerator_with_correct_counts(self):
        self._bank(self.enum1); self._bank(self.enum2, "0987654321")
        batch_id, _ = self._approved_batch()
        res = self.client.get(f"/api/payout-batches/{batch_id}/export.csv")
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.headers["cache-control"], "no-store")
        rows = list(csv.DictReader(io.StringIO(res.text)))
        by_account = {r["account_number"]: r for r in rows}
        self.assertEqual(len(rows), 2)
        self.assertEqual((by_account[ACCOUNT]["amount_ngn"], by_account[ACCOUNT]["approved_count"]), ("3000", "2"))
        self.assertEqual((by_account["0987654321"]["amount_ngn"], by_account["0987654321"]["approved_count"]), ("1500", "1"))
        self.assertEqual(by_account[ACCOUNT]["study_code"], "ST1")

    def test_export_refuses_to_drop_enumerators_without_bank_details(self):
        self._bank(self.enum1)
        batch_id, _ = self._approved_batch()
        res = self.client.get(f"/api/payout-batches/{batch_id}/export.csv")
        self.assertEqual(res.status_code, 409)
        self.assertEqual(res.json()["detail"]["enumerator_ids"], [self.enum2])

    def test_export_neutralises_spreadsheet_formulas(self):
        self._as(self.finance)
        self.client.put(f"/api/enumerators/{self.enum1}/bank-details", json={
            "bank_name": "Example Bank", "bank_code": "058", "account_number": ACCOUNT, "account_name": "=cmd|' /C calc'!A0"})
        self._bank(self.enum2, "0987654321")
        self.client.put(f"/api/enumerators/{self.enum1}/bank-details", json={
            "bank_name": "Example Bank", "bank_code": "058", "account_number": ACCOUNT, "account_name": "=cmd|' /C calc'!A0"})
        batch_id, _ = self._approved_batch()
        text = self.client.get(f"/api/payout-batches/{batch_id}/export.csv").text
        self.assertIn("'=cmd", text)
        self.assertNotIn(",=cmd", text)

    def test_every_money_event_is_visible_in_the_admin_audit_log(self):
        from app.models import AdminAuditLog
        self._bank(self.enum1); self._bank(self.enum2, "0987654321")
        batch_id, items = self._approved_batch()
        self.client.post(f"/api/payout-items/{items[0]['id']}/hold", json={"reason": "check"})
        self.client.post(f"/api/payout-items/{items[0]['id']}/release")
        self.client.post(f"/api/payout-items/{items[0]['id']}/mark-paid", json={"payment_reference": "R1"})
        self.client.get(f"/api/payout-batches/{batch_id}/export.csv")
        with SessionLocal() as db:
            seen = {r.action for r in db.query(AdminAuditLog).filter_by(organization_id=self.org_id).all()}
            text = " ".join(str(r.details) for r in db.query(AdminAuditLog).filter_by(organization_id=self.org_id).all())
        for action in ("enumerator.bank_details.updated", "payout_batch.created", "payout_batch.approved",
                       "payout_item.held", "payout_item.released", "payout_item.paid", "payout_batch.exported"):
            self.assertIn(action, seen)
        self.assertNotIn(ACCOUNT, text)  # last 4 digits only, never the number

    # ---- privacy / RBAC
    def test_non_finance_roles_cannot_touch_money_endpoints(self):
        self._bank(self.enum1)
        batch_id = self._batch().json()["id"]
        for role_id in (self.enum1, self.supervisor, self.analyst):
            self._as(role_id)
            self.assertEqual(self.client.get("/api/payout-batches").status_code, 403)
            self.assertEqual(self.client.get(f"/api/payout-batches/{batch_id}").status_code, 403)
            self.assertEqual(self.client.get(f"/api/payout-batches/{batch_id}/export.csv").status_code, 403)
            self.assertEqual(self.client.get(f"/api/enumerators/{self.enum1}/bank-details").status_code, 403)
            self.assertEqual(self.client.put(f"/api/enumerators/{self.enum1}/bank-details", json={
                "bank_name": "B", "bank_code": "1", "account_number": ACCOUNT, "account_name": "Xx"}).status_code, 403)
            self.assertEqual(self.client.post("/api/payout-batches", json={"wave_id": self.wave_id}).status_code, 403)
        self._as(self.finance)  # finance cannot approve: that is the second signature
        self.assertEqual(self.client.post(f"/api/payout-batches/{batch_id}/approve").status_code, 403)

    def test_account_number_never_echoed_or_leaked_to_other_roles(self):
        res = self._bank(self.enum1)
        self.assertEqual(res.status_code, 200)
        self.assertNotIn(ACCOUNT, res.text)
        self.assertEqual(res.json()["account_number_last4"], "6789")
        self.assertNotIn(ACCOUNT, self.client.get(f"/api/enumerators/{self.enum1}/bank-details").text)
        for role_id in (self.supervisor, self.analyst, self.enum1):
            self._as(role_id)
            for path in ("/api/submissions", "/api/submissions/export.csv", "/api/submissions/export.raw.csv", "/api/submissions/export.json"):
                res = self.client.get(path)
                self.assertNotIn(ACCOUNT, res.text, f"{path} leaked a bank account to role id {role_id}")

    def test_bank_details_validate_account_number(self):
        self._as(self.finance)
        res = self.client.put(f"/api/enumerators/{self.enum1}/bank-details", json={
            "bank_name": "B", "bank_code": "058", "account_number": "12ab", "account_name": "Test"})
        self.assertEqual(res.status_code, 422)

    # ---- raw / cleaned exports
    def test_raw_export_is_formula_safe_and_metadata_not_overwritten(self):
        self._as(self.analyst)
        res = self.client.get("/api/submissions/export.raw.csv")
        self.assertEqual(res.status_code, 200)
        rows = list(csv.DictReader(io.StringIO(res.text)))
        self.assertTrue(any(r["alpha"].startswith("'=HYPERLINK") for r in rows))
        self.assertTrue(all(r["answer_latitude"] == "lat-answer" for r in rows))
        self.assertTrue(all(r["latitude"] == "" for r in rows))  # real GPS column untouched

    def test_pinned_version_orders_columns_by_questionnaire(self):
        self._as(self.analyst)
        res = self.client.get(f"/api/submissions/export.raw.csv?form_version_id={self.version_id}")
        header = next(csv.reader(io.StringIO(res.text)))
        tail = header[len(main._EXPORT_METADATA_COLUMNS):]
        self.assertEqual(tail, ["zeta", "alpha", "answer_latitude"])
        self.assertEqual(self.client.get("/api/submissions/export.raw.csv?form_version_id=424242").status_code, 404)

    def test_cleaned_export_applies_overrides_raw_does_not(self):
        with SessionLocal() as db:
            db.add(FieldOverride(submission_id=self.sub_ids[2], question_code="zeta", old_value="z", new_value="fixed", reason="verified", edited_by=self.admin_a))
            db.commit()
        self._as(self.analyst)
        raw = list(csv.DictReader(io.StringIO(self.client.get("/api/submissions/export.raw.csv").text)))
        clean = list(csv.DictReader(io.StringIO(self.client.get("/api/submissions/export.cleaned.csv").text)))
        self.assertNotIn("fixed", [r["zeta"] for r in raw])
        self.assertIn("fixed", [r["zeta"] for r in clean])

    def test_spss_and_stata_exports_are_filtered_and_audited(self):
        self._as(self.analyst)
        for extension, reader in (
            ("sav", pyreadstat.read_sav),
            ("dta", pyreadstat.read_dta),
        ):
            response = self.client.get(
                f"/api/submissions/export.{extension}"
                f"?project_id={self.project_id}&review_status=approved",
            )
            self.assertEqual(response.status_code, 200, response.text)
            self.assertEqual(
                response.headers["content-disposition"],
                f'attachment; filename="field-submissions.{extension}"',
            )
            with tempfile.TemporaryDirectory() as directory:
                path = Path(directory) / f"export.{extension}"
                path.write_bytes(response.content)
                dataframe, _ = reader(str(path))
            self.assertEqual(len(dataframe), 3)
            self.assertEqual(
                set(dataframe[f"f{self.form_id}_alpha"].astype(str)),
                {'=HYPERLINK("http://evil")', "ok"},
            )
            self.assertEqual(
                set(dataframe[f"f{self.form_id}_latitude"].astype(str)),
                {"lat-answer"},
            )
            with SessionLocal() as db:
                audit = db.query(main.AuditLog).filter_by(
                    organization_id=self.org_id,
                    action="submission.exported",
                    resource_id=extension,
                ).order_by(main.AuditLog.id.desc()).first()
                self.assertIsNotNone(audit)
                self.assertEqual(audit.details["format"], extension)
                self.assertEqual(audit.details["record_count"], 3)

    def test_empty_export_keeps_full_header(self):
        self._as(self.analyst)
        res = self.client.get("/api/submissions/export.raw.csv?project_id=987654")
        self.assertEqual(next(csv.reader(io.StringIO(res.text))), main._EXPORT_METADATA_COLUMNS)


    # ---- the chain that feeds payouts: client -> study -> wave -> project
    def test_client_study_wave_project_chain_end_to_end(self):
        with SessionLocal() as db:
            pm = self._user(db, db.get(Organization, self.org_id), "research_manager", "PM")
            db.commit(); pm_id = pm.id
        self._as(pm_id)
        client = self.client.post("/api/clients", json={"code": "ACME", "name": " Acme Ltd "})
        self.assertEqual(client.status_code, 201); self.assertEqual(client.json()["name"], "Acme Ltd")
        self.assertEqual(self.client.post("/api/clients", json={"code": "ACME", "name": "Dup"}).status_code, 409)
        self.assertEqual(self.client.post("/api/clients", json={"code": "bad code!", "name": "x"}).status_code, 422)
        study = self.client.post("/api/studies", json={"client_id": client.json()["id"], "study_code": "S9", "name": "Nine"}).json()
        wave = self.client.post(f"/api/studies/{study['id']}/waves", json={"wave_code": "W9", "name": "Wave nine", "rate_per_submission_ngn": 2000}).json()
        self.assertEqual(self.client.post(f"/api/studies/{study['id']}/waves", json={"wave_code": "W8", "name": "x", "rate_per_submission_ngn": "lots"}).status_code, 422)
        self.assertEqual(self.client.put(f"/api/projects/{self.project_id}/wave", json={"wave_id": wave["id"]}).status_code, 200)
        self.assertEqual(self.client.put(f"/api/projects/{self.project_id}/wave", json={"wave_id": 424242}).status_code, 404)
        # finance can read the structure but not change it
        self._as(self.finance)
        listing = self.client.get("/api/studies").json()
        self.assertIn("W9", [w["wave_code"] for st in listing for w in st["waves"]])
        self.assertEqual(self.client.post("/api/clients", json={"code": "X1", "name": "n"}).status_code, 403)
        self.assertEqual(self.client.put(f"/api/projects/{self.project_id}/wave", json={"wave_id": wave["id"]}).status_code, 403)
        # the project is now paid at the new wave's rate
        batch = self.client.post("/api/payout-batches", json={"wave_id": wave["id"]}).json()
        self.assertEqual((batch["item_count"], batch["total_ngn"]), (3, 6000))
        # once payouts exist the project cannot be moved to a different wave
        self._as(pm_id)
        self.assertEqual(self.client.put(f"/api/projects/{self.project_id}/wave", json={"wave_id": self.wave_id}).status_code, 409)
        self.assertEqual(self.client.put(f"/api/projects/{self.project_id}/wave", json={"wave_id": None}).status_code, 409)
        self.assertEqual(self.client.put(f"/api/projects/{self.project_id}/wave", json={"wave_id": wave["id"]}).status_code, 200)  # no-op is fine

    def test_study_and_roster_endpoints_are_role_gated(self):
        for uid in (self.enum1, self.supervisor, self.analyst):
            self._as(uid)
            self.assertEqual(self.client.get("/api/studies").status_code, 403)
            self.assertEqual(self.client.get("/api/clients").status_code, 403)
            self.assertEqual(self.client.get("/api/finance/enumerators").status_code, 403)

    def test_finance_roster_shows_bank_status_only(self):
        self._bank(self.enum1)
        roster = self.client.get("/api/finance/enumerators")
        self.assertNotIn(ACCOUNT, roster.text)
        flags = {r["id"]: r["has_bank_details"] for r in roster.json()}
        self.assertEqual((flags[self.enum1], flags[self.enum2]), (True, False))

    @unittest.skipUnless(os.environ.get("CMRG_TEST_DATABASE_URL"), "needs PostgreSQL (CMRG_TEST_DATABASE_URL)")
    def test_concurrent_batches_never_pay_a_submission_twice(self):
        from concurrent.futures import ThreadPoolExecutor
        with SessionLocal() as db:
            org_id = self.org_id
            for _ in range(150):
                db.add(Submission(
                    organization_id=org_id, project_id=self.project_id, form_id=self.form_id,
                    form_version_id=self.version_id, enumerator_id=self.enum1,
                    instance_id=f"bulk-{uuid.uuid4().hex}", review_status="approved", answers={},
                ))
            db.commit()
            eligible = db.query(Submission).filter_by(organization_id=org_id, review_status="approved").count()

        def create():
            with TestClient(main.app) as client:
                return client.post("/api/payout-batches", json={"wave_id": self.wave_id}).status_code

        with ThreadPoolExecutor(max_workers=8) as pool:
            codes = list(pool.map(lambda _: create(), range(8)))
        self.assertTrue(set(codes) <= {200, 409}, codes)
        self.assertGreaterEqual(codes.count(200), 1)
        with SessionLocal() as db:
            items = db.query(PayoutItem).filter_by(organization_id=self.org_id).all()
        self.assertEqual(len(items), eligible)
        self.assertEqual(len({i.submission_id for i in items}), eligible)  # no submission twice


if __name__ == "__main__":
    unittest.main()
