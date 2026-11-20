import os
import sys
import tempfile
import unittest
import uuid
from io import BytesIO
from pathlib import Path

_temp_dir = tempfile.TemporaryDirectory(prefix="cmrg-import-tests-")
_temp_path = Path(_temp_dir.name)
os.environ["DATABASE_URL"] = "sqlite:///" + str(_temp_path / "test.sqlite").replace("\\", "/")
os.environ["UPLOAD_DIR"] = str(_temp_path / "uploads")
os.environ["SECRET_KEY"] = "test-import-secret-key-that-is-long-enough"
os.environ["OWNER_EMAIL"] = "owner@example.test"
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from fastapi.testclient import TestClient
from openpyxl import Workbook

from app import main
from app.db import SessionLocal, engine
from app.import_service import parse_import_file, prepare_import_rows
from app.models import AuditLog, Form, FormVersion, Organization, Project, Submission, User


class SubmissionImportTests(unittest.TestCase):
    @classmethod
    def tearDownClass(cls):
        engine.dispose()
        _temp_dir.cleanup()

    def setUp(self):
        main._rate_events.clear()
        with SessionLocal() as db:
            organization = Organization(
                name="Import test workspace",
                slug=f"import-test-{uuid.uuid4().hex}",
            )
            db.add(organization)
            db.flush()
            admin = User(
                organization_id=organization.id,
                full_name="Import Administrator",
                email=f"{uuid.uuid4().hex}@example.test",
                password_hash="unused",
                access_code="654321",
                role="org_admin",
            )
            analyst = User(
                organization_id=organization.id,
                full_name="Data Analyst",
                email=f"{uuid.uuid4().hex}@example.test",
                password_hash="unused",
                access_code="123456",
                role="data_analyst",
            )
            enumerator = User(
                organization_id=organization.id,
                full_name="Field Enumerator",
                email=f"{uuid.uuid4().hex}@example.test",
                password_hash="unused",
                access_code="987654",
                role="enumerator",
            )
            db.add_all([admin, analyst, enumerator])
            db.flush()
            project = Project(
                organization_id=organization.id,
                project_code=f"IMP-{uuid.uuid4().hex[:8]}",
                name="Cement audit import test",
                created_by=admin.id,
            )
            db.add(project)
            db.commit()
            self.organization_id = organization.id
            self.admin_id = admin.id
            self.analyst_id = analyst.id
            self.enumerator_id = enumerator.id
            self.project_id = project.id

        self.active_user_id = self.admin_id
        self.client = TestClient(main.app)
        main.app.dependency_overrides[main.current_user] = self._current_user

    def tearDown(self):
        self.client.close()
        main.app.dependency_overrides.pop(main.current_user, None)

    def _current_user(self):
        with SessionLocal() as db:
            return db.get(User, self.active_user_id)

    def test_import_repairs_validated_blank_cells_and_flags_source_quality(self):
        content = (
            "Submission Date,Start Time,End Time,Username,Duration,audio1,audio2,"
            "INTERVIEWER’S NAME,Interviewer's Phone Number,State,Region,"
            "Select the state for the outlet,Retailer's Code,GP-Latitude,"
            "GP-Longitude,GP-Accuracy,KEY\n"
            "18-NOV-2026 12:31:55,18-NOV-2026 12:12:04,18-NOV-2026 12:15:23,"
            "RA110C26 (not yet authenticated),199,https://surveycto.com demo,"
            "09022762737,OSUN,South West,OSUN,R-TEST001,7.5397638,4.5749789,"
            "500,uuid:test-001\n"
            "18-NOV-2026 12:45:22,18-NOV-2026 12:38:58,18-NOV-2026 12:45:19,"
            "field-user,381,local-demo-audio/row-2/audio1.wav,"
            "local-demo-audio/row-2/audio2.wav,Field Interviewer,09022762737,"
            "OSUN,South West,OSUN,R-TEST002,7.5324141,4.5741283,19.9,uuid:test-002\n"
        ).encode()
        headers, rows = parse_import_file("sample.csv", content)
        schema, prepared, mapped, scrubbed = prepare_import_rows(
            headers, rows, 42, 100,
        )

        self.assertEqual(len(prepared), 2)
        self.assertTrue(rows[0].alignment_repaired)
        self.assertEqual(scrubbed, 1)
        self.assertEqual(prepared[0].answers["audio2"], "")
        self.assertEqual(prepared[0].answers["interviewer_s_phone_number"], "09022762737")
        self.assertEqual(prepared[0].answers["retailer_s_code"], "R-TEST001")
        self.assertTrue(prepared[0].answers["audio1"].startswith("local-demo-audio/"))
        self.assertNotIn("surveycto.com", str(prepared[0].answers))
        self.assertIn("gps_accuracy_over_policy_limit", prepared[0].quality_flags)
        self.assertIn("unverified_import_username", prepared[0].quality_flags)
        self.assertIn("missing_audio_reference_audio2", prepared[0].quality_flags)
        self.assertEqual(mapped["region"], "region")
        self.assertEqual(schema["fields"][0]["label"], "Submission Date")

    def test_clustered_coordinates_flag_all_rows(self):
        content = (
            "Retailer's Code,GP-Latitude,GP-Longitude,KEY\n"
            "R-IM060,5.4278898237729925,7.0954000577330589,uuid:one\n"
            "R-IM066,5.4278898,7.0954,uuid:two\n"
        ).encode()
        headers, rows = parse_import_file("cluster.csv", content)
        _, prepared, _, _ = prepare_import_rows(headers, rows, 7, 100)
        self.assertTrue(all(
            "clustered_gps_coordinates" in row.quality_flags
            for row in prepared
        ))

    def test_xlsx_upload_parser_reads_first_sheet(self):
        workbook = Workbook()
        sheet = workbook.active
        sheet.append(["State", "Retailer's Code", "GP-Latitude", "GP-Longitude"])
        sheet.append(["LAGOS", "R-LG001", 6.5, 3.4])
        content = BytesIO()
        workbook.save(content)

        headers, rows = parse_import_file("sample.xlsx", content.getvalue())

        self.assertEqual(len(headers), 4)
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0].cells[0], "LAGOS")

    def test_authorized_import_is_idempotent_and_audited(self):
        content = (
            "Submission Date,Username,Duration,audio1,audio2,State,Region,"
            "Retailer's Code,GP-Latitude,GP-Longitude,GP-Accuracy,KEY\n"
            "20-NOV-2026 10:00:00,field-user,120,local-demo-audio/one.wav,,"
            "LAGOS,Lagos,R-LG148,6.7190623,3.4023109,4.8,uuid:row-one\n"
        ).encode()
        upload = {"file": ("sample.csv", content, "text/csv")}
        first = self.client.post(
            f"/api/projects/{self.project_id}/submissions/import",
            files=upload,
        )
        self.assertEqual(first.status_code, 200, first.text)
        self.assertEqual(first.json()["imported_count"], 1)
        self.assertEqual(first.json()["duplicate_count"], 0)

        second = self.client.post(
            f"/api/projects/{self.project_id}/submissions/import",
            files=upload,
        )
        self.assertEqual(second.status_code, 200, second.text)
        self.assertEqual(second.json()["imported_count"], 0)
        self.assertEqual(second.json()["duplicate_count"], 1)

        summary = self.client.get(
            "/api/analysis/executive-summary",
            params={"project_id": self.project_id},
        )
        self.assertEqual(summary.status_code, 200, summary.text)
        self.assertEqual(summary.json()["regional_distribution"], [
            {"label": "Lagos", "count": 1},
        ])
        self.assertEqual(summary.json()["state_distribution"], [
            {"label": "LAGOS", "count": 1},
        ])
        self.assertEqual(summary.json()["outlet_type_counts"], [
            {"label": "Retailer", "count": 1},
        ])
        self.assertEqual(summary.json()["unpopulated_audio_fields"], ["audio2"])

        map_data = self.client.get(
            "/api/situation-room/map-data",
            params={"project_id": self.project_id, "hours": 168},
        )
        self.assertEqual(map_data.status_code, 200, map_data.text)
        self.assertEqual(map_data.json()["interviews"][0]["outlet_code"], "R-LG148")
        self.assertEqual(map_data.json()["interviews"][0]["state"], "LAGOS")
        self.assertFalse(map_data.json()["interviews"][0]["can_message_enumerator"])

        self.active_user_id = self.admin_id
        default_forms = self.client.get("/api/forms")
        self.assertEqual(default_forms.status_code, 200, default_forms.text)
        self.assertFalse(any(
            item["id"] == first.json()["form_id"]
            for item in default_forms.json()
        ))
        analysis_forms = self.client.get("/api/forms?include_imported=true")
        self.assertEqual(analysis_forms.status_code, 200, analysis_forms.text)
        self.assertTrue(any(
            item["id"] == first.json()["form_id"]
            for item in analysis_forms.json()
        ))

        self.active_user_id = self.enumerator_id
        available_forms = self.client.get("/api/forms")
        self.assertEqual(available_forms.status_code, 200, available_forms.text)
        self.assertFalse(any(
            item["id"] == first.json()["form_id"]
            for item in available_forms.json()
        ))

        with SessionLocal() as db:
            submission = db.query(Submission).filter_by(
                organization_id=self.organization_id,
            ).one()
            form = db.get(Form, submission.form_id)
            version = db.get(FormVersion, submission.form_version_id)
            actions = db.query(AuditLog.action).filter_by(
                organization_id=self.organization_id,
                action="submission.imported",
            ).all()
            self.assertEqual(form.project_id, self.project_id)
            self.assertEqual(version.schema["fields"][0]["name"], "submission_date")
            self.assertEqual(submission.answers["retailer_s_code"], "R-LG148")
            self.assertEqual(len(actions), 2)

    def test_enumerator_cannot_import_submission_files(self):
        self.active_user_id = self.enumerator_id
        response = self.client.post(
            f"/api/projects/{self.project_id}/submissions/import",
            files={"file": ("empty.csv", b"State\nLAGOS\n", "text/csv")},
        )
        self.assertEqual(response.status_code, 403, response.text)


if __name__ == "__main__":
    unittest.main()
