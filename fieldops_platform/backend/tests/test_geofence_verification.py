import os
import sys
import tempfile
import base64
import hashlib
import csv
import secrets
import sqlite3
import tarfile
import unittest
import uuid
import zipfile
from io import BytesIO, StringIO
from datetime import datetime, timedelta, timezone
from pathlib import Path
from urllib.parse import parse_qs, urlparse
from unittest.mock import AsyncMock, Mock, patch

import pandas as pd
from openpyxl import load_workbook

_temp_dir = tempfile.TemporaryDirectory(prefix="cmrg-geofence-tests-")
_temp_path = Path(_temp_dir.name)
os.environ["DATABASE_URL"] = "sqlite:///" + str(_temp_path / "test.sqlite").replace("\\", "/")
os.environ["UPLOAD_DIR"] = str(_temp_path / "uploads")
os.environ["SECRET_KEY"] = "test-geofence-secret-key-that-is-long-enough"
os.environ["OWNER_EMAIL"] = "owner@example.test"
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from fastapi.testclient import TestClient
from starlette.websockets import WebSocketDisconnect

from app import main
main.settings.upload_dir = str(_temp_path / "uploads")
Path(main.settings.upload_dir).mkdir(parents=True, exist_ok=True)
from app.db import SessionLocal, engine
from app.backup_crypto import BACKUP_MAGIC, decode_backup_key, decrypt_backup
from app.backup_restore import restore_encrypted_backup
from app.models import AdminAuditLog, Assignment, AuditLog, FieldIncident, Form, FormVersion, IdentityVerification, QuestionnaireDraft, LocationPing, MediaAsset, Organization, Project, ProjectMembership, Submission, User, MessengerMessage
from app.questionnaire_schema import validate_questionnaire_schema
from sqlalchemy.engine import URL


class GeofenceSubmissionTests(unittest.TestCase):
    @classmethod
    def tearDownClass(cls):
        engine.dispose()
        _temp_dir.cleanup()

    def setUp(self):
        main._rate_events.clear()
        with SessionLocal() as db:
            organization = Organization(name="Test workspace", slug=f"test-{uuid.uuid4().hex}")
            db.add(organization)
            db.flush()
            user = User(
                organization_id=organization.id,
                full_name="Test Enumerator",
                email=f"{uuid.uuid4().hex}@example.test",
                password_hash="unused",
                access_code="123456",
                role="enumerator",
            )
            admin = User(
                organization_id=organization.id,
                full_name="Test Administrator",
                email=f"{uuid.uuid4().hex}@example.test",
                password_hash="unused",
                access_code="654321",
                role="org_admin",
            )
            reviewer = User(
                organization_id=organization.id,
                full_name="Test Reviewer",
                email=f"{uuid.uuid4().hex}@example.test",
                password_hash="unused",
                access_code="987654",
                role="supervisor",
            )
            researcher = User(
                organization_id=organization.id,
                full_name="Test Researcher",
                email=f"{uuid.uuid4().hex}@example.test",
                password_hash="unused",
                access_code="456789",
                role="researcher",
            )
            db.add_all([user, admin, reviewer, researcher])
            db.flush()
            project = Project(
                organization_id=organization.id,
                project_code=f"TEST-{uuid.uuid4().hex[:8]}",
                name="Geofence test project",
                created_by=admin.id,
            )
            db.add(project)
            db.flush()
            form = Form(
                organization_id=organization.id,
                title="Geofenced survey",
                schema={"fields": [{"name": "response", "label": "Response", "type": "text", "required": True}], "groups": []},
                geofence_enabled=True,
                target_lat=6.5,
                target_lon=3.4,
                radius_m=500,
            )
            db.add(form)
            db.flush()
            form_version = FormVersion(
                form_id=form.id,
                version_number=1,
                title=form.title,
                schema=form.schema,
                created_by=admin.id,
            )
            db.add(form_version)
            db.flush()
            db.add(Assignment(
                organization_id=organization.id,
                project_id=project.id,
                form_id=form.id,
                form_version_id=form_version.id,
                enumerator_id=user.id,
                assigned_by=admin.id,
                status="active",
            ))
            db.commit()
            self.organization_id = organization.id
            self.user_id = user.id
            self.admin_id = admin.id
            self.reviewer_id = reviewer.id
            self.researcher_id = researcher.id
            self.form_id = form.id
            self.project_id = project.id

        self.client = TestClient(main.app)
        main.app.dependency_overrides[main.current_user] = self._current_user

    def tearDown(self):
        self.client.close()
        main.app.dependency_overrides.pop(main.current_user, None)

    def _current_user(self):
        with SessionLocal() as db:
            return db.get(User, self.user_id)

    def _current_admin(self):
        with SessionLocal() as db:
            return db.get(User, self.admin_id)

    def _current_reviewer(self):
        with SessionLocal() as db:
            return db.get(User, self.reviewer_id)

    def _current_researcher(self):
        with SessionLocal() as db:
            return db.get(User, self.researcher_id)

    def _payload(self, **overrides):
        payload = {
            "form_id": self.form_id,
            "instance_id": str(uuid.uuid4()),
            "answers": {"response": "ok"},
            "latitude": 6.5,
            "longitude": 3.4,
            "gps_accuracy": 10,
            "gps_captured_at": datetime.now(timezone.utc).isoformat(),
        }
        payload.update(overrides)
        return payload

    def _assign_form_version(self, form_id, version_id):
        with SessionLocal() as db:
            assignment = db.query(Assignment).filter_by(
                organization_id=self.organization_id,
                project_id=self.project_id,
                form_id=form_id,
                enumerator_id=self.user_id,
            ).first()
            if assignment is None:
                assignment = Assignment(
                    organization_id=self.organization_id,
                    project_id=self.project_id,
                    form_id=form_id,
                    enumerator_id=self.user_id,
                    assigned_by=self.admin_id,
                )
                db.add(assignment)
            assignment.form_version_id = version_id
            assignment.status = "active"
            db.commit()

    def _publish_questionnaire_draft(self, draft_id):
        submitted = self.client.post(
            f"/api/questionnaire-drafts/{draft_id}/submit",
        )
        self.assertEqual(submitted.status_code, 200, submitted.text)
        main.app.dependency_overrides[main.require_questionnaire_reviewer] = self._current_reviewer
        try:
            approved = self.client.post(
                f"/api/questionnaire-drafts/{draft_id}/approve",
            )
            self.assertEqual(approved.status_code, 200, approved.text)
        finally:
            main.app.dependency_overrides.pop(main.require_questionnaire_reviewer, None)
        published = self.client.post(
            f"/api/questionnaire-drafts/{draft_id}/publish",
        )
        self.assertEqual(published.status_code, 200, published.text)
        return published.json()["form"]

    def test_researcher_can_generate_and_submit_own_questionnaires_but_not_review_or_manage(self):
        previous_openai_key = main.settings.openai_api_key
        previous_gemini_key = main.settings.gemini_api_key
        main.settings.openai_api_key = ""
        main.settings.gemini_api_key = ""
        main.app.dependency_overrides[main.current_user] = self._current_admin
        try:
            other_draft = self.client.post(
                "/api/questionnaire-drafts",
                json={
                    "title": "Another author's draft",
                    "schema": {
                        "schema_version": 1,
                        "fields": [{
                            "name": "other_answer",
                            "label": "Another answer",
                            "type": "text",
                        }],
                        "groups": [],
                    },
                },
            )
            self.assertEqual(other_draft.status_code, 200, other_draft.text)

            main.app.dependency_overrides[main.current_user] = self._current_researcher
            generated = self.client.post(
                "/api/questionnaires/ai-generate",
                json={"brief": "Create a household health survey with demographics and GPS"},
            )
            self.assertEqual(generated.status_code, 200, generated.text)
            self.assertEqual(generated.json()["provider"], "local")
            self.assertTrue(validate_questionnaire_schema(generated.json()["schema"])["valid"])

            created = self.client.post(
                "/api/questionnaire-drafts",
                json={
                    "title": generated.json()["title"],
                    "project_id": self.project_id,
                    "schema": generated.json()["schema"],
                },
            )
            self.assertEqual(created.status_code, 200, created.text)
            draft_id = created.json()["id"]
            drafts = self.client.get("/api/questionnaire-drafts")
            self.assertEqual(drafts.status_code, 200, drafts.text)
            self.assertEqual([draft["id"] for draft in drafts.json()], [draft_id])
            self.assertEqual(
                self.client.get(f"/api/questionnaire-drafts/{other_draft.json()['id']}").status_code,
                404,
            )
            project_list = self.client.get("/api/projects?limit=10")
            self.assertEqual(project_list.status_code, 200, project_list.text)
            self.assertEqual(
                set(project_list.json()["items"][0]),
                {"id", "name", "project_code", "status"},
            )
            detached = self.client.put(
                f"/api/questionnaire-drafts/{draft_id}",
                json={"project_id": None},
            )
            self.assertEqual(detached.status_code, 200, detached.text)
            self.assertIsNone(detached.json()["project_id"])

            submitted = self.client.post(f"/api/questionnaire-drafts/{draft_id}/submit")
            self.assertEqual(submitted.status_code, 200, submitted.text)
            self.assertEqual(
                self.client.post(f"/api/questionnaire-drafts/{draft_id}/approve").status_code,
                403,
            )
            self.assertEqual(
                self.client.post("/api/projects", json={"name": "Forbidden project"}).status_code,
                403,
            )
            self.assertEqual(self.client.get("/api/assignments").status_code, 403)
            self.assertEqual(self.client.post("/api/submissions", json=self._payload()).status_code, 403)
            self.assertEqual(self.client.get("/api/submissions").status_code, 403)
            self.assertEqual(self.client.get("/api/situation-room").status_code, 403)
            self.assertEqual(
                self.client.post(
                    "/api/situation-room/incidents",
                    json={"category": "other", "description": "Researcher role guard check"},
                ).status_code,
                403,
            )
            self.assertEqual(self.client.get("/api/situation-room/my-incidents").status_code, 403)
            self.assertEqual(
                self.client.post(
                    "/api/media",
                    files={"file": ("sample.jpg", b"sample", "image/jpeg")},
                ).status_code,
                403,
            )
            self.assertEqual(self.client.get("/api/virtual-watch").status_code, 403)
            self.assertEqual(self.client.get("/api/admin/users").status_code, 403)
        finally:
            main.settings.openai_api_key = previous_openai_key
            main.settings.gemini_api_key = previous_gemini_key
            main.app.dependency_overrides[main.current_user] = self._current_user

    def test_project_details_dates_and_team_members_are_scoped_and_audited(self):
        main.app.dependency_overrides[main.current_user] = self._current_admin
        try:
            response = self.client.post(
                "/api/projects",
                json={
                    "name": "Consumer study",
                    "service_type": "Consumer usage, habit and attitude study",
                    "client_name": "North Coast Foods",
                    "client_organization": "North Coast Research",
                    "client_contact": "research@example.test",
                    "objectives": "Measure consumer awareness.",
                    "start_date": "2026-11-20",
                    "end_date": "2026-12-20",
                },
            )
            self.assertEqual(response.status_code, 200, response.text)
            project = response.json()
            project_id = project["id"]
            self.assertEqual(project["service_type"], "Consumer usage, habit and attitude study")
            self.assertEqual(project["client_name"], "North Coast Foods")
            self.assertEqual(project["objectives"], "Measure consumer awareness.")

            invalid_update = self.client.patch(
                f"/api/projects/{project_id}",
                json={"start_date": "2027-01-01"},
            )
            self.assertEqual(invalid_update.status_code, 422)

            invalid_service = self.client.patch(
                f"/api/projects/{project_id}",
                json={"service_type": "Unsupported external service"},
            )
            self.assertEqual(invalid_service.status_code, 422)

            updated = self.client.patch(
                f"/api/projects/{project_id}",
                json={"objectives": "Measure awareness and purchase intent."},
            )
            self.assertEqual(updated.status_code, 200, updated.text)
            self.assertEqual(
                updated.json()["objectives"],
                "Measure awareness and purchase intent.",
            )

            members = self.client.put(
                f"/api/projects/{project_id}/members",
                json={"user_ids": [self.user_id, self.reviewer_id]},
            )
            self.assertEqual(members.status_code, 200, members.text)
            self.assertEqual(
                {member["id"] for member in members.json()},
                {self.user_id, self.reviewer_id},
            )
            directory = self.client.get(
                f"/api/projects/{project_id}/team-directory",
            )
            self.assertEqual(directory.status_code, 200, directory.text)
            self.assertEqual(
                {person["role"] for person in directory.json()},
                {"enumerator", "supervisor"},
            )
            assigned = self.client.post(
                f"/api/projects/{project_id}/assignments",
                json={"form_id": self.form_id, "enumerator_id": self.user_id},
            )
            self.assertEqual(assigned.status_code, 200, assigned.text)
            assignment_id = assigned.json()["id"]
            private_submission_instance = str(uuid.uuid4())
            with SessionLocal() as db:
                other_project = Project(
                    organization_id=self.organization_id,
                    project_code=f"PRIVATE-{uuid.uuid4().hex[:8]}",
                    name="Unrelated project",
                    created_by=self.admin_id,
                )
                db.add(other_project)
                db.flush()
                other_form = Form(
                    organization_id=self.organization_id,
                    title="Unrelated questionnaire",
                    schema={"fields": [], "groups": []},
                    project_id=other_project.id,
                )
                db.add(other_form)
                db.flush()
                other_version = FormVersion(
                    form_id=other_form.id,
                    version_number=1,
                    title=other_form.title,
                    schema=other_form.schema,
                    created_by=self.admin_id,
                )
                db.add_all([
                    other_version,
                    Submission(
                        organization_id=self.organization_id,
                        form_id=self.form_id,
                        form_version_id=assigned.json()["form_version_id"],
                        assignment_id=assignment_id,
                        enumerator_id=self.user_id,
                        instance_id=str(uuid.uuid4()),
                        answers={"response": "project member"},
                    ),
                    Submission(
                        organization_id=self.organization_id,
                        form_id=other_form.id,
                        form_version_id=None,
                        enumerator_id=self.user_id,
                        instance_id=private_submission_instance,
                        answers={"response": "private project"},
                    ),
                ])
                db.commit()
        finally:
            main.app.dependency_overrides[main.current_user] = self._current_user

        denied = self.client.get(f"/api/projects/{project_id}/members")
        self.assertEqual(denied.status_code, 403)
        enumerator_projects = self.client.get("/api/projects")
        self.assertEqual(enumerator_projects.status_code, 200, enumerator_projects.text)
        enumerator_project = next(
            item for item in enumerator_projects.json()["items"]
            if item["id"] == project_id
        )
        self.assertEqual(enumerator_project["client_contact"], "")
        main.app.dependency_overrides[main.current_user] = self._current_reviewer
        supervisor_projects = self.client.get("/api/projects")
        self.assertEqual(
            [item["id"] for item in supervisor_projects.json()["items"]],
            [project_id],
        )
        visible_submissions = self.client.get("/api/submissions")
        self.assertEqual(visible_submissions.status_code, 200, visible_submissions.text)
        self.assertEqual(len(visible_submissions.json()), 1)
        self.assertEqual(
            visible_submissions.json()[0]["assignment_id"],
            assignment_id,
        )
        activity = self.client.get(f"/api/projects/{project_id}/activity")
        self.assertEqual(activity.status_code, 200, activity.text)
        self.assertIn("project.created", {item["action"] for item in activity.json()})
        self.assertIn(
            "project.members_updated",
            {item["action"] for item in activity.json()},
        )
        with SessionLocal() as db:
            private_submission_id = db.query(Submission.id).filter_by(
                instance_id=private_submission_instance,
            ).scalar()
        hidden_review = self.client.post(
            f"/api/submissions/{private_submission_id}/review",
            json={"status": "approved", "note": "Must remain out of scope"},
        )
        self.assertEqual(hidden_review.status_code, 404, hidden_review.text)
        with SessionLocal() as db:
            self.assertEqual(
                db.query(ProjectMembership).filter_by(
                    project_id=project_id,
                ).count(),
                2,
            )

    def test_assignment_deadlines_and_project_progress_use_real_records(self):
        main.app.dependency_overrides[main.current_user] = self._current_admin
        project_response = self.client.post(
            "/api/projects",
            json={"name": "Deadline and progress study", "start_date": "2026-11-01"},
        )
        self.assertEqual(project_response.status_code, 200, project_response.text)
        project_id = project_response.json()["id"]
        deadline = "2026-11-30T12:00:00+01:00"
        assignment_response = self.client.post(
            f"/api/projects/{project_id}/assignments",
            json={
                "form_id": self.form_id,
                "enumerator_id": self.user_id,
                "target_count": 4,
                "due_at": deadline,
            },
        )
        self.assertEqual(assignment_response.status_code, 200, assignment_response.text)
        assignment = assignment_response.json()
        assignment_id = assignment["id"]
        pinned_version_id = assignment["form_version_id"]
        self.assertEqual(assignment["due_at"], "2026-11-30T11:00:00+00:00")
        self.assertEqual(
            self.client.patch(
                f"/api/assignments/{assignment_id}",
                json={"due_at": "2026-11-30T12:00:00"},
            ).status_code,
            422,
        )
        updated_deadline = self.client.patch(
            f"/api/assignments/{assignment_id}",
            json={"due_at": "2026-12-01T14:00:00+02:00"},
        )
        self.assertEqual(updated_deadline.status_code, 200, updated_deadline.text)
        self.assertEqual(
            updated_deadline.json()["due_at"],
            "2026-12-01T12:00:00+00:00",
        )

        with SessionLocal() as db:
            version = db.get(FormVersion, pinned_version_id)
            submitted_at = datetime.now(timezone.utc)
            for status in ("pending", "approved", "rejected"):
                db.add(Submission(
                    organization_id=self.organization_id,
                    form_id=self.form_id,
                    form_version_id=version.id,
                    assignment_id=assignment_id,
                    enumerator_id=self.user_id,
                    instance_id=str(uuid.uuid4()),
                    answers={"response": "recorded"},
                    submitted_at=submitted_at,
                    review_status=status,
                    quality_flags=["gps_accuracy_review"] if status == "pending" else [],
                ))
            db.add(LocationPing(
                organization_id=self.organization_id,
                user_id=self.user_id,
                assignment_id=assignment_id,
                latitude=6.5,
                longitude=3.4,
                received_at=submitted_at + timedelta(minutes=1),
            ))
            db.commit()

        main.app.dependency_overrides[main.current_user] = self._current_user
        progress = self.client.get(f"/api/projects/{project_id}/fieldwork")
        self.assertEqual(progress.status_code, 200, progress.text)
        metrics = progress.json()
        self.assertEqual(metrics["target_count"], 4)
        self.assertEqual(metrics["submitted_count"], 3)
        self.assertEqual(metrics["completed_count"], 3)
        self.assertEqual(metrics["pending_estimate"], 1)
        self.assertEqual(metrics["approved_count"], 1)
        self.assertEqual(metrics["rejected_count"], 1)
        self.assertEqual(metrics["review_pending_count"], 1)
        self.assertEqual(metrics["progress_percent"], 75)
        self.assertEqual(len(metrics["enumerators"]), 1)
        self.assertEqual(metrics["enumerators"][0]["enumerator_email"], "")
        self.assertIsNotNone(metrics["last_sync_at"])
        self.assertEqual(
            sum(item["count"] for item in metrics["analytics"]["daily_received"]),
            3,
        )
        self.assertEqual(
            metrics["analytics"]["review_status_counts"],
            [
                {"status": "approved", "count": 1},
                {"status": "pending", "count": 1},
                {"status": "rejected", "count": 1},
            ],
        )
        self.assertEqual(
            metrics["analytics"]["quality_flag_counts"],
            [{"flag": "gps_accuracy_review", "count": 1}],
        )

        self.assertEqual(
            self.client.get(f"/api/projects/{project_id}/activity").status_code,
            200,
        )

    def test_project_fieldwork_workflow_from_creation_through_supervisor_review(self):
        main.app.dependency_overrides[main.current_user] = self._current_admin
        project_response = self.client.post(
            "/api/projects",
            json={
                "name": "Workflow study",
                "description": "Original description",
                "client_name": "Example client",
                "client_organization": "Example client organization",
                "objectives": "Measure service awareness",
            },
        )
        self.assertEqual(project_response.status_code, 200, project_response.text)
        project_id = project_response.json()["id"]
        updated_project = self.client.patch(
            f"/api/projects/{project_id}",
            json={
                "name": "Workflow study - revised",
                "description": "Updated project description",
                "status": "active",
            },
        )
        self.assertEqual(updated_project.status_code, 200, updated_project.text)
        self.assertEqual(updated_project.json()["name"], "Workflow study - revised")

        members = self.client.put(
            f"/api/projects/{project_id}/members",
            json={"user_ids": [self.user_id, self.reviewer_id]},
        )
        self.assertEqual(members.status_code, 200, members.text)
        self.assertEqual(
            {member["id"] for member in members.json()},
            {self.user_id, self.reviewer_id},
        )

        draft_response = self.client.post(
            "/api/questionnaire-drafts",
            json={
                "title": "Workflow questionnaire",
                "project_id": project_id,
                "schema": {
                    "schema_version": 1,
                    "fields": [{
                        "name": "response",
                        "label": "Response",
                        "type": "text",
                        "required": True,
                    }],
                    "groups": [],
                },
            },
        )
        self.assertEqual(draft_response.status_code, 200, draft_response.text)
        published_form = self._publish_questionnaire_draft(
            draft_response.json()["id"],
        )
        assignment_response = self.client.post(
            f"/api/projects/{project_id}/assignments",
            json={
                "form_id": published_form["id"],
                "enumerator_id": self.user_id,
                "target_count": 1,
                "due_at": "2026-12-01T12:00:00+00:00",
            },
        )
        self.assertEqual(assignment_response.status_code, 200, assignment_response.text)
        assignment = assignment_response.json()
        self.assertEqual(assignment["status"], "active")
        self.assertEqual(assignment["target_count"], 1)
        project_forms = self.client.get(f"/api/projects/{project_id}/forms")
        self.assertEqual(project_forms.status_code, 200, project_forms.text)
        self.assertTrue(any(
            form["id"] == published_form["id"]
            and form["version_id"] == assignment["form_version_id"]
            for form in project_forms.json()
        ))

        main.app.dependency_overrides[main.current_user] = self._current_user
        submission_payload = self._payload(
            form_id=published_form["id"],
            form_version_id=assignment["form_version_id"],
            assignment_id=assignment["id"],
        )
        submission_response = self.client.post(
            "/api/submissions",
            json=submission_payload,
        )
        self.assertEqual(submission_response.status_code, 200, submission_response.text)
        submission_id = submission_response.json()["id"]
        self.assertEqual(submission_response.json()["assignment_id"], assignment["id"])
        self.assertEqual(submission_response.json()["project_id"], project_id)
        with SessionLocal() as db:
            stored = db.get(Submission, submission_id)
            self.assertEqual(stored.assignment_id, assignment["id"])
            self.assertEqual(db.get(Form, stored.form_id).project_id, project_id)

        main.app.dependency_overrides[main.current_user] = self._current_reviewer
        visible = self.client.get("/api/submissions")
        self.assertEqual(visible.status_code, 200, visible.text)
        self.assertEqual(len(visible.json()), 1)
        self.assertEqual(visible.json()[0]["project_id"], project_id)
        reviewed = self.client.post(
            f"/api/submissions/{submission_id}/review",
            json={"status": "approved", "note": "Verified interview"},
        )
        self.assertEqual(reviewed.status_code, 200, reviewed.text)
        self.assertEqual(reviewed.json()["review_status"], "approved")

        progress = self.client.get(f"/api/projects/{project_id}/fieldwork")
        self.assertEqual(progress.status_code, 200, progress.text)
        metrics = progress.json()
        self.assertEqual(metrics["target_count"], 1)
        self.assertEqual(metrics["submitted_count"], 1)
        self.assertEqual(metrics["completed_count"], 1)
        self.assertEqual(metrics["approved_count"], 1)
        self.assertEqual(metrics["pending_estimate"], 0)
        self.assertEqual(metrics["progress_percent"], 100)
        self.assertEqual(
            sum(item["count"] for item in metrics["analytics"]["daily_received"]),
            1,
        )
        self.assertEqual(
            metrics["analytics"]["review_status_counts"],
            [{"status": "approved", "count": 1}],
        )

        main.app.dependency_overrides[main.current_user] = self._current_admin
        completed_assignment = self.client.patch(
            f"/api/assignments/{assignment['id']}",
            json={"status": "completed"},
        )
        self.assertEqual(
            completed_assignment.status_code,
            200,
            completed_assignment.text,
        )
        self.assertEqual(completed_assignment.json()["status"], "completed")
        main.app.dependency_overrides[main.current_user] = self._current_reviewer
        completed_progress = self.client.get(
            f"/api/projects/{project_id}/fieldwork",
        )
        self.assertEqual(completed_progress.status_code, 200)
        self.assertEqual(
            completed_progress.json()["completed_assignment_count"],
            1,
        )

    def test_versioned_schema_diagnostics_and_create_guard(self):
        main.app.dependency_overrides[main.require_project_manager] = self._current_admin
        main.app.dependency_overrides[main.require_questionnaire_author] = self._current_admin
        valid_schema = {
            "schema_version": 1,
            "fields": [{
                "name": "age",
                "label": "Respondent age",
                "type": "number",
                "required": True,
            }],
            "groups": [],
        }
        try:
            valid = self.client.post(
                "/api/forms/validate",
                json={"schema": valid_schema},
            )
            self.assertEqual(valid.status_code, 200, valid.text)
            self.assertTrue(valid.json()["valid"])
            self.assertEqual(valid.json()["errors"], [])

            unsupported_schema = {
                "schema_version": 1,
                "fields": [{"name": "rank", "label": "Rank brands", "type": "ranking"}],
                "groups": [],
            }
            invalid = self.client.post(
                "/api/forms/validate",
                json={"schema": unsupported_schema},
            )
            self.assertEqual(invalid.status_code, 200, invalid.text)
            self.assertFalse(invalid.json()["valid"])
            self.assertIn(
                "unsupported_question_type",
                {item["code"] for item in invalid.json()["errors"]},
            )

            with SessionLocal() as db:
                form_count = db.query(Form).filter_by(
                    organization_id=self.organization_id,
                ).count()
            rejected = self.client.post(
                "/api/forms",
                json={"title": "Unsupported ranking", "schema": unsupported_schema},
            )
            self.assertEqual(rejected.status_code, 422, rejected.text)
            self.assertIn("ranking", rejected.text)
            with SessionLocal() as db:
                self.assertEqual(
                    db.query(Form).filter_by(
                        organization_id=self.organization_id,
                    ).count(),
                    form_count,
                )

            created = self.client.post(
                "/api/forms",
                json={"title": "Versioned basic form", "schema": valid_schema},
            )
            self.assertEqual(created.status_code, 200, created.text)
            self.assertEqual(created.json()["schema"]["schema_version"], 1)

            rejected_publish = self.client.post(
                f"/api/forms/{self.form_id}/versions",
                json={"schema": unsupported_schema},
            )
            self.assertEqual(rejected_publish.status_code, 422, rejected_publish.text)
            self.assertEqual(
                len(self.client.get(f"/api/forms/{self.form_id}/versions").json()),
                1,
            )

            main.app.dependency_overrides.pop(main.require_project_manager, None)
            main.app.dependency_overrides.pop(main.require_questionnaire_author, None)
            denied = self.client.post(
                "/api/forms/validate",
                json={"schema": valid_schema},
            )
            self.assertEqual(denied.status_code, 403, denied.text)
        finally:
            main.app.dependency_overrides.pop(main.require_project_manager, None)
            main.app.dependency_overrides.pop(main.require_questionnaire_author, None)

    def test_project_manager_can_import_questionnaire_into_owned_project(self):
        main.app.dependency_overrides[main.current_user] = self._current_admin
        project_response = self.client.post(
            "/api/projects",
            json={"name": "Import test project", "description": ""},
        )
        self.assertEqual(project_response.status_code, 200, project_response.text)
        project_id = project_response.json()["id"]
        enumerators = self.client.get(
            f"/api/projects/{project_id}/enumerators",
        )
        self.assertEqual(enumerators.status_code, 200, enumerators.text)
        self.assertEqual(
            enumerators.json(),
            [],
        )
        main.app.dependency_overrides[main.current_user] = self._current_user
        denied_enumerator_directory = self.client.get(
            f"/api/projects/{project_id}/enumerators",
        )
        self.assertEqual(denied_enumerator_directory.status_code, 403)
        main.app.dependency_overrides[main.current_user] = self._current_admin

        response = self.client.post(
            "/api/forms/import",
            data={"project_id": str(project_id)},
            files={
                "file": (
                    "households.csv",
                    b"type,name,label\ntext,respondent_name,Respondent name\n",
                    "text/csv",
                ),
            },
        )

        self.assertEqual(response.status_code, 200, response.text)
        imported = response.json()
        self.assertEqual(imported["project_id"], project_id)
        self.assertEqual(imported["title"], "households")
        self.assertEqual(imported["schema"]["fields"][0]["name"], "respondent_name")
        self.assertEqual(imported["status"], "draft")
        unsupported_workbook = BytesIO()
        with pd.ExcelWriter(unsupported_workbook) as writer:
            pd.DataFrame([
                {"type": "geotrace", "name": "route", "label": "Route"},
            ]).to_excel(writer, sheet_name="survey", index=False)
        unsupported_response = self.client.post(
            "/api/forms/import",
            data={"project_id": str(project_id)},
            files={
                "file": (
                    "unsupported.xlsx",
                    unsupported_workbook.getvalue(),
                    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                ),
            },
        )
        self.assertEqual(unsupported_response.status_code, 422)
        self.assertIn(
            "Unsupported XLSForm question type 'geotrace' for 'route' on survey row 2",
            unsupported_response.json()["detail"],
        )
        project_forms = self.client.get(f"/api/projects/{project_id}/forms")
        self.assertEqual(project_forms.status_code, 200, project_forms.text)
        self.assertEqual(project_forms.json(), [])
        submitted = self.client.post(
            f"/api/questionnaire-drafts/{imported['id']}/submit",
        )
        self.assertEqual(submitted.status_code, 200, submitted.text)
        main.app.dependency_overrides[main.require_questionnaire_reviewer] = self._current_reviewer
        try:
            approved = self.client.post(
                f"/api/questionnaire-drafts/{imported['id']}/approve",
            )
            self.assertEqual(approved.status_code, 200, approved.text)
        finally:
            main.app.dependency_overrides.pop(main.require_questionnaire_reviewer, None)
        published = self.client.post(
            f"/api/questionnaire-drafts/{imported['id']}/publish",
        )
        self.assertEqual(published.status_code, 200, published.text)
        self.assertEqual(published.json()["form"]["project_id"], project_id)
        imported_form = published.json()["form"]
        project_forms = self.client.get(f"/api/projects/{project_id}/forms")
        self.assertEqual(project_forms.status_code, 200, project_forms.text)
        self.assertEqual([form["id"] for form in project_forms.json()], [imported_form["id"]])
        assignment = self.client.post(
            f"/api/projects/{project_id}/assignments",
            json={
                "form_id": imported_form["id"],
                "enumerator_id": self.user_id,
                "target_count": 30,
            },
        )
        self.assertEqual(assignment.status_code, 200, assignment.text)
        self.assertEqual(assignment.json()["form_version_id"], imported_form["version_id"])
        self.assertEqual(assignment.json()["target_count"], 30)

        with SessionLocal() as db:
            foreign_organization = Organization(
                name="Other workspace",
                slug=f"other-{uuid.uuid4().hex}",
            )
            db.add(foreign_organization)
            db.flush()
            foreign_project = Project(
                organization_id=foreign_organization.id,
                project_code="FOREIGN",
                name="Foreign project",
                description="",
                created_by=self.admin_id,
            )
            db.add(foreign_project)
            db.commit()
            foreign_project_id = foreign_project.id
            forms_before = db.query(Form).filter_by(
                organization_id=self.organization_id,
            ).count()

        rejected = self.client.post(
            "/api/forms/import",
            data={"project_id": str(foreign_project_id)},
            files={
                "file": (
                    "other.csv",
                    b"type,name,label\ntext,person_name,Person name\n",
                    "text/csv",
                ),
            },
        )
        self.assertEqual(rejected.status_code, 404, rejected.text)
        with SessionLocal() as db:
            self.assertEqual(
                db.query(Form).filter_by(
                    organization_id=self.organization_id,
                ).count(),
                forms_before,
            )
        self.assertEqual(
            self.client.get(
                f"/api/projects/{foreign_project_id}/enumerators",
            ).status_code,
            404,
        )

    def test_situation_room_dashboard_reports_live_fieldwork_without_cross_tenant_data(self):
        forbidden = self.client.get("/api/situation-room/dashboard")
        self.assertEqual(forbidden.status_code, 403)

        location = self.client.post("/api/location", json={
            "latitude": 6.5, "longitude": 3.4, "accuracy": 8, "battery": 72,
        })
        self.assertEqual(location.status_code, 200, location.text)
        self.assertTrue(location.json()["recorded_at"])

        submission = self.client.post("/api/submissions", json=self._payload())
        self.assertEqual(submission.status_code, 200, submission.text)
        submission_id = submission.json()["id"]
        with SessionLocal() as db:
            row = db.get(Submission, submission_id)
            row.quality_flags = ["gps_accuracy_review"]
            db.add(MediaAsset(
                organization_id=self.organization_id, submission_id=submission_id,
                uploader_id=self.user_id, original_name="consent.webm",
                stored_name=f"{uuid.uuid4().hex}.webm", content_type="audio/webm",
                size_bytes=128, sha256="a" * 64,
            ))
            stale_enumerator = User(
                organization_id=self.organization_id, full_name="Stale Enumerator",
                email=f"{uuid.uuid4().hex}@example.test", password_hash="unused",
                access_code="112233", role="enumerator",
            )
            foreign_organization = Organization(
                name="Other workspace", slug=f"other-{uuid.uuid4().hex}",
            )
            db.add_all([stale_enumerator, foreign_organization])
            db.flush()
            foreign_enumerator = User(
                organization_id=foreign_organization.id, full_name="Foreign Enumerator",
                email=f"{uuid.uuid4().hex}@example.test", password_hash="unused",
                access_code="445566", role="enumerator",
            )
            db.add(foreign_enumerator)
            db.flush()
            db.add_all([
                LocationPing(
                    organization_id=self.organization_id, user_id=stale_enumerator.id,
                    latitude=6.6, longitude=3.5, recorded_at=datetime.now(timezone.utc)-timedelta(seconds=91),
                ),
                LocationPing(
                    organization_id=foreign_organization.id, user_id=foreign_enumerator.id,
                    latitude=7.0, longitude=4.0,
                ),
            ])
            db.commit()
            stale_id = stale_enumerator.id
            foreign_id = foreign_enumerator.id

        main.app.dependency_overrides[main.current_user] = self._current_admin
        response = self.client.get("/api/situation-room/dashboard")
        self.assertEqual(response.status_code, 200, response.text)
        dashboard = response.json()
        self.assertEqual(dashboard["stale_after_seconds"], 90)
        self.assertEqual(dashboard["stats"], {
            "total_received": 1, "gps_captured": 1, "audio_uploaded": 1,
            "flagged": 1, "active_projects": 0, "interviews_today": 1,
            "pending_review": 1, "geofence_checked": 1, "geofence_passed": 1,
            "geofence_pass_rate": 100.0,
        })
        analytics = dashboard["analytics"]
        self.assertEqual(len(analytics["daily_received"]), 14)
        self.assertEqual(sum(point["count"] for point in analytics["daily_received"]), 1)
        self.assertEqual(analytics["review_status_counts"], [
            {"status": "pending", "count": 1},
        ])
        locations_by_id = {person["user_id"]: person for person in dashboard["enumerators"]}
        self.assertEqual(locations_by_id[self.user_id]["tracking_status"], "live")
        self.assertEqual(locations_by_id[stale_id]["tracking_status"], "stale")
        self.assertNotIn(foreign_id, locations_by_id)
        self.assertEqual(len(dashboard["submissions"]), 1)
        self.assertTrue(dashboard["submissions"][0]["audio_uploaded"])
        self.assertEqual(dashboard["submissions"][0]["quality_flags"], ["gps_accuracy_review"])
        self.assertNotIn("answers", dashboard["submissions"][0])

        enumerator_detail = self.client.get(
            f"/api/situation-room/enumerators/{self.user_id}",
        )
        self.assertEqual(enumerator_detail.status_code, 200, enumerator_detail.text)
        detail = enumerator_detail.json()
        self.assertEqual(detail["enumerator"]["id"], self.user_id)
        self.assertIn("assignments", detail)
        self.assertIn("submission_activity", detail)
        self.assertIn("recent_submissions", detail)
        self.assertIn("evidence", detail)

        admin_location = self.client.post("/api/location", json={
            "latitude": 6.5, "longitude": 3.4,
        })
        self.assertEqual(admin_location.status_code, 403)

    def test_location_history_sync_is_idempotent_and_keeps_capture_order(self):
        now = datetime.now(timezone.utc)
        live = {
            "latitude": 6.52,
            "longitude": 3.38,
            "accuracy": 8,
            "captured_at": now.isoformat(),
            "client_id": "live-location-0001",
        }
        first_live = self.client.post("/api/location", json=live)
        duplicate_live = self.client.post("/api/location", json=live)
        self.assertEqual(first_live.status_code, 200, first_live.text)
        self.assertFalse(first_live.json()["duplicate"])
        self.assertTrue(duplicate_live.json()["duplicate"])

        history = [
            {
                "client_id": "offline-location-001",
                "latitude": 6.51,
                "longitude": 3.37,
                "accuracy": 12,
                "captured_at": (now - timedelta(minutes=10)).isoformat(),
            },
            {
                "client_id": "offline-location-002",
                "latitude": 6.515,
                "longitude": 3.375,
                "accuracy": 9,
                "captured_at": (now - timedelta(minutes=5)).isoformat(),
            },
        ]
        synced = self.client.post("/api/location/sync", json={"points": history})
        retried = self.client.post("/api/location/sync", json={"points": history})
        self.assertEqual(synced.status_code, 200, synced.text)
        self.assertEqual(synced.json()["accepted"], 2)
        self.assertEqual(retried.json()["accepted"], 0)
        self.assertEqual(retried.json()["duplicates"], 2)
        with SessionLocal() as db:
            rows = db.query(LocationPing).filter_by(user_id=self.user_id).all()
            self.assertEqual(len(rows), 3)
            offline_rows = [row for row in rows if row.capture_source == "offline_sync"]
            self.assertEqual(len(offline_rows), 2)
            self.assertTrue(all(row.received_at is not None for row in offline_rows))

        main.app.dependency_overrides[main.current_user] = self._current_admin
        map_data = self.client.get("/api/situation-room/map-data?hours=24")
        self.assertEqual(map_data.status_code, 200, map_data.text)
        user_locations = [
            item for item in map_data.json()["locations"]
            if item["user_id"] == self.user_id
        ]
        self.assertEqual(user_locations[0]["latitude"], 6.52)
        trail = next(item for item in map_data.json()["trails"] if item["user_id"] == self.user_id)
        self.assertEqual(len(trail["points"]), 3)
        self.assertEqual(trail["points"][0]["latitude"], 6.51)
        self.assertEqual(trail["points"][-1]["latitude"], 6.52)
        self.assertEqual(trail["points"][0]["capture_source"], "offline_sync")
        self.assertEqual(trail["points"][0]["sync_status"], "synchronized")
        self.assertIn("projects", map_data.json())

    def test_project_geojson_boundary_import_export_and_submission_enforcement(self):
        main.app.dependency_overrides[main.current_user] = self._current_admin
        project_response = self.client.post(
            "/api/projects",
            json={"name": "Boundary project", "description": ""},
        )
        self.assertEqual(project_response.status_code, 200, project_response.text)
        project_id = project_response.json()["id"]
        boundary = {
            "type": "FeatureCollection",
            "features": [{
                "type": "Feature",
                "properties": {"name": "Interview zone"},
                "geometry": {
                    "type": "Polygon",
                    "coordinates": [[[3, 6], [4, 6], [4, 7], [3, 7], [3, 6]]],
                },
            }],
        }
        saved = self.client.put(
            f"/api/projects/{project_id}/boundary",
            json={"geojson": boundary, "enforce": True},
        )
        self.assertEqual(saved.status_code, 200, saved.text)
        self.assertTrue(saved.json()["enforced"])
        map_data = self.client.get(
            "/api/situation-room/map-data",
            params={"project_id": project_id, "hours": 24},
        )
        self.assertEqual(map_data.status_code, 200, map_data.text)
        self.assertIn(
            {"project_id": project_id, "project_name": "Boundary project"},
            map_data.json()["projects"],
        )
        self.assertEqual(map_data.json()["boundaries"][0]["geojson"], boundary)
        self.assertTrue(map_data.json()["boundaries"][0]["enforced"])
        exported = self.client.get(f"/api/projects/{project_id}/boundary.geojson")
        self.assertEqual(exported.status_code, 200, exported.text)
        self.assertEqual(exported.json(), boundary)

        with SessionLocal() as db:
            form = db.get(Form, self.form_id)
            form.project_id = project_id
            form.geofence_enabled = False
            db.commit()
        main.app.dependency_overrides[main.current_user] = self._current_user
        outside = self.client.post(
            "/api/submissions",
            json=self._payload(longitude=5, latitude=6.5),
        )
        self.assertEqual(outside.status_code, 403, outside.text)
        self.assertIn("outside the authorised project boundary", outside.text)
        inside = self.client.post(
            "/api/submissions",
            json=self._payload(longitude=3.5, latitude=6.5),
        )
        self.assertEqual(inside.status_code, 200, inside.text)

        main.app.dependency_overrides[main.current_user] = self._current_admin
        invalid = self.client.put(
            f"/api/projects/{project_id}/boundary",
            json={
                "geojson": {
                    "type": "FeatureCollection",
                    "features": [],
                },
                "enforce": False,
            },
        )
        self.assertEqual(invalid.status_code, 422, invalid.text)

    def test_choice_frequency_analysis_uses_scoped_filtered_submission_data(self):
        forbidden = self.client.get(
            "/api/analysis/frequency",
            params={"form_id": self.form_id, "question": "region"},
        )
        self.assertEqual(forbidden.status_code, 403)

        today = datetime.now(timezone.utc).date()
        submitted_today = datetime.combine(today, datetime.min.time(), tzinfo=timezone.utc)
        submitted_yesterday = submitted_today - timedelta(days=1)
        with SessionLocal() as db:
            project = Project(
                organization_id=self.organization_id,
                project_code=f"analysis-{uuid.uuid4().hex[:8]}",
                name="Analysis project",
                created_by=self.admin_id,
            )
            db.add(project)
            db.flush()
            schema = {
                "fields": [{
                    "name": "region",
                    "label": "Respondent region",
                    "type": "select",
                    "choices": [
                        {"value": "north", "label": "Northern region"},
                        {"value": "south", "label": "Southern region"},
                    ],
                }, {
                    "name": "channels",
                    "label": "Contact channels",
                    "type": "select_multiple",
                    "choices": [
                        {"value": "phone", "label": "Phone"},
                        {"value": "in_person", "label": "In person"},
                    ],
                }],
                "groups": [],
            }
            form = Form(
                organization_id=self.organization_id,
                title="Regional survey",
                schema=schema,
                project_id=project.id,
            )
            db.add(form)
            db.flush()
            version = FormVersion(
                form_id=form.id,
                version_number=1,
                title=form.title,
                schema=schema,
                created_by=self.admin_id,
            )
            db.add(version)
            db.flush()
            free_text_schema = {
                "fields": [{
                    "name": "region",
                    "label": "Respondent region",
                    "type": "text",
                }],
                "groups": [],
            }
            free_text_version = FormVersion(
                form_id=form.id,
                version_number=2,
                title=form.title,
                schema=free_text_schema,
                created_by=self.admin_id,
            )
            db.add(free_text_version)
            db.flush()
            db.add_all([
                Submission(
                    organization_id=self.organization_id,
                    form_id=form.id,
                    form_version_id=version.id,
                    enumerator_id=self.user_id,
                    instance_id=str(uuid.uuid4()),
                    answers={"region": "north", "channels": ["phone", "in_person"]},
                    review_status="approved",
                    submitted_at=submitted_today,
                ),
                Submission(
                    organization_id=self.organization_id,
                    form_id=form.id,
                    form_version_id=version.id,
                    enumerator_id=self.user_id,
                    instance_id=str(uuid.uuid4()),
                    answers={"region": "north", "channels": ["phone", "phone"]},
                    review_status="pending",
                    submitted_at=submitted_today,
                ),
                Submission(
                    organization_id=self.organization_id,
                    form_id=form.id,
                    form_version_id=version.id,
                    enumerator_id=self.user_id,
                    instance_id=str(uuid.uuid4()),
                    answers={"region": "south"},
                    review_status="pending",
                    submitted_at=submitted_today,
                ),
                Submission(
                    organization_id=self.organization_id,
                    form_id=form.id,
                    form_version_id=free_text_version.id,
                    enumerator_id=self.user_id,
                    instance_id=str(uuid.uuid4()),
                    answers={"region": "sensitive free-text response"},
                    review_status="approved",
                    submitted_at=submitted_today,
                ),
                Submission(
                    organization_id=self.organization_id,
                    form_id=form.id,
                    form_version_id=version.id,
                    enumerator_id=self.user_id,
                    instance_id=str(uuid.uuid4()),
                    answers={},
                    review_status="rejected",
                    submitted_at=submitted_yesterday,
                ),
                Submission(
                    organization_id=self.organization_id,
                    form_id=form.id,
                    form_version_id=version.id,
                    enumerator_id=self.user_id,
                    instance_id=str(uuid.uuid4()),
                    answers={"region": {"unexpected": "value"}},
                    review_status="rejected",
                    submitted_at=submitted_today,
                ),
            ])
            foreign_organization = Organization(
                name="Analysis foreign workspace",
                slug=f"analysis-foreign-{uuid.uuid4().hex}",
            )
            db.add(foreign_organization)
            db.flush()
            foreign_form = Form(
                organization_id=foreign_organization.id,
                title="Foreign form",
                schema=schema,
            )
            db.add(foreign_form)
            db.commit()
            form_id = form.id
            project_id = project.id
            foreign_form_id = foreign_form.id
            version_id = version.id

        main.app.dependency_overrides[main.current_user] = self._current_admin
        self.assertEqual(
            self.client.get(
                "/api/analysis/frequency",
                params={"form_id": form_id, "question": "region"},
            ).status_code,
            422,
        )
        response = self.client.get(
            "/api/analysis/frequency",
            params={
                "form_id": form_id,
                "project_id": project_id,
                "version_id": version_id,
                "question": "region",
            },
        )
        self.assertEqual(response.status_code, 200, response.text)
        result = response.json()
        self.assertEqual(result["question_label"], "Respondent region")
        self.assertEqual(result["total_submissions"], 5)
        self.assertEqual(result["answered_count"], 3)
        self.assertEqual(result["missing_count"], 1)
        self.assertEqual(result["invalid_answer_count"], 1)
        self.assertEqual(result["excluded_version_count"], 1)
        self.assertNotIn(
            "sensitive free-text response",
            [value["value"] for value in result["values"]],
        )
        self.assertEqual(
            [(value["value"], value["label"], value["count"]) for value in result["values"]],
            [("north", "Northern region", 2), ("south", "Southern region", 1)],
        )

        multiple_choice = self.client.get(
            "/api/analysis/frequency",
            params={"form_id": form_id, "version_id": version_id, "question": "channels"},
        )
        self.assertEqual(multiple_choice.status_code, 200, multiple_choice.text)
        multi_result = multiple_choice.json()
        self.assertEqual(multi_result["question_type"], "select_multiple")
        self.assertEqual(multi_result["answered_count"], 2)
        self.assertEqual(multi_result["selection_count"], 3)
        self.assertEqual(
            [(value["value"], value["count"], value["percent"]) for value in multi_result["values"]],
            [("phone", 2, 100), ("in_person", 1, 50)],
        )

        approved = self.client.get(
            "/api/analysis/frequency",
            params={
                "form_id": form_id,
                "version_id": version_id,
                "question": "region",
                "review_status": "approved",
                "date_from": today.isoformat(),
                "date_to": today.isoformat(),
            },
        )
        self.assertEqual(approved.status_code, 200, approved.text)
        self.assertEqual(approved.json()["total_submissions"], 1)
        self.assertEqual(approved.json()["values"][0]["percent"], 100)
        self.assertEqual(
            self.client.get(
                "/api/analysis/frequency",
                params={"form_id": foreign_form_id, "question": "region"},
            ).status_code,
            404,
        )
        self.assertEqual(
            self.client.get(
                "/api/analysis/frequency",
                params={"form_id": form_id, "version_id": version_id, "question": "unknown"},
            ).status_code,
            404,
        )

    def test_analysis_aggregates_match_submissions_accepted_through_api(self):
        schema = {
            "fields": [
                {
                    "name": "region",
                    "label": "Region",
                    "type": "select",
                    "choices": [
                        {"value": "north", "label": "North"},
                        {"value": "south", "label": "South"},
                    ],
                },
                {
                    "name": "consent",
                    "label": "Consent",
                    "type": "select",
                    "choices": [
                        {"value": "yes", "label": "Yes"},
                        {"value": "no", "label": "No"},
                    ],
                },
                {"name": "score", "label": "Score", "type": "number"},
            ],
            "groups": [],
        }
        with SessionLocal() as db:
            form = Form(
                organization_id=self.organization_id,
                title="API submitted analytics survey",
                schema=schema,
            )
            db.add(form)
            db.flush()
            version = FormVersion(
                form_id=form.id,
                version_number=1,
                title=form.title,
                schema=schema,
                created_by=self.admin_id,
            )
            db.add(version)
            db.commit()
            form_id = form.id
            version_id = version.id

        self._assign_form_version(form_id, version_id)
        answer_rows = [
            {"region": "north", "consent": "yes", "score": 1},
            {"region": "north", "consent": "no", "score": 3},
            {"region": "south", "consent": "yes", "score": 5},
            {"region": "north", "consent": "yes", "score": 7},
        ]
        for answers in answer_rows:
            response = self.client.post(
                "/api/submissions",
                json=self._payload(
                    form_id=form_id,
                    form_version_id=version_id,
                    answers=answers,
                ),
            )
            self.assertEqual(response.status_code, 200, response.text)

        main.app.dependency_overrides[main.current_user] = self._current_admin
        frequency = self.client.get(
            "/api/analysis/frequency",
            params={
                "form_id": form_id,
                "version_id": version_id,
                "question": "region",
            },
        )
        self.assertEqual(frequency.status_code, 200, frequency.text)
        cross_tab = self.client.get(
            "/api/analysis/crosstab",
            params={
                "form_id": form_id,
                "version_id": version_id,
                "row_question": "region",
                "column_question": "consent",
            },
        )
        self.assertEqual(cross_tab.status_code, 200, cross_tab.text)
        numeric = self.client.get(
            "/api/analysis/numeric-summary",
            params={
                "form_id": form_id,
                "version_id": version_id,
                "question": "score",
                "histogram_bins": 3,
            },
        )
        self.assertEqual(numeric.status_code, 200, numeric.text)

        with SessionLocal() as db:
            stored = db.query(Submission).filter_by(
                organization_id=self.organization_id,
                form_id=form_id,
                form_version_id=version_id,
            ).all()
            region_counts = {}
            cell_counts = {}
            scores = []
            for submission in stored:
                answers = submission.answers
                region_counts[answers["region"]] = region_counts.get(answers["region"], 0) + 1
                cell = (answers["region"], answers["consent"])
                cell_counts[cell] = cell_counts.get(cell, 0) + 1
                scores.append(answers["score"])

        self.assertEqual(len(stored), len(answer_rows))
        self.assertEqual(
            {item["value"]: item["count"] for item in frequency.json()["values"]},
            region_counts,
        )
        crosstab_result = cross_tab.json()
        self.assertEqual(crosstab_result["analyzed_count"], sum(cell_counts.values()))
        self.assertEqual(
            {
                (row["value"], cell["value"]): cell["count"]
                for row in crosstab_result["rows"]
                for cell in row["cells"]
            },
            {
                (row_value, column_value): count
                for (row_value, column_value), count in cell_counts.items()
            } | {
                (row["value"], column["value"]): 0
                for row in crosstab_result["rows"]
                for column in crosstab_result["columns"]
                if (row["value"], column["value"]) not in cell_counts
            },
        )
        numeric_result = numeric.json()
        self.assertEqual(numeric_result["answered_count"], len(scores))
        self.assertEqual(numeric_result["minimum"], min(scores))
        self.assertEqual(numeric_result["maximum"], max(scores))
        self.assertEqual(sum(bucket["count"] for bucket in numeric_result["histogram_bins"]), len(scores))

    def test_geographic_analysis_returns_privacy_binned_api_submissions(self):
        schema = {
            "fields": [{"name": "response", "label": "Response", "type": "text"}],
            "groups": [],
        }
        with SessionLocal() as db:
            form = Form(
                organization_id=self.organization_id,
                title="Geographic analytics survey",
                schema=schema,
                geofence_enabled=False,
            )
            db.add(form)
            db.flush()
            version = FormVersion(
                form_id=form.id,
                version_number=1,
                title=form.title,
                schema=schema,
                created_by=self.admin_id,
            )
            db.add(version)
            db.commit()
            form_id = form.id
            version_id = version.id

        self._assign_form_version(form_id, version_id)
        for index in range(24):
            latitude = 6.5001 if index < 16 else 6.7001
            longitude = 3.4001 if index < 16 else 3.6001
            response = self.client.post(
                "/api/submissions",
                json=self._payload(
                    form_id=form_id,
                    form_version_id=version_id,
                    answers={"response": f"record-{index}"},
                    latitude=latitude,
                    longitude=longitude,
                ),
            )
            self.assertEqual(response.status_code, 200, response.text)

        main.app.dependency_overrides[main.current_user] = self._current_admin
        response = self.client.get(
            "/api/analysis/geographic",
            params={
                "form_id": form_id,
                "version_id": version_id,
                "grid_degrees": 0.1,
            },
        )
        self.assertEqual(response.status_code, 200, response.text)
        result = response.json()
        self.assertFalse(result["privacy_suppressed"])
        self.assertEqual(result["located_count"], 24)
        self.assertEqual(sorted(point["count"] for point in result["points"]), [8, 16])
        self.assertTrue(all(-90 <= point["latitude"] <= 90 for point in result["points"]))
        self.assertTrue(all(-180 <= point["longitude"] <= 180 for point in result["points"]))

        small_cohort = self.client.get(
            "/api/analysis/geographic",
            params={
                "form_id": form_id,
                "version_id": version_id,
                "grid_degrees": 0.1,
                "date_from": "2000-01-01",
                "date_to": "2000-01-01",
            },
        )
        self.assertEqual(small_cohort.status_code, 200, small_cohort.text)
        self.assertEqual(small_cohort.json()["located_count"], 0)

    def test_choice_crosstab_uses_scoped_versioned_submission_data(self):
        forbidden = self.client.get(
            "/api/analysis/crosstab",
            params={
                "form_id": self.form_id,
                "row_question": "region",
                "column_question": "consent",
            },
        )
        self.assertEqual(forbidden.status_code, 403)

        today = datetime.now(timezone.utc).date()
        submitted_at = datetime.combine(today, datetime.min.time(), tzinfo=timezone.utc)
        schema = {
            "fields": [{
                "name": "region",
                "label": "Region",
                "type": "select",
                "choices": [
                    {"value": "north", "label": "North"},
                    {"value": "south", "label": "South"},
                ],
            }, {
                "name": "consent",
                "label": "Consent",
                "type": "select",
                "choices": [
                    {"value": "yes", "label": "Yes"},
                    {"value": "no", "label": "No"},
                ],
            }, {
                "name": "income",
                "label": "Monthly income",
                "type": "number",
            }],
            "groups": [],
        }
        with SessionLocal() as db:
            project = Project(
                organization_id=self.organization_id,
                project_code=f"crosstab-{uuid.uuid4().hex[:8]}",
                name="Cross-tab project",
                created_by=self.admin_id,
            )
            db.add(project)
            db.flush()
            form = Form(
                organization_id=self.organization_id,
                title="Cross-tab survey",
                schema=schema,
                project_id=project.id,
            )
            db.add(form)
            db.flush()
            version = FormVersion(
                form_id=form.id,
                version_number=1,
                title=form.title,
                schema=schema,
                created_by=self.admin_id,
            )
            db.add(version)
            db.flush()
            responses = [
                ({"region": "north", "consent": "yes", "income": 10}, "approved"),
                ({"region": "north", "consent": "no", "income": 20}, "approved"),
                ({"region": "south", "consent": "yes", "income": 20}, "pending"),
                ({"consent": "no"}, "approved"),
                ({"region": "west", "consent": "yes", "income": "invalid"}, "approved"),
            ]
            for answers, review_status in responses:
                db.add(Submission(
                    organization_id=self.organization_id,
                    form_id=form.id,
                    form_version_id=version.id,
                    enumerator_id=self.user_id,
                    instance_id=str(uuid.uuid4()),
                    answers=answers,
                    review_status=review_status,
                    submitted_at=submitted_at,
                ))
            db.commit()
            form_id = form.id
            project_id = project.id

        main.app.dependency_overrides[main.current_user] = self._current_admin
        response = self.client.get(
            "/api/analysis/crosstab",
            params={
                "form_id": form_id,
                "project_id": project_id,
                "row_question": "region",
                "column_question": "consent",
            },
        )
        self.assertEqual(response.status_code, 200, response.text)
        result = response.json()
        self.assertEqual(result["total_submissions"], 5)
        self.assertEqual(result["analyzed_count"], 3)
        self.assertEqual(result["missing_count"], 1)
        self.assertEqual(result["invalid_answer_count"], 1)
        self.assertEqual(
            [(row["value"], row["count"]) for row in result["rows"]],
            [("north", 2), ("south", 1)],
        )
        north = result["rows"][0]
        self.assertEqual(
            [(cell["value"], cell["count"], cell["row_percent"]) for cell in north["cells"]],
            [("no", 1, 50.0), ("yes", 1, 50.0)],
        )
        self.assertEqual(
            self.client.get(
                "/api/analysis/crosstab",
                params={
                    "form_id": form_id,
                    "row_question": "region",
                    "column_question": "region",
                },
            ).status_code,
            422,
        )
        approved = self.client.get(
            "/api/analysis/crosstab",
            params={
                "form_id": form_id,
                "row_question": "region",
                "column_question": "consent",
                "review_status": "approved",
                "date_from": today.isoformat(),
                "date_to": today.isoformat(),
            },
        )
        self.assertEqual(approved.status_code, 200, approved.text)
        self.assertEqual(approved.json()["analyzed_count"], 2)

        numeric = self.client.get(
            "/api/analysis/numeric-summary",
            params={
                "form_id": form_id,
                "project_id": project_id,
                "question": "income",
                "histogram_bins": 2,
            },
        )
        self.assertEqual(numeric.status_code, 200, numeric.text)
        numeric_result = numeric.json()
        self.assertEqual(numeric_result["answered_count"], 3)
        self.assertEqual(numeric_result["missing_count"], 1)
        self.assertEqual(numeric_result["invalid_answer_count"], 1)
        self.assertEqual(numeric_result["mean"], 16.666667)
        self.assertEqual(numeric_result["median"], 20.0)
        self.assertEqual(numeric_result["mode"], 20.0)
        self.assertFalse(numeric_result["mode_tied"])
        self.assertEqual(
            [item["count"] for item in numeric_result["histogram_bins"]],
            [1, 2],
        )
        self.assertEqual(
            self.client.get(
                "/api/analysis/numeric-summary",
                params={"form_id": form_id, "question": "region"},
            ).status_code,
            404,
        )

    def test_numeric_relationship_uses_database_pairs_and_suppresses_small_cohorts(self):
        schema = {
            "fields": [
                {"name": "x_value", "label": "X value", "type": "number"},
                {"name": "y_value", "label": "Y value", "type": "number"},
            ],
            "groups": [],
        }
        with SessionLocal() as db:
            project = Project(
                organization_id=self.organization_id,
                project_code=f"scatter-{uuid.uuid4().hex[:8]}",
                name="Numeric relationship study",
                created_by=self.admin_id,
            )
            db.add(project)
            db.flush()
            form = Form(
                organization_id=self.organization_id,
                title="Numeric relationship questionnaire",
                schema=schema,
                project_id=project.id,
            )
            db.add(form)
            db.flush()
            version = FormVersion(
                form_id=form.id,
                version_number=1,
                title=form.title,
                schema=schema,
                created_by=self.admin_id,
            )
            db.add(version)
            db.flush()
            submitted_at = datetime.now(timezone.utc)
            for index in range(40):
                db.add(Submission(
                    organization_id=self.organization_id,
                    form_id=form.id,
                    form_version_id=version.id,
                    enumerator_id=self.user_id,
                    instance_id=str(uuid.uuid4()),
                    answers={
                        "x_value": index % 20,
                        "y_value": 2 * (index % 20) + index // 20,
                    },
                    review_status="approved" if index < 4 else "pending",
                    submitted_at=submitted_at,
                ))
            db.commit()
            form_id = form.id
            project_id = project.id
            version_id = version.id
            database_rows = db.query(Submission).filter_by(
                organization_id=self.organization_id,
                form_id=form_id,
                form_version_id=version_id,
            ).all()
            expected_pairs = [
                (row.answers["x_value"], row.answers["y_value"])
                for row in database_rows
            ]

        main.app.dependency_overrides[main.current_user] = self._current_admin
        response = self.client.get(
            "/api/analysis/numeric-relationship",
            params={
                "form_id": form_id,
                "project_id": project_id,
                "version_id": version_id,
                "x_question": "x_value",
                "y_question": "y_value",
                "bins": 2,
            },
        )
        self.assertEqual(response.status_code, 200, response.text)
        result = response.json()
        self.assertEqual(result["pair_count"], len(expected_pairs))
        self.assertFalse(result["privacy_suppressed"])
        self.assertEqual(sum(point["count"] for point in result["points"]), len(expected_pairs))
        self.assertTrue(all(point["count"] >= 5 for point in result["points"]))
        self.assertNotIn("answers", result)
        self.assertNotIn("instance_id", result)

        small_cohort = self.client.get(
            "/api/analysis/numeric-relationship",
            params={
                "form_id": form_id,
                "project_id": project_id,
                "version_id": version_id,
                "x_question": "x_value",
                "y_question": "y_value",
                "bins": 2,
                "review_status": "approved",
            },
        )
        self.assertEqual(small_cohort.status_code, 200, small_cohort.text)
        self.assertTrue(small_cohort.json()["privacy_suppressed"])
        self.assertEqual(small_cohort.json()["points"], [])

    def test_project_executive_summary_reports_aggregate_quality_and_daily_cross_tab(self):
        with SessionLocal() as db:
            project = Project(
                organization_id=self.organization_id,
                project_code=f"summary-{uuid.uuid4().hex[:8]}",
                name="Executive summary study",
                created_by=self.admin_id,
            )
            other_project = Project(
                organization_id=self.organization_id,
                project_code=f"other-{uuid.uuid4().hex[:8]}",
                name="Other study",
                created_by=self.admin_id,
            )
            db.add_all([project, other_project])
            db.flush()
            form = Form(
                organization_id=self.organization_id,
                title="Summary questionnaire",
                schema={"fields": [], "groups": []},
                project_id=project.id,
            )
            other_form = Form(
                organization_id=self.organization_id,
                title="Other questionnaire",
                schema={"fields": [], "groups": []},
                project_id=other_project.id,
            )
            db.add_all([form, other_form])
            db.flush()
            received_at = datetime.now(timezone.utc)
            flagged = Submission(
                organization_id=self.organization_id,
                form_id=form.id,
                enumerator_id=self.user_id,
                instance_id=str(uuid.uuid4()),
                answers={"response": "synthetic"},
                duration_seconds=5,
                geofence_verified=False,
                quality_flags=["short_interview_duration", "repeated_answer_pattern"],
                review_status="approved",
                submitted_at=received_at,
            )
            audio_review = Submission(
                organization_id=self.organization_id,
                form_id=form.id,
                enumerator_id=self.user_id,
                instance_id=str(uuid.uuid4()),
                answers={"response": "synthetic"},
                duration_seconds=60,
                geofence_verified=True,
                quality_flags=[],
                review_status="needs_correction",
                review_note="Audio recording is unclear; please redo the interview.",
                submitted_at=received_at,
            )
            other_submission = Submission(
                organization_id=self.organization_id,
                form_id=other_form.id,
                enumerator_id=self.user_id,
                instance_id=str(uuid.uuid4()),
                answers={"response": "outside project"},
                duration_seconds=45,
                geofence_verified=True,
                quality_flags=[],
                review_status="approved",
                submitted_at=received_at,
            )
            db.add_all([flagged, audio_review, other_submission])
            db.flush()
            db.add(MediaAsset(
                organization_id=self.organization_id,
                submission_id=audio_review.id,
                uploader_id=self.user_id,
                upload_key=str(uuid.uuid4()),
                original_name="interview-audio.webm",
                stored_name=f"{uuid.uuid4().hex}.webm",
                content_type="audio/webm",
                size_bytes=128,
                sha256="a" * 64,
            ))
            db.commit()
            project_id = project.id

        main.app.dependency_overrides[main.current_user] = self._current_admin
        response = self.client.get(
            "/api/analysis/executive-summary",
            params={"project_id": project_id},
        )
        self.assertEqual(response.status_code, 200, response.text)
        result = response.json()
        self.assertEqual(result["submission_count"], 2)
        self.assertEqual(result["enumerator_count"], 1)
        self.assertEqual(result["approved_count"], 1)
        self.assertEqual(result["short_interview_count"], 1)
        self.assertEqual(result["duplicate_pattern_count"], 1)
        self.assertEqual(result["geofence_miss_count"], 1)
        self.assertEqual(result["audio_attachment_count"], 1)
        self.assertEqual(result["audio_qc_alert_count"], 1)
        self.assertEqual(result["review_status_counts"], [
            {"status": "approved", "count": 1},
            {"status": "needs_correction", "count": 1},
        ])
        today = datetime.now(timezone.utc).date().isoformat()
        today_row = next(row for row in result["review_status_by_day"] if row["date"] == today)
        self.assertEqual(today_row["approved"], 1)
        self.assertEqual(today_row["needs_correction"], 1)
        self.assertNotIn("answers", result)
        self.assertNotIn("instance_id", result)
        self.assertIn("Deterministic local aggregates", result["analysis_method"])

    def test_numeric_summary_flags_iqr_outliers_without_changing_answers(self):
        with SessionLocal() as db:
            form = db.get(Form, self.form_id)
            form.schema = {
                "fields": [{"name": "score", "label": "Score", "type": "number"}],
                "groups": [],
            }
            values = list(range(1, 11)) + [1000]
            for value in values:
                db.add(Submission(
                    organization_id=self.organization_id,
                    form_id=form.id,
                    enumerator_id=self.user_id,
                    instance_id=str(uuid.uuid4()),
                    answers={"score": value},
                    duration_seconds=30,
                    review_status="approved",
                    submitted_at=datetime.now(timezone.utc),
                ))
            db.commit()

        main.app.dependency_overrides[main.current_user] = self._current_admin
        response = self.client.get(
            "/api/analysis/numeric-summary",
            params={
                "form_id": self.form_id,
                "version_id": 0,
                "question": "score",
            },
        )
        self.assertEqual(response.status_code, 200, response.text)
        result = response.json()
        self.assertEqual(result["potential_outlier_count"], 1)
        self.assertEqual(result["outlier_method"], "1.5x IQR fences; records are not modified")
        self.assertEqual(result["answered_count"], len(values))

    def test_codebook_export_includes_versioned_nested_question_metadata(self):
        forbidden = self.client.get(f"/api/forms/{self.form_id}/codebook.json")
        self.assertEqual(forbidden.status_code, 403)

        schema = {
            "fields": [{
                "name": "consent",
                "label": {"en": "Consent", "fr": "Consentement"},
                "type": "select",
                "required": True,
                "choices": [
                    {"value": "yes", "label": {"en": "Yes", "fr": "Oui"}},
                    {"value": "no", "label": {"en": "No", "fr": "Non"}},
                ],
            }],
            "groups": [{
                "type": "group",
                "name": "household",
                "label": "Household",
                "fields": [{"name": "size", "label": "Household size", "type": "number"}],
                "groups": [{
                    "type": "repeat",
                    "name": "members",
                    "label": "Household members",
                    "fields": [{"name": "age", "label": "Age", "type": "number"}],
                    "groups": [],
                }],
            }],
        }
        with SessionLocal() as db:
            form = db.get(Form, self.form_id)
            form.schema = schema
            form.current_version = 2
            db.add(FormVersion(
                form_id=form.id,
                version_number=2,
                title="Geofenced survey v2",
                schema=schema,
                created_by=self.admin_id,
            ))
            foreign_organization = Organization(
                name="Codebook foreign workspace",
                slug=f"codebook-foreign-{uuid.uuid4().hex}",
            )
            db.add(foreign_organization)
            db.flush()
            foreign_form = Form(
                organization_id=foreign_organization.id,
                title="Foreign codebook",
                schema=schema,
            )
            db.add(foreign_form)
            db.commit()
            foreign_form_id = foreign_form.id

        main.app.dependency_overrides[main.current_user] = self._current_admin
        response = self.client.get(f"/api/forms/{self.form_id}/codebook.json")
        self.assertEqual(response.status_code, 200, response.text)
        self.assertIn("attachment;", response.headers["content-disposition"])
        codebook = response.json()
        self.assertEqual(codebook["current_version"], 2)
        self.assertEqual(
            [version["version_number"] for version in codebook["versions"]],
            [1, 2],
        )
        current_variables = codebook["versions"][-1]["variables"]
        variables_by_name = {variable["name"]: variable for variable in current_variables}
        self.assertEqual(variables_by_name["consent"]["label"]["fr"], "Consentement")
        self.assertEqual(variables_by_name["consent"]["choices"][0]["value"], "yes")
        self.assertEqual(
            variables_by_name["consent"]["choices"][0]["label"]["fr"],
            "Oui",
        )
        self.assertEqual(variables_by_name["size"]["path"], "household.size")
        self.assertEqual(
            variables_by_name["age"]["path"],
            "household.members.age",
        )
        self.assertNotIn("answers", codebook)
        self.assertEqual(
            self.client.get(
                f"/api/forms/{foreign_form_id}/codebook.json",
            ).status_code,
            404,
        )
        with SessionLocal() as db:
            audit = db.query(AuditLog).filter_by(
                organization_id=self.organization_id,
                action="form.codebook.exported",
                resource_id=str(self.form_id),
            ).one()
            self.assertEqual(audit.details["version_count"], 2)
            self.assertEqual(audit.details["variable_count"], 4)

    def test_versioned_xlsform_export_is_authorized_and_audited(self):
        forbidden = self.client.get(
            f"/api/forms/{self.form_id}/versions/1/export.xlsx",
        )
        self.assertEqual(forbidden.status_code, 403)

        schema = {
            "schema_version": 1,
            "fields": [{
                "name": "respondent_name",
                "label": "Respondent name",
                "type": "text",
            }],
            "groups": [],
        }
        with SessionLocal() as db:
            form = db.get(Form, self.form_id)
            form.schema = schema
            db.query(FormVersion).filter_by(
                form_id=form.id, version_number=1,
            ).one().schema = schema
            db.commit()
            version_id = db.query(FormVersion).filter_by(
                form_id=form.id, version_number=1,
            ).one().id

        main.app.dependency_overrides[main.require_project_manager] = self._current_admin
        try:
            response = self.client.get(
                f"/api/forms/{self.form_id}/versions/{version_id}/export.xlsx",
            )
        finally:
            main.app.dependency_overrides.pop(main.require_project_manager, None)

        self.assertEqual(response.status_code, 200, response.text)
        self.assertIn("questionnaire-", response.headers["content-disposition"])
        workbook = load_workbook(BytesIO(response.content), data_only=False)
        self.assertEqual(workbook["settings"]["B2"].value, "1")
        self.assertEqual(workbook["survey"]["B2"].value, "respondent_name")
        with SessionLocal() as db:
            audit = db.query(AuditLog).filter_by(
                organization_id=self.organization_id,
                action="form.xlsform.exported",
                resource_id=str(self.form_id),
            ).one()
            self.assertEqual(audit.details["version_id"], version_id)
            self.assertEqual(audit.details["version_number"], 1)

    def test_paused_enumerator_does_not_store_or_broadcast_location(self):
        with SessionLocal() as db:
            db.get(User, self.user_id).tracking_enabled = False
            db.commit()
        response = self.client.post("/api/location", json={
            "latitude": 6.5, "longitude": 3.4, "accuracy": 8,
        })
        self.assertEqual(response.status_code, 200, response.text)
        self.assertFalse(response.json()["tracking_enabled"])
        with SessionLocal() as db:
            self.assertEqual(db.query(LocationPing).filter_by(
                organization_id=self.organization_id, user_id=self.user_id,
            ).count(), 0)

    def test_health_endpoint_reports_database_readiness(self):
        healthy = self.client.get("/api/health")
        self.assertEqual(healthy.status_code, 200, healthy.text)
        self.assertEqual(healthy.json()["database"], "ok")
        alias = self.client.get("/health")
        self.assertEqual(alias.status_code, 200, alias.text)
        self.assertEqual(alias.json()["database"], "ok")

        from sqlalchemy.exc import SQLAlchemyError

        with patch.object(main.engine, "connect", side_effect=SQLAlchemyError("database unavailable")):
            unavailable = self.client.get("/api/health")
        self.assertEqual(unavailable.status_code, 503)
        self.assertEqual(unavailable.json()["detail"], "Database is unavailable")

    def test_inside_fresh_geofence_is_accepted_and_capture_time_persisted(self):
        captured_at = datetime.now(timezone.utc).replace(microsecond=0)
        response = self.client.post(
            "/api/submissions",
            json=self._payload(gps_captured_at=captured_at.isoformat()),
        )

        self.assertEqual(response.status_code, 200, response.text)
        self.assertTrue(response.json()["geofence_verified"])
        with SessionLocal() as db:
            saved = db.query(Submission).filter_by(organization_id=self.organization_id).one()
            self.assertEqual(saved.gps_captured_at.replace(tzinfo=timezone.utc), captured_at)

    def test_outside_geofence_is_rejected_and_audited_without_submission(self):
        payload = self._payload(longitude=3.41)
        response = self.client.post("/api/submissions", json=payload)

        self.assertEqual(response.status_code, 403, response.text)
        with SessionLocal() as db:
            self.assertEqual(db.query(Submission).filter_by(organization_id=self.organization_id).count(), 0)
            audit = db.query(AuditLog).filter_by(
                organization_id=self.organization_id,
                action="submission.geofence_rejected",
            ).one()
            self.assertEqual(audit.details["instance_id"], payload["instance_id"])
            self.assertEqual(audit.details["reason"], "geofence_breach")

    def test_stale_inside_location_is_accepted_but_marked_for_review(self):
        captured_at = datetime.now(timezone.utc) - timedelta(seconds=301)
        response = self.client.post(
            "/api/submissions",
            json=self._payload(gps_captured_at=captured_at.isoformat()),
        )

        self.assertEqual(response.status_code, 200, response.text)
        self.assertFalse(response.json()["geofence_verified"])
        self.assertIn("gps_timestamp_stale", response.json()["quality_flags"])

    def test_missing_accuracy_and_future_timestamp_are_rejected(self):
        invalid_payloads = (
            self._payload(latitude=None, longitude=None),
            self._payload(gps_accuracy=None),
            self._payload(gps_accuracy=101),
            self._payload(gps_captured_at=None),
            self._payload(
                gps_captured_at=datetime.now(timezone.utc).replace(tzinfo=None).isoformat(),
            ),
            self._payload(gps_captured_at=(datetime.now(timezone.utc) + timedelta(minutes=2)).isoformat()),
        )
        for payload in invalid_payloads:
            with self.subTest(payload=payload):
                response = self.client.post("/api/submissions", json=payload)
                self.assertEqual(response.status_code, 403, response.text)

    def test_non_geofenced_submission_does_not_require_capture_time(self):
        with SessionLocal() as db:
            form = db.get(Form, self.form_id)
            form.geofence_enabled = False
            db.commit()

        response = self.client.post(
            "/api/submissions",
            json=self._payload(
                latitude=None,
                longitude=None,
                gps_accuracy=None,
                gps_captured_at=None,
            ),
        )

        self.assertEqual(response.status_code, 200, response.text)

    def test_starter_tier_does_not_block_submission_after_legacy_monthly_limit(self):
        now = datetime.now(timezone.utc)
        with SessionLocal() as db:
            organization = db.get(Organization, self.organization_id)
            organization.plan = "starter"
            db.add_all([
                Submission(
                    organization_id=self.organization_id,
                    form_id=self.form_id,
                    enumerator_id=self.user_id,
                    instance_id=f"legacy-monthly-limit-{index}",
                    answers={"response": "ok"},
                    duration_seconds=30,
                    geofence_verified=True,
                    quality_flags=[],
                    submitted_at=now,
                    review_status="pending",
                )
                for index in range(1000)
            ])
            db.commit()

        accepted = self.client.post("/api/submissions", json=self._payload())

        self.assertEqual(accepted.status_code, 200, accepted.text)
        with SessionLocal() as db:
            self.assertEqual(
                db.query(Submission).filter_by(organization_id=self.organization_id).count(),
                1001,
            )

    def test_starter_tier_does_not_block_publishing_above_legacy_form_limit(self):
        valid_schema = {
            "schema_version": 1,
            "fields": [{"name": "answer", "label": "Answer", "type": "text", "required": True}],
            "groups": [],
        }
        with SessionLocal() as db:
            organization = db.get(Organization, self.organization_id)
            organization.plan = "starter"
            db.add_all([
                Form(
                    organization_id=self.organization_id,
                    title=f"Legacy form {index}",
                    schema=valid_schema,
                )
                for index in range(5)
            ])
            db.commit()

        main.app.dependency_overrides[main.current_user] = self._current_admin
        try:
            created = self.client.post(
                "/api/forms",
                json={"title": "Additional internal questionnaire", "schema": valid_schema},
            )
            self.assertEqual(created.status_code, 200, created.text)
            published = self._publish_questionnaire_draft(created.json()["id"])
        finally:
            main.app.dependency_overrides[main.current_user] = self._current_user

        self.assertGreater(published["id"], 0)
        with SessionLocal() as db:
            self.assertGreaterEqual(
                db.query(Form).filter_by(
                    organization_id=self.organization_id,
                    active=True,
                ).count(),
                7,
            )

    def test_user_profile_does_not_expose_legacy_subscription_tier(self):
        with SessionLocal() as db:
            organization = db.get(Organization, self.organization_id)
            organization.plan = "starter"
            db.commit()

        response = self.client.get("/api/me")

        self.assertEqual(response.status_code, 200, response.text)
        self.assertNotIn("plan", response.json()["organization"])

    def test_server_rejects_missing_required_and_unknown_answers_without_saving(self):
        for answers in ({}, {"response": "ok", "not_in_form": "forged"}):
            with self.subTest(answers=answers):
                response = self.client.post(
                    "/api/submissions",
                    json=self._payload(answers=answers),
                )
                self.assertEqual(response.status_code, 422, response.text)
        with SessionLocal() as db:
            self.assertEqual(db.query(Submission).filter_by(organization_id=self.organization_id).count(), 0)

    def test_published_versions_preserve_submission_schema_and_audit_linkage(self):
        with SessionLocal() as db:
            original_version = db.query(FormVersion).filter_by(
                form_id=self.form_id, version_number=1,
            ).one()
            original_version_id = original_version.id

        main.app.dependency_overrides[main.current_user] = self._current_admin
        try:
            response = self.client.post(
                f"/api/forms/{self.form_id}/versions",
                json={
                    "title": "Geofenced survey v2",
                    "schema": {
                        "fields": [{
                            "name": "new_response",
                            "label": "New response",
                            "type": "text",
                            "required": True,
                        }],
                        "groups": [],
                    },
                },
            )
            self.assertEqual(response.status_code, 200, response.text)
            self.assertEqual(response.json()["status"], "draft")
            published_form = self._publish_questionnaire_draft(response.json()["id"])
            new_version_id = published_form["version_id"]
            self.assertEqual(published_form["version_number"], 2)

            history = self.client.get(f"/api/forms/{self.form_id}/versions")
            self.assertEqual(history.status_code, 200, history.text)
            self.assertEqual([version["version_number"] for version in history.json()], [2, 1])
            self.assertEqual(history.json()[1]["schema"]["fields"][0]["name"], "response")
            current_forms = self.client.get("/api/forms")
            self.assertEqual(current_forms.status_code, 200, current_forms.text)
            self.assertEqual(current_forms.json()[0]["version_id"], new_version_id)
        finally:
            main.app.dependency_overrides[main.current_user] = self._current_user

        invalid_version = self.client.post(
            "/api/submissions",
            json=self._payload(form_version_id=999999),
        )
        self.assertEqual(invalid_version.status_code, 409, invalid_version.text)

        old_payload = self._payload(form_version_id=original_version_id)
        original_submission = self.client.post("/api/submissions", json=old_payload)
        self.assertEqual(original_submission.status_code, 200, original_submission.text)
        duplicate = self.client.post("/api/submissions", json=old_payload)
        self.assertEqual(duplicate.status_code, 200, duplicate.text)
        self.assertTrue(duplicate.json()["duplicate"])
        current_submission = self.client.post(
            "/api/submissions",
            json=self._payload(
                form_version_id=new_version_id,
                answers={"new_response": "ok"},
            ),
        )
        self.assertEqual(current_submission.status_code, 403, current_submission.text)
        with SessionLocal() as db:
            saved = db.query(Submission).filter_by(
                organization_id=self.organization_id,
            ).order_by(Submission.id).all()
            self.assertEqual([submission.form_version_id for submission in saved], [original_version_id])
            form = db.get(Form, self.form_id)
            self.assertEqual(form.current_version, 2)
            self.assertEqual(form.schema["fields"][0]["name"], "new_response")

    def test_assignment_remains_pinned_to_published_questionnaire_version(self):
        with SessionLocal() as db:
            project = Project(
                organization_id=self.organization_id,
                project_code=f"VERSION-{uuid.uuid4().hex[:8]}",
                name="Versioned fieldwork",
                created_by=self.admin_id,
            )
            db.query(Assignment).filter_by(
                organization_id=self.organization_id,
                project_id=self.project_id,
                form_id=self.form_id,
                enumerator_id=self.user_id,
            ).update({"status": "paused"})
            db.add(project)
            db.commit()
            project_id = project.id

        main.app.dependency_overrides[main.current_user] = self._current_admin
        try:
            assignment = self.client.post(
                f"/api/projects/{project_id}/assignments",
                json={"form_id": self.form_id, "enumerator_id": self.user_id},
            )
            self.assertEqual(assignment.status_code, 200, assignment.text)
            assignment_id = assignment.json()["id"]
            version_one_id = assignment.json()["form_version_id"]
            published = self.client.post(
                f"/api/forms/{self.form_id}/versions",
                json={
                    "schema": {
                        "fields": [{
                            "name": "new_response",
                            "label": "New response",
                            "type": "text",
                            "required": True,
                        }],
                        "groups": [],
                    },
                },
            )
            self.assertEqual(published.status_code, 200, published.text)
            version_two_id = self._publish_questionnaire_draft(
                published.json()["id"],
            )["version_id"]
        finally:
            main.app.dependency_overrides[main.current_user] = self._current_user

        available = self.client.get("/api/forms")
        self.assertEqual(available.status_code, 200, available.text)
        assigned_form = next(form for form in available.json() if form["id"] == self.form_id)
        self.assertEqual(assigned_form["version_id"], version_one_id)
        self.assertEqual(assigned_form["assignment_id"], assignment_id)
        blocked_version = self.client.get(
            f"/api/forms/{self.form_id}/versions/{version_two_id}",
        )
        self.assertEqual(blocked_version.status_code, 403, blocked_version.text)

        submission_payload = self._payload(
            form_version_id=version_one_id,
            assignment_id=assignment_id,
        )
        old_version_submission = self.client.post(
            "/api/submissions",
            json=submission_payload,
        )
        self.assertEqual(old_version_submission.status_code, 200, old_version_submission.text)
        self.assertEqual(old_version_submission.json()["assignment_id"], assignment_id)
        with SessionLocal() as db:
            stored_submission = db.query(Submission).filter_by(
                instance_id=submission_payload["instance_id"],
            ).first()
            self.assertEqual(stored_submission.assignment_id, assignment_id)
        new_version_submission = self.client.post(
            "/api/submissions",
            json=self._payload(
                form_version_id=version_two_id,
                answers={"new_response": "ok"},
            ),
        )
        self.assertEqual(new_version_submission.status_code, 403, new_version_submission.text)

        main.app.dependency_overrides[main.current_user] = self._current_admin
        try:
            paused = self.client.patch(
                f"/api/assignments/{assignment_id}",
                json={"status": "paused"},
            )
            self.assertEqual(paused.status_code, 200, paused.text)
        finally:
            main.app.dependency_overrides[main.current_user] = self._current_user

        paused_forms = self.client.get("/api/forms")
        self.assertNotIn(self.form_id, [form["id"] for form in paused_forms.json()])
        paused_submission = self.client.post(
            "/api/submissions",
            json=self._payload(form_version_id=version_one_id),
        )
        self.assertEqual(paused_submission.status_code, 403, paused_submission.text)

        main.app.dependency_overrides[main.current_user] = self._current_admin
        try:
            reassigned = self.client.post(
                f"/api/projects/{project_id}/assignments",
                json={"form_id": self.form_id, "enumerator_id": self.user_id},
            )
            self.assertEqual(reassigned.status_code, 200, reassigned.text)
            self.assertEqual(reassigned.json()["form_version_id"], version_one_id)
        finally:
            main.app.dependency_overrides[main.current_user] = self._current_user

        updated_form = next(
            form for form in self.client.get("/api/forms").json()
            if form["id"] == self.form_id
        )
        self.assertEqual(updated_form["version_id"], version_one_id)

    def test_submission_assignment_ownership_and_legacy_inference(self):
        with SessionLocal() as db:
            db.query(Assignment).filter_by(
                organization_id=self.organization_id,
                project_id=self.project_id,
                form_id=self.form_id,
                enumerator_id=self.user_id,
            ).update({"status": "paused"})
            other_enumerator = User(
                organization_id=self.organization_id,
                full_name="Other Enumerator",
                email=f"{uuid.uuid4().hex}@example.test",
                password_hash="unused",
                access_code="112233",
                role="enumerator",
                active=True,
            )
            db.add(other_enumerator)
            db.flush()
            other_enumerator_id = other_enumerator.id
            db.commit()
        main.app.dependency_overrides[main.current_user] = self._current_admin
        project = self.client.post(
            "/api/projects",
            json={"name": "Submission attribution study"},
        )
        self.assertEqual(project.status_code, 200, project.text)
        project_id = project.json()["id"]
        own_assignment = self.client.post(
            f"/api/projects/{project_id}/assignments",
            json={"form_id": self.form_id, "enumerator_id": self.user_id},
        )
        other_assignment = self.client.post(
            f"/api/projects/{project_id}/assignments",
            json={"form_id": self.form_id, "enumerator_id": other_enumerator_id},
        )
        self.assertEqual(own_assignment.status_code, 200, own_assignment.text)
        self.assertEqual(other_assignment.status_code, 200, other_assignment.text)
        own_assignment_id = own_assignment.json()["id"]
        other_assignment_id = other_assignment.json()["id"]

        main.app.dependency_overrides[main.current_user] = self._current_user
        denied = self.client.post(
            "/api/submissions",
            json=self._payload(assignment_id=other_assignment_id),
        )
        self.assertEqual(denied.status_code, 403, denied.text)

        payload = self._payload(assignment_id=own_assignment_id)
        accepted = self.client.post("/api/submissions", json=payload)
        self.assertEqual(accepted.status_code, 200, accepted.text)
        self.assertEqual(accepted.json()["assignment_id"], own_assignment_id)
        retry = self.client.post("/api/submissions", json=payload)
        self.assertEqual(retry.status_code, 200, retry.text)
        self.assertTrue(retry.json()["duplicate"])

        legacy_payload = self._payload()
        inferred = self.client.post("/api/submissions", json=legacy_payload)
        self.assertEqual(inferred.status_code, 200, inferred.text)
        self.assertEqual(inferred.json()["assignment_id"], own_assignment_id)

        main.app.dependency_overrides[main.current_user] = self._current_admin
        paused = self.client.patch(
            f"/api/assignments/{own_assignment_id}",
            json={"status": "paused"},
        )
        self.assertEqual(paused.status_code, 200, paused.text)
        main.app.dependency_overrides[main.current_user] = self._current_user
        paused_submission = self.client.post(
            "/api/submissions",
            json=self._payload(assignment_id=own_assignment_id),
        )
        self.assertEqual(paused_submission.status_code, 409, paused_submission.text)

    def test_assignment_instructions_are_audited_and_acknowledgement_resets_when_edited(self):
        with SessionLocal() as db:
            project = Project(
                organization_id=self.organization_id,
                project_code=f"INSTR-{uuid.uuid4().hex[:8]}",
                name="Instruction fieldwork",
                created_by=self.admin_id,
            )
            db.add(project)
            db.commit()
            project_id = project.id

        main.app.dependency_overrides[main.current_user] = self._current_admin
        try:
            created = self.client.post(
                f"/api/projects/{project_id}/assignments",
                json={"form_id": self.form_id, "enumerator_id": self.user_id},
            )
            self.assertEqual(created.status_code, 200, created.text)
            assignment_id = created.json()["id"]
            updated = self.client.patch(
                f"/api/assignments/{assignment_id}",
                json={"instructions": "Visit the market entrance before starting interviews."},
            )
            self.assertEqual(updated.status_code, 200, updated.text)
            self.assertIsNotNone(updated.json()["instructions_updated_at"])
            self.assertIsNone(updated.json()["instructions_acknowledged_at"])
            too_long = self.client.patch(
                f"/api/assignments/{assignment_id}",
                json={"instructions": "x" * 2001},
            )
            self.assertEqual(too_long.status_code, 422, too_long.text)
        finally:
            main.app.dependency_overrides[main.current_user] = self._current_user

        listed = self.client.get("/api/assignments")
        self.assertEqual(listed.status_code, 200, listed.text)
        assignment = next(row for row in listed.json() if row["id"] == assignment_id)
        self.assertEqual(assignment["instructions"], "Visit the market entrance before starting interviews.")
        self.assertIsNone(assignment["instructions_acknowledged_at"])
        forbidden_edit = self.client.patch(
            f"/api/assignments/{assignment_id}",
            json={"instructions": "Attempted enumerator edit"},
        )
        self.assertEqual(forbidden_edit.status_code, 403, forbidden_edit.text)

        acknowledgement = self.client.post(f"/api/assignments/{assignment_id}/acknowledge")
        self.assertEqual(acknowledgement.status_code, 200, acknowledgement.text)
        self.assertIsNotNone(acknowledgement.json()["instructions_acknowledged_at"])
        repeated_acknowledgement = self.client.post(f"/api/assignments/{assignment_id}/acknowledge")
        self.assertEqual(repeated_acknowledgement.status_code, 200, repeated_acknowledgement.text)
        self.assertEqual(
            repeated_acknowledgement.json()["instructions_acknowledged_at"],
            acknowledgement.json()["instructions_acknowledged_at"],
        )

        with SessionLocal() as db:
            self.assertEqual(
                db.query(AuditLog).filter_by(
                    organization_id=self.organization_id,
                    actor_id=self.user_id,
                    action="assignment.instructions.acknowledged",
                ).count(),
                1,
            )

        main.app.dependency_overrides[main.current_user] = self._current_admin
        try:
            changed = self.client.patch(
                f"/api/assignments/{assignment_id}",
                json={"instructions": "Check in with the area supervisor first."},
            )
            self.assertEqual(changed.status_code, 200, changed.text)
            self.assertIsNone(changed.json()["instructions_acknowledged_at"])
        finally:
            main.app.dependency_overrides[main.current_user] = self._current_user

        refreshed = self.client.get("/api/assignments")
        self.assertEqual(refreshed.status_code, 200, refreshed.text)
        assignment = next(row for row in refreshed.json() if row["id"] == assignment_id)
        self.assertEqual(assignment["instructions"], "Check in with the area supervisor first.")
        self.assertIsNone(assignment["instructions_acknowledged_at"])

    def test_situation_room_map_search_and_private_reverse_geocoding(self):
        location_schema = {
            "fields": [
                {"name": "response", "label": "Response", "type": "text"},
                {"name": "landmark", "label": "Landmark", "type": "text"},
                {"name": "lga", "label": "LGA", "type": "text"},
                {"name": "state", "label": "State", "type": "text"},
                {"name": "household_id", "label": "Household", "type": "text"},
                {"name": "access_code", "label": "Access code", "type": "text"},
            ],
            "groups": [],
        }
        with SessionLocal() as db:
            db.get(Form, self.form_id).schema = location_schema
            version = db.query(FormVersion).filter_by(form_id=self.form_id).one()
            version.schema = location_schema
            db.commit()
        response = self.client.post(
            "/api/submissions",
            json=self._payload(answers={
                "response": "ok",
                "landmark": "Alausa Gate",
                "lga": "Ikeja",
                "state": "Lagos",
                "household_id": "HH-145",
                "access_code": "AC-991",
            }),
        )
        self.assertEqual(response.status_code, 200, response.text)
        submission_id = response.json()["id"]
        main.app.dependency_overrides[main.require_supervisor] = self._current_admin
        try:
            for term in ("Alausa Gate", "Ikeja", "Lagos", "Test Enumerator", "HH-145", "AC-991"):
                result = self.client.get(
                    "/api/situation-room/map-data",
                    params={"hours": 168, "search": term},
                )
                self.assertEqual(result.status_code, 200, result.text)
                self.assertEqual(
                    [item["id"] for item in result.json()["interviews"]],
                    [submission_id],
                    term,
                )
            wildcard = self.client.get(
                "/api/situation-room/map-data",
                params={"hours": 168, "search": "%"},
            )
            self.assertEqual(wildcard.status_code, 200, wildcard.text)
            self.assertEqual(wildcard.json()["interviews"], [])
            too_long = self.client.get(
                "/api/situation-room/map-data",
                params={"hours": 168, "search": "x" * 121},
            )
            self.assertEqual(too_long.status_code, 422)

            with patch.object(main.settings, "reverse_geocoder_url", ""):
                field_result = self.client.get(
                    f"/api/submissions/{submission_id}/location",
                )
            self.assertEqual(field_result.status_code, 200, field_result.text)
            self.assertEqual(field_result.json()["latitude"], 6.5)
            self.assertEqual(field_result.json()["longitude"], 3.4)
            self.assertEqual(field_result.json()["accuracy"], 10)
            self.assertEqual(field_result.json()["landmark"], "Alausa Gate")
            self.assertEqual(field_result.json()["geocoding_status"], "field_reported")

            geocoder_response = Mock()
            geocoder_response.status_code = 200
            geocoder_response.json.return_value = {
                "name": "CMRG Research Hub",
                "display_name": "CMRG Research Hub, Allen Avenue, Ikeja, Lagos",
                "address": {"road": "Allen Avenue", "city": "Ikeja"},
            }
            with (
                patch.object(
                    main.settings,
                    "reverse_geocoder_url",
                    "http://private-geocoder.local",
                ),
                patch(
                    "httpx.AsyncClient.get",
                    new=AsyncMock(return_value=geocoder_response),
                ) as geocode,
            ):
                reverse_result = self.client.get(
                    f"/api/submissions/{submission_id}/location",
                )
            self.assertEqual(reverse_result.status_code, 200, reverse_result.text)
            self.assertEqual(
                reverse_result.json()["landmark"],
                "CMRG Research Hub · Ikeja",
            )
            self.assertEqual(
                reverse_result.json()["geocoding_status"],
                "reverse_geocoded",
            )
            self.assertTrue(geocode.await_args.args[0].endswith("/reverse"))
        finally:
            main.app.dependency_overrides.pop(main.require_supervisor, None)

    def test_audio_review_status_is_persisted_and_written_to_admin_audit(self):
        response = self.client.post(
            "/api/submissions",
            json=self._payload(),
        )
        self.assertEqual(response.status_code, 200, response.text)
        submission_id = response.json()["id"]
        audio_contents = b"private-aac-audio"
        uploaded = self.client.post(
            f"/api/media?submission_id={submission_id}",
            files={"file": ("interview.aac", audio_contents, "audio/aac")},
        )
        self.assertEqual(uploaded.status_code, 200, uploaded.text)
        media_id = uploaded.json()["id"]
        denied = self.client.patch(
            f"/api/media/{media_id}/review",
            json={"status": "verified"},
        )
        self.assertEqual(denied.status_code, 403, denied.text)
        with SessionLocal() as db:
            db.get(User, self.admin_id).role = "situation_room_officer"
            db.commit()
        main.app.dependency_overrides[main.require_supervisor] = self._current_admin
        try:
            reviewed = self.client.patch(
                f"/api/media/{media_id}/review",
                json={"status": "verified"},
            )
            self.assertEqual(reviewed.status_code, 200, reviewed.text)
            self.assertEqual(reviewed.json()["audio_review_status"], "verified")
            listed = self.client.get(f"/api/submissions/{submission_id}/media")
            self.assertEqual(listed.status_code, 200, listed.text)
            self.assertEqual(listed.json()[0]["audio_review_status"], "verified")
            self.assertIsNotNone(listed.json()[0]["audio_reviewed_at"])
            with SessionLocal() as db:
                audit = db.query(AdminAuditLog).filter_by(
                    action="media.audio_reviewed",
                    resource_id=str(media_id),
                ).one()
                self.assertEqual(audit.details["status"], "verified")
                self.assertEqual(audit.details["submission_id"], submission_id)

            flagged = self.client.patch(
                f"/api/media/{media_id}/review",
                json={"status": "issue", "note": "Audio is incomplete"},
            )
            self.assertEqual(flagged.status_code, 200, flagged.text)
            self.assertEqual(flagged.json()["audio_review_status"], "issue")
        finally:
            main.app.dependency_overrides.pop(main.require_supervisor, None)

    def test_filtered_submission_zip_contains_csv_and_integrity_checked_media(self):
        response = self.client.post(
            "/api/submissions",
            json=self._payload(answers={"response": "zip export"}),
        )
        self.assertEqual(response.status_code, 200, response.text)
        submission_id = response.json()["id"]
        media_contents = b"audio evidence bytes"
        uploaded = self.client.post(
            f"/api/media?submission_id={submission_id}",
            files={"file": ("../interview.aac", media_contents, "audio/aac")},
        )
        self.assertEqual(uploaded.status_code, 200, uploaded.text)
        main.app.dependency_overrides[main.require_data_access] = self._current_admin
        try:
            exported = self.client.get(
                "/api/submissions/export.zip",
                params={"project_id": self.project_id},
            )
            self.assertEqual(exported.status_code, 200, exported.text)
            self.assertTrue(exported.headers["content-type"].startswith("application/zip"))
            with zipfile.ZipFile(BytesIO(exported.content)) as archive:
                names = archive.namelist()
                self.assertIn("submissions.csv", names)
                self.assertIn("media/index.csv", names)
                media_name = next(name for name in names if name.startswith(f"media/{submission_id}/"))
                self.assertNotIn("..", media_name)
                self.assertEqual(archive.read(media_name), media_contents)
                self.assertIn(
                    f",{media_name}",
                    archive.read("media/index.csv").decode("utf-8-sig"),
                )
                self.assertIn(
                    str(submission_id),
                    archive.read("submissions.csv").decode("utf-8-sig"),
                )

            with SessionLocal() as db:
                stored_name = db.get(MediaAsset, uploaded.json()["id"]).stored_name
            media_path = _temp_path / "uploads" / str(self.organization_id) / stored_name
            media_path.write_bytes(b"tampered audio evidence")
            corrupted = self.client.get(
                "/api/submissions/export.zip",
                params={"project_id": self.project_id},
            )
            self.assertEqual(corrupted.status_code, 409, corrupted.text)
        finally:
            main.app.dependency_overrides.pop(main.require_data_access, None)

    def test_supervisor_can_review_submission_media_and_access_is_audited(self):
        with SessionLocal() as db:
            project = Project(
                organization_id=self.organization_id,
                project_code=f"MEDIA-{uuid.uuid4().hex[:8]}",
                name="Media review project",
                created_by=self.admin_id,
            )
            db.add(project)
            db.flush()
            db.get(Form, self.form_id).project_id = project.id
            db.add(ProjectMembership(
                organization_id=self.organization_id,
                project_id=project.id,
                user_id=self.user_id,
                added_by=self.admin_id,
            ))
            db.query(Assignment).filter_by(
                organization_id=self.organization_id,
                project_id=self.project_id,
                form_id=self.form_id,
                enumerator_id=self.user_id,
            ).update({"project_id": project.id})
            db.commit()
        response = self.client.post("/api/submissions", json=self._payload())
        self.assertEqual(response.status_code, 200, response.text)
        submission_id = response.json()["id"]
        stored_name = f"{uuid.uuid4().hex}.jpg"
        media_contents = b"private interview photo"
        media_path = _temp_path / "uploads" / str(self.organization_id) / stored_name
        media_path.parent.mkdir(parents=True, exist_ok=True)
        media_path.write_bytes(media_contents)
        with SessionLocal() as db:
            db.add(MediaAsset(
                organization_id=self.organization_id,
                submission_id=submission_id,
                uploader_id=self.user_id,
                original_name="interview.jpg",
                stored_name=stored_name,
                content_type="image/jpeg",
                size_bytes=len(media_contents),
                sha256=hashlib.sha256(media_contents).hexdigest(),
            ))
            user = db.get(User, self.user_id)
            user.role = "supervisor"
            db.commit()
        try:
            listed = self.client.get(f"/api/submissions/{submission_id}/media")
            self.assertEqual(listed.status_code, 200, listed.text)
            self.assertEqual(len(listed.json()), 1)
            self.assertTrue(listed.json()[0]["available"])
            media_id = listed.json()[0]["id"]

            downloaded = self.client.get(f"/api/media/{media_id}")
            self.assertEqual(downloaded.status_code, 200, downloaded.text)
            self.assertEqual(downloaded.content, media_contents)
            self.assertEqual(downloaded.headers["cache-control"], "no-store")
            self.assertEqual(downloaded.headers["x-content-type-options"], "nosniff")
            media_path.write_bytes(b"tampered interview photo")
            corrupted = self.client.get(f"/api/media/{media_id}")
            self.assertEqual(corrupted.status_code, 409, corrupted.text)
        finally:
            main.app.dependency_overrides[main.current_user] = self._current_admin
            with SessionLocal() as db:
                actions = {
                    row.action for row in db.query(AuditLog).filter_by(
                        organization_id=self.organization_id,
                    ).all()
                }
            main.app.dependency_overrides[main.current_user] = self._current_user
        self.assertIn("submission.media_listed", actions)
        self.assertIn("media.viewed", actions)
        self.assertIn("media.integrity_failed", actions)

    def test_supervisor_media_requires_membership_in_submission_project(self):
        with SessionLocal() as db:
            project = Project(
                organization_id=self.organization_id,
                project_code=f"MEDIA-{uuid.uuid4().hex[:8]}",
                name="Submission media project",
                created_by=self.admin_id,
            )
            unrelated_project = Project(
                organization_id=self.organization_id,
                project_code=f"MEDIA-{uuid.uuid4().hex[:8]}",
                name="Unrelated media project",
                created_by=self.admin_id,
            )
            db.add_all([project, unrelated_project])
            db.flush()
            db.get(Form, self.form_id).project_id = project.id
            db.add(ProjectMembership(
                organization_id=self.organization_id,
                project_id=unrelated_project.id,
                user_id=self.user_id,
                added_by=self.admin_id,
            ))
            db.commit()

        response = self.client.post("/api/submissions", json=self._payload())
        self.assertEqual(response.status_code, 200, response.text)
        submission_id = response.json()["id"]
        stored_name = f"{uuid.uuid4().hex}.jpg"
        media_contents = b"out-of-project interview photo"
        media_path = _temp_path / "uploads" / str(self.organization_id) / stored_name
        media_path.parent.mkdir(parents=True, exist_ok=True)
        media_path.write_bytes(media_contents)
        with SessionLocal() as db:
            asset = MediaAsset(
                organization_id=self.organization_id,
                submission_id=submission_id,
                uploader_id=self.user_id,
                original_name="interview.jpg",
                stored_name=stored_name,
                content_type="image/jpeg",
                size_bytes=len(media_contents),
                sha256=hashlib.sha256(media_contents).hexdigest(),
            )
            db.add(asset)
            user = db.get(User, self.user_id)
            user.role = "supervisor"
            db.commit()
            media_id = asset.id

        self.assertEqual(
            self.client.get(f"/api/submissions/{submission_id}/media").status_code,
            404,
        )
        self.assertEqual(self.client.get(f"/api/media/{media_id}").status_code, 404)

    def test_identity_media_requires_supervisor_project_membership(self):
        assignment_id = self._create_identity_assignment()
        upload_key = f"identity-{uuid.uuid4().hex}"
        asset = self._upload_identity_selfie(upload_key)
        payload = self._identity_payload(assignment_id, asset, upload_key)
        created = self.client.post("/api/identity-verifications", json=payload)
        self.assertEqual(created.status_code, 200, created.text)
        submitted = self.client.post(
            f"/api/identity-verifications/{created.json()['id']}/submit",
        )
        self.assertEqual(submitted.status_code, 200, submitted.text)

        with SessionLocal() as db:
            assignment = db.get(Assignment, assignment_id)
            target_project_id = assignment.project_id
            unrelated_project = Project(
                organization_id=self.organization_id,
                project_code=f"IDENTITY-{uuid.uuid4().hex[:8]}",
                name="Unrelated identity project",
                created_by=self.admin_id,
            )
            db.add(unrelated_project)
            db.flush()
            db.add(ProjectMembership(
                organization_id=self.organization_id,
                project_id=unrelated_project.id,
                user_id=self.user_id,
                added_by=self.admin_id,
            ))
            db.get(User, self.user_id).role = "supervisor"
            db.commit()

        self.assertEqual(self.client.get(f"/api/media/{asset['id']}").status_code, 404)
        with SessionLocal() as db:
            db.add(ProjectMembership(
                organization_id=self.organization_id,
                project_id=target_project_id,
                user_id=self.user_id,
                added_by=self.admin_id,
            ))
            db.commit()
        authorized = self.client.get(f"/api/media/{asset['id']}")
        self.assertEqual(authorized.status_code, 200, authorized.text)

    def test_media_review_denies_data_analysts_and_is_tenant_scoped(self):
        response = self.client.post("/api/submissions", json=self._payload())
        self.assertEqual(response.status_code, 200, response.text)
        submission_id = response.json()["id"]
        stored_name = f"{uuid.uuid4().hex}.jpg"
        with SessionLocal() as db:
            asset = MediaAsset(
                organization_id=self.organization_id,
                submission_id=submission_id,
                uploader_id=self.user_id,
                original_name="interview.jpg",
                stored_name=stored_name,
                content_type="image/jpeg",
                size_bytes=1,
                sha256="d" * 64,
            )
            foreign_org = Organization(name="Other workspace", slug=f"other-{uuid.uuid4().hex}")
            db.add_all([asset, foreign_org])
            db.flush()
            foreign_user = User(
                organization_id=foreign_org.id,
                full_name="Foreign Supervisor",
                email=f"{uuid.uuid4().hex}@example.test",
                password_hash="unused",
                access_code="987654",
                role="supervisor",
            )
            db.add(foreign_user)
            db.commit()
            media_id = asset.id
            foreign_user_id = foreign_user.id
            current_user = db.get(User, self.user_id)
            current_user.role = "data_analyst"
            db.commit()

        denied_list = self.client.get(f"/api/submissions/{submission_id}/media")
        denied_download = self.client.get(f"/api/media/{media_id}")
        self.assertEqual(denied_list.status_code, 403)
        self.assertEqual(denied_download.status_code, 403)
        denied_upload = self.client.post(
            "/api/media",
            params={"submission_id": submission_id},
            files={
                "file": (
                    "evidence.jpg",
                    b"evidence",
                    "image/jpeg",
                ),
            },
        )
        self.assertEqual(denied_upload.status_code, 403)

        main.app.dependency_overrides[main.current_user] = lambda: self._load_user(foreign_user_id)
        try:
            self.assertEqual(
                self.client.get(f"/api/submissions/{submission_id}/media").status_code,
                404,
            )
            self.assertEqual(self.client.get(f"/api/media/{media_id}").status_code, 404)
            foreign_upload = self.client.post(
                "/api/media",
                params={"submission_id": submission_id},
                files={
                    "file": (
                        "foreign-evidence.jpg",
                        b"foreign evidence",
                        "image/jpeg",
                    ),
                },
            )
            self.assertEqual(foreign_upload.status_code, 404)
        finally:
            main.app.dependency_overrides[main.current_user] = self._current_user

    def _create_identity_assignment(self):
        with SessionLocal() as db:
            project = Project(
                organization_id=self.organization_id,
                project_code=f"ID-{uuid.uuid4().hex[:8]}",
                name="Identity review project",
                created_by=self.admin_id,
            )
            db.add(project)
            db.flush()
            assignment = main.Assignment(
                organization_id=self.organization_id,
                project_id=project.id,
                form_id=self.form_id,
                enumerator_id=self.user_id,
                assigned_by=self.admin_id,
            )
            db.add(assignment)
            db.commit()
            return assignment.id

    def _upload_identity_selfie(self, upload_key):
        contents = b"reviewable selfie capture"
        response = self.client.post(
            "/api/media",
            data={"upload_key": upload_key},
            files={"file": ("selfie.jpg", contents, "image/jpeg")},
        )
        self.assertEqual(response.status_code, 200, response.text)
        self.assertEqual(response.json()["sha256"], hashlib.sha256(contents).hexdigest())
        return response.json()

    def _identity_payload(self, assignment_id, asset, upload_key, **overrides):
        now = datetime.now(timezone.utc)
        payload = {
            "assignment_id": assignment_id,
            "media_asset_id": asset["id"],
            "upload_key": upload_key,
            "latitude": 6.5244,
            "longitude": 3.3792,
            "accuracy": 8.5,
            "captured_at": (now - timedelta(seconds=3)).isoformat(),
            "gps_captured_at": (now - timedelta(seconds=5)).isoformat(),
            "challenge": "turn_head",
            "consent_given": True,
            "consented_at": (now - timedelta(seconds=6)).isoformat(),
        }
        payload.update(overrides)
        return payload

    def test_identity_capture_is_idempotent_submitted_and_reviewable(self):
        assignment_id = self._create_identity_assignment()
        upload_key = f"identity-{uuid.uuid4().hex}"
        asset = self._upload_identity_selfie(upload_key)
        payload = self._identity_payload(assignment_id, asset, upload_key)

        created = self.client.post("/api/identity-verifications", json=payload)
        self.assertEqual(created.status_code, 200, created.text)
        self.assertEqual(created.json()["status"], "pending_review")
        self.assertIsNone(created.json()["submitted_at"])
        self.assertEqual(created.json()["media_sha256"], asset["sha256"])

        retried = self.client.post("/api/identity-verifications", json=payload)
        self.assertEqual(retried.status_code, 200, retried.text)
        self.assertEqual(retried.json()["id"], created.json()["id"])
        changed_metadata = dict(payload, latitude=6.6)
        conflict = self.client.post(
            "/api/identity-verifications",
            json=changed_metadata,
        )
        self.assertEqual(conflict.status_code, 409)

        owner_list = self.client.get("/api/identity-verifications")
        self.assertEqual(owner_list.status_code, 200, owner_list.text)
        self.assertEqual(len(owner_list.json()), 1)
        self.assertIsNone(owner_list.json()[0]["submitted_at"])
        verification_id = created.json()["id"]

        submitted = self.client.post(
            f"/api/identity-verifications/{verification_id}/submit",
        )
        self.assertEqual(submitted.status_code, 200, submitted.text)
        self.assertIsNotNone(submitted.json()["submitted_at"])
        self.assertEqual(
            self.client.post(
                f"/api/identity-verifications/{verification_id}/submit",
            ).status_code,
            200,
        )

        main.app.dependency_overrides[main.current_user] = self._current_admin
        try:
            review_queue = self.client.get(
                "/api/identity-verifications?status=pending_review",
            )
            self.assertEqual(review_queue.status_code, 200, review_queue.text)
            self.assertEqual([row["id"] for row in review_queue.json()], [verification_id])
            downloaded = self.client.get(f"/api/media/{asset['id']}")
            self.assertEqual(downloaded.status_code, 200, downloaded.text)
            self.assertEqual(downloaded.headers["cache-control"], "no-store")
            reviewed = self.client.post(
                f"/api/identity-verifications/{verification_id}/review",
                json={"status": "verified", "note": "Reviewed by supervisor"},
            )
            self.assertEqual(reviewed.status_code, 200, reviewed.text)
            self.assertEqual(reviewed.json()["status"], "verified")
            self.assertEqual(reviewed.json()["reviewed_by"], self.admin_id)
            repeated_review = self.client.post(
                f"/api/identity-verifications/{verification_id}/review",
                json={"status": "verified", "note": "Reviewed by supervisor"},
            )
            self.assertEqual(repeated_review.status_code, 200)
            changed_review = self.client.post(
                f"/api/identity-verifications/{verification_id}/review",
                json={"status": "failed", "note": "Different decision"},
            )
            self.assertEqual(changed_review.status_code, 409)
        finally:
            main.app.dependency_overrides[main.current_user] = self._current_user

        owner_history = self.client.get("/api/identity-verifications")
        self.assertEqual(owner_history.status_code, 200, owner_history.text)
        self.assertEqual(owner_history.json()[0]["status"], "verified")

    def test_identity_capture_requires_consent_and_same_tenant_assignment(self):
        assignment_id = self._create_identity_assignment()
        upload_key = f"identity-{uuid.uuid4().hex}"
        asset = self._upload_identity_selfie(upload_key)
        payload = self._identity_payload(assignment_id, asset, upload_key)
        no_consent = self.client.post(
            "/api/identity-verifications",
            json=dict(payload, consent_given=False),
        )
        self.assertEqual(no_consent.status_code, 422)

        with SessionLocal() as db:
            foreign_org = Organization(
                name="Other identity workspace",
                slug=f"identity-other-{uuid.uuid4().hex}",
            )
            db.add(foreign_org)
            db.flush()
            foreign_project = Project(
                organization_id=foreign_org.id,
                project_code=f"ID-{uuid.uuid4().hex[:8]}",
                name="Other identity project",
                created_by=self.admin_id,
            )
            db.add(foreign_project)
            db.flush()
            foreign_form = Form(
                organization_id=foreign_org.id,
                title="Other identity form",
                schema={"fields": [], "groups": []},
            )
            db.add(foreign_form)
            db.flush()
            foreign_assignment = main.Assignment(
                organization_id=foreign_org.id,
                project_id=foreign_project.id,
                form_id=foreign_form.id,
                enumerator_id=self.user_id,
                assigned_by=self.admin_id,
            )
            db.add(foreign_assignment)
            db.commit()
            foreign_assignment_id = foreign_assignment.id

        cross_tenant = self.client.post(
            "/api/identity-verifications",
            json=dict(payload, assignment_id=foreign_assignment_id),
        )
        self.assertEqual(cross_tenant.status_code, 404)

    def test_identity_review_is_supervisor_only_and_tenant_scoped(self):
        assignment_id = self._create_identity_assignment()
        upload_key = f"identity-{uuid.uuid4().hex}"
        asset = self._upload_identity_selfie(upload_key)
        created = self.client.post(
            "/api/identity-verifications",
            json=self._identity_payload(assignment_id, asset, upload_key),
        )
        self.assertEqual(created.status_code, 200, created.text)
        verification_id = created.json()["id"]
        submitted = self.client.post(
            f"/api/identity-verifications/{verification_id}/submit",
        )
        self.assertEqual(submitted.status_code, 200, submitted.text)

        denied = self.client.post(
            f"/api/identity-verifications/{verification_id}/review",
            json={"status": "failed", "note": "Enumerator cannot review own capture"},
        )
        self.assertEqual(denied.status_code, 403)
        with SessionLocal() as db:
            foreign_org = Organization(
                name="Foreign identity reviewer workspace",
                slug=f"identity-reviewer-{uuid.uuid4().hex}",
            )
            db.add(foreign_org)
            db.flush()
            foreign_supervisor = User(
                organization_id=foreign_org.id,
                full_name="Foreign Supervisor",
                email=f"{uuid.uuid4().hex}@example.test",
                password_hash="unused",
                access_code="987654",
                role="supervisor",
            )
            db.add(foreign_supervisor)
            db.commit()
            foreign_supervisor_id = foreign_supervisor.id

        main.app.dependency_overrides[main.current_user] = (
            lambda: self._load_user(foreign_supervisor_id)
        )
        try:
            self.assertEqual(
                self.client.get("/api/identity-verifications").json(),
                [],
            )
            self.assertEqual(
                self.client.get(f"/api/media/{asset['id']}").status_code,
                404,
            )
            self.assertEqual(
                self.client.post(
                    f"/api/identity-verifications/{verification_id}/review",
                    json={"status": "verified", "note": ""},
                ).status_code,
                404,
            )
        finally:
            main.app.dependency_overrides[main.current_user] = self._current_user

    def test_media_answers_must_reference_an_asset_owned_by_current_user(self):
        with SessionLocal() as db:
            form = db.get(Form, self.form_id)
            form.schema = {
                "fields": [{
                    "name": "photo",
                    "label": "Photo",
                    "type": "photo",
                    "required": True,
                }],
                "groups": [],
            }
            db.query(FormVersion).filter_by(
                form_id=form.id, version_number=form.current_version,
            ).one().schema = form.schema
            other_user = User(
                organization_id=self.organization_id,
                full_name="Other Enumerator",
                email=f"{uuid.uuid4().hex}@example.test",
                password_hash="unused",
                access_code="654321",
                role="enumerator",
            )
            db.add(other_user)
            db.flush()
            foreign_asset = main.MediaAsset(
                organization_id=self.organization_id,
                uploader_id=other_user.id,
                original_name="photo.jpg",
                stored_name=f"{uuid.uuid4().hex}.jpg",
                content_type="image/jpeg",
                size_bytes=1,
                sha256="a" * 64,
            )
            db.add(foreign_asset)
            db.commit()
            foreign_media_id = foreign_asset.id

        response = self.client.post(
            "/api/submissions",
            json=self._payload(answers={
                "photo": {
                    "media_id": foreign_media_id,
                    "name": "photo.jpg",
                    "content_type": "image/jpeg",
                    "size_bytes": 1,
                },
            }),
        )

        self.assertEqual(response.status_code, 403, response.text)
        with SessionLocal() as db:
            self.assertEqual(db.query(Submission).filter_by(organization_id=self.organization_id).count(), 0)

    def test_owned_media_asset_is_linked_when_submission_is_accepted(self):
        with SessionLocal() as db:
            form = db.get(Form, self.form_id)
            form.schema = {
                "fields": [{
                    "name": "photo",
                    "label": "Photo",
                    "type": "photo",
                    "required": True,
                }],
                "groups": [],
            }
            db.query(FormVersion).filter_by(
                form_id=form.id, version_number=form.current_version,
            ).one().schema = form.schema
            asset = main.MediaAsset(
                organization_id=self.organization_id,
                uploader_id=self.user_id,
                original_name="photo.jpg",
                stored_name=f"{uuid.uuid4().hex}.jpg",
                content_type="image/jpeg",
                size_bytes=1,
                sha256="b" * 64,
            )
            db.add(asset)
            db.commit()
            media_id = asset.id

        response = self.client.post(
            "/api/submissions",
            json=self._payload(answers={
                "photo": {
                    "media_id": media_id,
                    "name": "photo.jpg",
                    "content_type": "image/jpeg",
                    "size_bytes": 1,
                },
            }),
        )

        self.assertEqual(response.status_code, 200, response.text)
        with SessionLocal() as db:
            asset = db.get(main.MediaAsset, media_id)
            self.assertEqual(asset.submission_id, response.json()["id"])

    def test_inactive_account_cannot_log_in_use_existing_token_or_open_live_socket(self):
        with SessionLocal() as db:
            user = db.get(User, self.user_id)
            user.active = False
            user.role = "supervisor"
            db.commit()

        with patch.object(main, "verify_password", return_value=True):
            login_response = self.client.post(
                "/api/auth/login",
                json={"email": self._current_user().email, "password": "valid-password"},
            )
        self.assertEqual(login_response.status_code, 403, login_response.text)
        self.assertIn("suspended", login_response.json()["detail"].lower())

        token = main.make_token(self.user_id)
        override = main.app.dependency_overrides.pop(main.current_user)
        try:
            me_response = self.client.get(
                "/api/me",
                headers={"Authorization": f"Bearer {token}"},
            )
        finally:
            main.app.dependency_overrides[main.current_user] = override
        self.assertEqual(me_response.status_code, 401, me_response.text)

        with self.assertRaises(WebSocketDisconnect) as disconnect:
            with self.client.websocket_connect(
                f"/api/live/{self.organization_id}",
                subprotocols=["cmrg-auth", token],
            ) as websocket:
                websocket.receive_json()
        self.assertEqual(disconnect.exception.code, 1008)

    def test_phone_otp_request_has_a_persistent_per_phone_cooldown(self):
        class SmsResponse:
            def raise_for_status(self):
                return None

        class SmsClient:
            async def __aenter__(self):
                return self

            async def __aexit__(self, *args):
                return False

            async def post(self, *args, **kwargs):
                return SmsResponse()

        with patch.dict(os.environ, {"SMS_WEBHOOK_URL": "https://sms.example.test/send"}):
            with patch("httpx.AsyncClient", return_value=SmsClient()):
                payload = {"phone": "+2348012345678"}
                first = self.client.post("/api/auth/phone/request-otp", json=payload)
                second = self.client.post("/api/auth/phone/request-otp", json=payload)
        self.assertEqual(first.status_code, 200, first.text)
        self.assertEqual(second.status_code, 429, second.text)
        self.assertEqual(second.headers.get("Retry-After"), "60")

    @unittest.skip("Live WebSocket channels are intentionally disabled in this CMRG stabilization build")
    def test_password_change_revokes_old_http_and_websocket_tokens(self):
        with SessionLocal() as db:
            user = db.get(User, self.user_id)
            user.role = "supervisor"
            db.commit()
        token = main.make_token(self.user_id)
        override = main.app.dependency_overrides.pop(main.current_user)
        try:
            with patch.object(main, "verify_password", return_value=True), patch.object(main, "hash_password", return_value="updated-hash"):
                oversized = self.client.patch(
                    "/api/me/password",
                    headers={"Authorization": f"Bearer {token}"},
                    json={"current_password": "current", "new_password": "é" * 37},
                )
                self.assertEqual(oversized.status_code, 422, oversized.text)
                with self.client.websocket_connect(
                    f"/api/live/{self.organization_id}",
                    subprotocols=["cmrg-auth", token],
                ) as websocket:
                    response = self.client.patch(
                        "/api/me/password",
                        headers={"Authorization": f"Bearer {token}"},
                        json={"current_password": "current", "new_password": "long-enough-password"},
                    )
                    self.assertEqual(response.status_code, 200, response.text)
                    with self.assertRaises(WebSocketDisconnect) as active_disconnect:
                        websocket.receive_json()
                    self.assertEqual(active_disconnect.exception.code, 1008)
            self.assertEqual(response.status_code, 200, response.text)
            new_token = response.json()["token"]
            old_response = self.client.get("/api/me", headers={"Authorization": f"Bearer {token}"})
            new_response = self.client.get("/api/me", headers={"Authorization": f"Bearer {new_token}"})
            self.assertEqual(old_response.status_code, 401, old_response.text)
            self.assertEqual(new_response.status_code, 200, new_response.text)
            with self.assertRaises(WebSocketDisconnect) as disconnect:
                with self.client.websocket_connect(
                    f"/api/live/{self.organization_id}",
                    subprotocols=["cmrg-auth", token],
                ) as websocket:
                    websocket.receive_json()
            self.assertEqual(disconnect.exception.code, 1008)
        finally:
            main.app.dependency_overrides[main.current_user] = override

    @unittest.skip("Live WebSocket channels are intentionally disabled in this CMRG stabilization build")
    def test_live_socket_uses_auth_subprotocol_without_token_in_url(self):
        with SessionLocal() as db:
            user = db.get(User, self.user_id)
            user.role = "supervisor"
            db.commit()
        token = main.make_token(self.user_id)

        with self.client.websocket_connect(
            f"/api/live/{self.organization_id}",
            subprotocols=["cmrg-auth", token],
        ) as websocket:
            self.assertEqual(websocket.accepted_subprotocol, "cmrg-auth")
            websocket.close()

    @unittest.skip("Live WebSocket channels are intentionally disabled in this CMRG stabilization build")
    def test_live_socket_accepts_cookie_auth_without_unoffered_subprotocol(self):
        with SessionLocal() as db:
            user = db.get(User, self.reviewer_id)
            user.role = "org_admin"
            db.commit()
        token = main.make_token(self.reviewer_id)

        with self.client.websocket_connect(
            f"/api/live/{self.organization_id}",
            headers={
                "Origin": "http://localhost:5173",
                "Cookie": f"cmrg_session={token}",
            },
        ) as websocket:
            self.assertIsNone(websocket.accepted_subprotocol)
            response = self.client.post(
                "/api/submissions",
                json=self._payload(),
            )
            self.assertEqual(response.status_code, 200, response.text)
            event = websocket.receive_json()
            while event.get("type") != "submission":
                event = websocket.receive_json()
            self.assertEqual(event["type"], "submission")
            self.assertEqual(event["id"], response.json()["id"])

    def test_cors_rejects_untrusted_browser_origin(self):
        response = self.client.options(
            "/api/me",
            headers={
                "Origin": "https://attacker.example",
                "Access-Control-Request-Method": "GET",
            },
        )
        self.assertNotIn(
            "access-control-allow-origin",
            {name.lower() for name in response.headers},
        )

    def test_live_socket_rejects_untrusted_origin(self):
        with SessionLocal() as db:
            user = db.get(User, self.user_id)
            user.role = "supervisor"
            db.commit()
        token = main.make_token(self.user_id)

        with self.assertRaises(WebSocketDisconnect) as disconnect:
            with self.client.websocket_connect(
                f"/api/live/{self.organization_id}",
                subprotocols=["cmrg-auth", token],
                headers={"Origin": "https://attacker.example"},
            ) as websocket:
                websocket.receive_json()
        self.assertEqual(disconnect.exception.code, 1008)

    @unittest.skip("Live WebSocket channels are intentionally disabled in this CMRG stabilization build")
    def test_enumerator_location_heartbeat_reaches_authorized_supervisor_socket(self):
        with SessionLocal() as db:
            enumerator = db.get(User, self.user_id)
            enumerator.role = "enumerator"
            supervisor = db.get(User, self.admin_id)
            supervisor.role = "supervisor"
            project = Project(
                organization_id=self.organization_id,
                project_code=f"live-{uuid.uuid4().hex[:8]}",
                name="Live project",
                created_by=self.admin_id,
            )
            db.add(project)
            db.flush()
            form = db.get(Form, self.form_id)
            form.project_id = project.id
            version = db.query(FormVersion).filter_by(
                form_id=form.id,
                version_number=1,
            ).first()
            assignment = Assignment(
                organization_id=self.organization_id,
                project_id=project.id,
                form_id=form.id,
                form_version_id=version.id,
                enumerator_id=enumerator.id,
                assigned_by=self.admin_id,
                status="active",
            )
            other_project = Project(
                organization_id=self.organization_id,
                project_code=f"live-{uuid.uuid4().hex[:8]}",
                name="Unrelated live project",
                created_by=self.admin_id,
            )
            other_enumerator = User(
                organization_id=self.organization_id,
                full_name="Unrelated Enumerator",
                email=f"{uuid.uuid4().hex}@example.test",
                password_hash="unused",
                access_code="445566",
                role="enumerator",
            )
            db.add_all([other_project, other_enumerator])
            db.flush()
            other_form = Form(
                organization_id=self.organization_id,
                project_id=other_project.id,
                title="Unrelated live form",
                schema={"fields": [], "groups": []},
            )
            db.add(other_form)
            db.flush()
            other_version = FormVersion(
                form_id=other_form.id,
                version_number=1,
                title=other_form.title,
                schema=other_form.schema,
                created_by=self.admin_id,
            )
            db.add(other_version)
            db.flush()
            other_assignment = Assignment(
                organization_id=self.organization_id,
                project_id=other_project.id,
                form_id=other_form.id,
                form_version_id=other_version.id,
                enumerator_id=other_enumerator.id,
                assigned_by=self.admin_id,
                status="active",
            )
            db.add_all([
                assignment,
                other_assignment,
                ProjectMembership(
                    organization_id=self.organization_id,
                    project_id=project.id,
                    user_id=supervisor.id,
                    added_by=self.admin_id,
                ),
            ])
            db.commit()
            assignment_id = assignment.id
            other_assignment_id = other_assignment.id
            other_enumerator_id = other_enumerator.id
        enumerator_token = main.make_token(self.user_id)
        other_enumerator_token = main.make_token(other_enumerator_id)
        supervisor_token = main.make_token(self.admin_id)
        override = main.app.dependency_overrides.pop(main.current_user)
        try:
            with self.client.websocket_connect(
                f"/api/live/{self.organization_id}",
                subprotocols=["cmrg-auth", supervisor_token],
            ) as websocket:
                unrelated_response = self.client.post(
                    "/api/location",
                    headers={"Authorization": f"Bearer {other_enumerator_token}"},
                    json={
                        "latitude": 7.5,
                        "longitude": 4.4,
                        "assignment_id": other_assignment_id,
                    },
                )
                self.assertEqual(unrelated_response.status_code, 200, unrelated_response.text)
                response = self.client.post(
                    "/api/location",
                    headers={"Authorization": f"Bearer {enumerator_token}"},
                    json={
                        "latitude": 6.5,
                        "longitude": 3.4,
                        "accuracy": 8,
                        "battery": 72,
                        "assignment_id": assignment_id,
                    },
                )
                self.assertEqual(response.status_code, 200, response.text)
                event = websocket.receive_json()
                self.assertEqual(event["type"], "location")
                self.assertEqual(event["user_id"], self.user_id)
                self.assertEqual(event["tracking_status"], "live")
                self.assertEqual(event["battery"], 72)
                websocket.close()
        finally:
            main.app.dependency_overrides[main.current_user] = override

    @unittest.skip("Live WebSocket channels are intentionally disabled in this CMRG stabilization build")
    def test_deactivating_a_connected_supervisor_closes_the_live_socket(self):
        with SessionLocal() as db:
            target = db.get(User, self.user_id)
            target.role = "supervisor"
            admin = User(
                organization_id=self.organization_id,
                full_name="Workspace Admin",
                email=f"{uuid.uuid4().hex}@example.test",
                password_hash="unused",
                access_code="987654",
                role="org_admin",
            )
            db.add(admin)
            db.commit()
            admin_id = admin.id
        token = main.make_token(self.user_id, self._current_user().token_version)
        prior_override = main.app.dependency_overrides[main.current_user]

        def admin_user():
            with SessionLocal() as db:
                return db.get(User, admin_id)

        main.app.dependency_overrides[main.current_user] = admin_user
        try:
            with self.client.websocket_connect(
                f"/api/live/{self.organization_id}",
                subprotocols=["cmrg-auth", token],
            ) as websocket:
                response = self.client.patch(f"/api/admin/users/{self.user_id}", json={"active": False})
                self.assertEqual(response.status_code, 200, response.text)
                with self.assertRaises(WebSocketDisconnect) as disconnect:
                    websocket.receive_json()
                self.assertEqual(disconnect.exception.code, 1008)
            response = self.client.patch(f"/api/admin/users/{self.user_id}", json={"active": True})
            self.assertEqual(response.status_code, 200, response.text)
            token = main.make_token(self.user_id, self._current_user().token_version)
            with self.client.websocket_connect(
                f"/api/live/{self.organization_id}",
                subprotocols=["cmrg-auth", token],
            ) as websocket:
                response = self.client.patch(f"/api/admin/users/{self.user_id}", json={"role": "enumerator"})
                self.assertEqual(response.status_code, 200, response.text)
                with self.assertRaises(WebSocketDisconnect) as disconnect:
                    websocket.receive_json()
                self.assertEqual(disconnect.exception.code, 1008)
        finally:
            main.app.dependency_overrides[main.current_user] = prior_override

    def test_deactivating_user_preserves_submission_and_audit_history(self):
        with SessionLocal() as db:
            target = db.get(User, self.user_id)
            original_token_version = target.token_version
            db.add(Submission(
                organization_id=self.organization_id,
                form_id=self.form_id,
                enumerator_id=self.user_id,
                instance_id=f"preserved-{uuid.uuid4().hex}",
                answers={"response": "historical"},
                duration_seconds=30,
                geofence_verified=True,
                quality_flags=[],
                review_status="pending",
            ))
            db.add(AuditLog(
                organization_id=self.organization_id,
                actor_id=self.user_id,
                action="historical.test_event",
                resource_type="submission",
                resource_id="preserved",
                details={},
            ))
            db.commit()

        prior_override = main.app.dependency_overrides[main.current_user]
        main.app.dependency_overrides[main.current_user] = self._current_admin
        try:
            response = self.client.patch(
                f"/api/admin/users/{self.user_id}",
                json={"active": False},
            )
        finally:
            main.app.dependency_overrides[main.current_user] = prior_override

        self.assertEqual(response.status_code, 200, response.text)
        with SessionLocal() as db:
            target = db.get(User, self.user_id)
            self.assertFalse(target.active)
            self.assertEqual(target.token_version, original_token_version + 1)
            self.assertEqual(
                db.query(Submission).filter_by(
                    organization_id=self.organization_id,
                    enumerator_id=self.user_id,
                ).count(),
                1,
            )
            self.assertEqual(
                db.query(AuditLog).filter_by(
                    organization_id=self.organization_id,
                    actor_id=self.user_id,
                    action="historical.test_event",
                ).count(),
                1,
            )

    @unittest.skip("Live WebSocket channels are intentionally disabled in this CMRG stabilization build")
    def test_live_socket_rechecks_account_across_worker_boundaries(self):
        with SessionLocal() as db:
            target = db.get(User, self.user_id)
            target.role = "supervisor"
            admin = User(
                organization_id=self.organization_id,
                full_name="Workspace Admin",
                email=f"{uuid.uuid4().hex}@example.test",
                password_hash="unused",
                access_code="987654",
                role="org_admin",
            )
            db.add(admin)
            db.commit()
            admin_id = admin.id

        def admin_user():
            with SessionLocal() as db:
                return db.get(User, admin_id)

        prior_override = main.app.dependency_overrides[main.current_user]
        main.app.dependency_overrides[main.current_user] = admin_user
        token = main.make_token(self.user_id)
        try:
            with patch.object(main, "LIVE_AUTH_RECHECK_INTERVAL_SECONDS", 0.05):
                with self.client.websocket_connect(
                    f"/api/live/{self.organization_id}",
                    subprotocols=["cmrg-auth", token],
                ) as websocket:
                    main.socket_users.pop(websocket, None)
                    response = self.client.patch(f"/api/admin/users/{self.user_id}", json={"active": False})
                    self.assertEqual(response.status_code, 200, response.text)
                    with self.assertRaises(WebSocketDisconnect) as disconnect:
                        websocket.receive_json()
                    self.assertEqual(disconnect.exception.code, 1008)
        finally:
            main.app.dependency_overrides[main.current_user] = prior_override

    def test_backup_requires_key_and_contains_encrypted_database_and_media(self):
        admin_email = f"{uuid.uuid4().hex}@example.test"
        stored_name = f"{uuid.uuid4().hex}.jpg"
        media_contents = b"private-test-media-content"
        media_path = _temp_path / "uploads" / str(self.organization_id) / stored_name
        media_path.parent.mkdir(parents=True, exist_ok=True)
        media_path.write_bytes(media_contents)
        with SessionLocal() as db:
            admin = User(
                organization_id=self.organization_id,
                full_name="Platform Admin",
                email=admin_email,
                password_hash="unused",
                access_code="987654",
                role="platform_admin",
            )
            workspace_admin = User(
                organization_id=self.organization_id,
                full_name="Workspace Admin",
                email=f"{uuid.uuid4().hex}@example.test",
                password_hash="unused",
                access_code="987655",
                role="org_admin",
            )
            db.add_all([admin, workspace_admin])
            db.flush()
            admin_id = admin.id
            workspace_admin_id = workspace_admin.id
            db.add(MediaAsset(
                organization_id=self.organization_id,
                uploader_id=self.user_id,
                original_name="interview.jpg",
                stored_name=stored_name,
                content_type="image/jpeg",
                size_bytes=len(media_contents),
                sha256="a" * 64,
            ))
            db.commit()

        def user_by_id(user_id):
            with SessionLocal() as db:
                return db.get(User, user_id)

        prior_override = main.app.dependency_overrides[main.current_user]
        main.app.dependency_overrides[main.current_user] = lambda: user_by_id(workspace_admin_id)
        backup_dir = _temp_path / "backups"
        temp_dir = _temp_path / "backup-temp"
        key_text = main.settings.backup_encryption_key
        try:
            response = self.client.post("/api/admin/backup")
            self.assertEqual(response.status_code, 403)
            main.app.dependency_overrides[main.current_user] = lambda: user_by_id(admin_id)
            with patch.dict(os.environ, {
                "BACKUP_DIR": str(backup_dir),
                "BACKUP_TEMP_DIR": str(temp_dir),
                "BACKUP_ENCRYPTION_KEY": "",
            }, clear=False):
                response = self.client.post("/api/admin/backup")
                self.assertEqual(response.status_code, 200, response.text)
                self.assertTrue(response.json()["encrypted"])
            with patch.dict(os.environ, {
                "BACKUP_DIR": str(backup_dir),
                "BACKUP_TEMP_DIR": str(temp_dir),
                "BACKUP_ENCRYPTION_KEY": key_text,
            }, clear=False):
                response = self.client.post("/api/admin/backup")
                self.assertEqual(response.status_code, 200, response.text)
                self.assertTrue(response.json()["encrypted"])
                self.assertTrue(response.json()["includes_media"])
                backup_url = response.json()["download_url"]
                download = self.client.get(backup_url)
                self.assertEqual(download.status_code, 200)
                encrypted_path = backup_dir / response.json()["filename"]
                self.assertEqual(download.content[:len(BACKUP_MAGIC)], BACKUP_MAGIC)
                self.assertNotIn(media_contents, download.content)
                self.assertEqual(encrypted_path.read_bytes(), download.content)
                legacy_plaintext_backup = backup_dir / "cmrg-fieldops-20260101-000000.sqlite3"
                legacy_plaintext_backup.write_bytes(b"unencrypted legacy backup")
                response = self.client.get(f"/api/admin/backups/{legacy_plaintext_backup.name}")
                self.assertEqual(response.status_code, 400)
                archive_path = _temp_path / "decrypted-backup.tar.gz"
                decrypt_backup(str(encrypted_path), str(archive_path), decode_backup_key(key_text))
                with tarfile.open(archive_path, "r:gz") as archive:
                    members = set(archive.getnames())
                    self.assertIn("database/fieldops.sqlite3", members)
                    media_member = f"uploads/{self.organization_id}/{stored_name}"
                    self.assertIn(media_member, members)
                    self.assertEqual(archive.extractfile(media_member).read(), media_contents)
                    restored_database = _temp_path / "restored.sqlite3"
                    restored_database.write_bytes(archive.extractfile("database/fieldops.sqlite3").read())
                restored = sqlite3.connect(restored_database)
                try:
                    self.assertEqual(restored.execute("PRAGMA integrity_check").fetchone()[0], "ok")
                finally:
                    restored.close()
                tampered_path = _temp_path / "tampered-backup.enc"
                tampered = bytearray(download.content)
                tampered[-1] ^= 1
                tampered_path.write_bytes(tampered)
                rejected_path = _temp_path / "tampered-decrypted.tar.gz"
                with self.assertRaisesRegex(ValueError, "authentication failed"):
                    decrypt_backup(str(tampered_path), str(rejected_path), decode_backup_key(key_text))
                self.assertFalse(rejected_path.exists())
                isolated_root = _temp_path / "isolated-restore"
                restored_database = isolated_root / "fieldops.sqlite3"
                restored_uploads = isolated_root / "uploads"
                restore_encrypted_backup(
                    str(encrypted_path),
                    URL.create("sqlite", database=str(restored_database)),
                    str(restored_uploads),
                    decode_backup_key(key_text),
                )
                restored = sqlite3.connect(restored_database)
                try:
                    self.assertGreater(
                        restored.execute("SELECT COUNT(*) FROM organizations").fetchone()[0],
                        0,
                    )
                    self.assertEqual(
                        restored.execute(
                            "SELECT COUNT(*) FROM media_assets WHERE stored_name = ?",
                            (stored_name,),
                        ).fetchone()[0],
                        1,
                    )
                finally:
                    restored.close()
                self.assertEqual(
                    (restored_uploads / str(self.organization_id) / stored_name).read_bytes(),
                    media_contents,
                )
                main.app.dependency_overrides[main.current_user] = lambda: user_by_id(workspace_admin_id)
                response = self.client.get(backup_url)
                self.assertEqual(response.status_code, 403)
        finally:
            main.app.dependency_overrides[main.current_user] = prior_override

    def test_media_upload_key_makes_retries_idempotent_and_rejects_changed_content(self):
        files = {"file": ("answer.jpg", b"first media payload", "image/jpeg")}
        first = self.client.post("/api/media", data={"upload_key": "offline-media-1"}, files=files)
        self.assertEqual(first.status_code, 200, first.text)
        retry = self.client.post("/api/media", data={"upload_key": "offline-media-1"}, files=files)
        self.assertEqual(retry.status_code, 200, retry.text)
        self.assertEqual(retry.json()["id"], first.json()["id"])

        conflict = self.client.post(
            "/api/media",
            data={"upload_key": "offline-media-1"},
            files={"file": ("answer.jpg", b"different media payload", "image/jpeg")},
        )
        self.assertEqual(conflict.status_code, 409)
        with SessionLocal() as db:
            self.assertEqual(db.query(MediaAsset).filter_by(
                organization_id=self.organization_id,
                uploader_id=self.user_id,
                upload_key="offline-media-1",
            ).count(), 1)

    def test_media_submission_retry_remains_idempotent_after_media_is_linked(self):
        with SessionLocal() as db:
            form = db.get(Form, self.form_id)
            version = db.query(FormVersion).filter_by(
                form_id=self.form_id,
                version_number=1,
            ).one()
            schema = {
                "fields": [{
                    "name": "photo",
                    "label": "Interview photo",
                    "type": "photo",
                    "required": True,
                }],
                "groups": [],
            }
            form.schema = schema
            version.schema = schema
            asset = MediaAsset(
                organization_id=self.organization_id,
                uploader_id=self.user_id,
                original_name="interview.jpg",
                stored_name=f"{uuid.uuid4().hex}.jpg",
                content_type="image/jpeg",
                size_bytes=12,
                sha256="c" * 64,
            )
            db.add(asset)
            db.commit()
            media_id = asset.id

        payload = self._payload(answers={
            "photo": {
                "media_id": media_id,
                "name": "interview.jpg",
                "content_type": "image/jpeg",
                "size_bytes": 12,
            },
        })
        first = self.client.post("/api/submissions", json=payload)
        self.assertEqual(first.status_code, 200, first.text)
        retry = self.client.post("/api/submissions", json=payload)
        self.assertEqual(retry.status_code, 200, retry.text)
        self.assertTrue(retry.json()["duplicate"])
        with SessionLocal() as db:
            self.assertEqual(db.query(Submission).filter_by(
                organization_id=self.organization_id,
                instance_id=payload["instance_id"],
            ).count(), 1)

        changed = dict(payload)
        changed["answers"] = {"photo": {
            "media_id": media_id,
            "name": "changed.jpg",
            "content_type": "image/jpeg",
            "size_bytes": 12,
        }}
        conflict = self.client.post("/api/submissions", json=changed)
        self.assertEqual(conflict.status_code, 409)

    def test_submission_exports_include_form_version_time_enumerator_and_gps(self):
        with SessionLocal() as db:
            db.get(Form, self.form_id).project_id = self.project_id
            db.commit()
        submitted_at = datetime.now(timezone.utc).replace(microsecond=0)
        device_started_at = submitted_at - timedelta(minutes=2)
        device_finished_at = submitted_at - timedelta(seconds=10)
        timing_event = {
            "event_id": "timing-event-0001",
            "event_type": "interview_paused",
            "occurred_at": (submitted_at - timedelta(minutes=1)).isoformat(),
        }
        payload = self._payload(
            answers={"response": '=HYPERLINK("https://example.test","open")'},
            gps_captured_at=submitted_at.isoformat(),
            duration_seconds=100,
            device_started_at=device_started_at.isoformat(),
            device_finished_at=device_finished_at.isoformat(),
            device_submitted_at=submitted_at.isoformat(),
            elapsed_duration_seconds=110,
            active_duration_seconds=100,
            pause_count=1,
            timing_events=[timing_event],
        )
        response = self.client.post("/api/submissions", json=payload)
        self.assertEqual(response.status_code, 200, response.text)
        with SessionLocal() as db:
            stored = db.query(Submission).filter_by(
                organization_id=self.organization_id,
                instance_id=payload["instance_id"],
            ).first()
            self.assertEqual(stored.device_started_at, device_started_at.replace(tzinfo=None))
            self.assertEqual(stored.device_finished_at, device_finished_at.replace(tzinfo=None))
            self.assertEqual(stored.elapsed_duration_seconds, 110)
            self.assertEqual(stored.active_duration_seconds, 100)
            self.assertEqual(stored.pause_count, 1)
            self.assertEqual(stored.timing_events[0]["event_id"], timing_event["event_id"])

        for export_format in ("json", "geojson", "xml"):
            forbidden_export = self.client.get(
                f"/api/submissions/export.{export_format}",
            )
            self.assertEqual(forbidden_export.status_code, 403)

        prior_override = main.app.dependency_overrides[main.current_user]
        main.app.dependency_overrides[main.current_user] = self._current_admin
        try:
            rows = self.client.get("/api/submissions?offset=0&limit=10")
            self.assertEqual(rows.status_code, 200, rows.text)
            self.assertEqual(len(rows.json()), 1)
            self.assertEqual(rows.json()[0]["form_version_number"], 1)
            self.assertEqual(rows.json()[0]["enumerator_name"], "Test Enumerator")
            self.assertEqual(rows.json()[0]["gps_captured_at"], submitted_at.isoformat())
            self.assertEqual(rows.json()[0]["device_started_at"], device_started_at.isoformat())
            self.assertEqual(rows.json()[0]["active_duration_seconds"], 100)
            dashboard = self.client.get("/api/situation-room/dashboard")
            self.assertEqual(dashboard.status_code, 200, dashboard.text)
            timeline = dashboard.json()["submissions"][0]
            self.assertEqual(timeline["pause_count"], 1)
            self.assertEqual(timeline["timing_events"][0]["event_id"], timing_event["event_id"])
            csv_response = self.client.get("/api/submissions/export.csv")
            self.assertEqual(csv_response.status_code, 200, csv_response.text)
            row = next(csv.DictReader(StringIO(csv_response.text)))
            self.assertEqual(row["form_id"], str(self.form_id))
            self.assertEqual(row["form_version_number"], "1")
            self.assertEqual(row["enumerator_name"], "Test Enumerator")
            self.assertTrue(row["submitted_at"])
            self.assertEqual(row["gps_captured_at"], submitted_at.isoformat())
            self.assertEqual(row["latitude"], "6.5")
            self.assertEqual(row["elapsed_duration_seconds"], "110")
            self.assertEqual(row["active_duration_seconds"], "100")
            self.assertEqual(row["pause_count"], "1")
            self.assertIn("timing-event-0001", row["timing_events"])
            self.assertTrue(row["response"].startswith("'="))
            filters = {
                "form_id": self.form_id,
                "review_status": "pending",
                "date_from": submitted_at.date().isoformat(),
                "date_to": submitted_at.date().isoformat(),
            }
            json_response = self.client.get(
                "/api/submissions/export.json",
                params=filters,
            )
            self.assertEqual(json_response.status_code, 200, json_response.text)
            self.assertIn("attachment;", json_response.headers["content-disposition"])
            json_rows = json_response.json()["submissions"]
            self.assertEqual(len(json_rows), 1)
            self.assertEqual(
                json_rows[0]["response"],
                '=HYPERLINK("https://example.test","open")',
            )
            self.assertEqual(json_rows[0]["latitude"], 6.5)

            geojson_response = self.client.get(
                "/api/submissions/export.geojson",
                params=filters,
            )
            self.assertEqual(geojson_response.status_code, 200, geojson_response.text)
            geojson = geojson_response.json()
            self.assertEqual(geojson["type"], "FeatureCollection")
            self.assertEqual(len(geojson["features"]), 1)
            feature = geojson["features"][0]
            self.assertEqual(feature["geometry"]["type"], "Point")
            self.assertEqual(feature["geometry"]["coordinates"], [3.4, 6.5])
            self.assertEqual(
                feature["properties"]["response"],
                '=HYPERLINK("https://example.test","open")',
            )
            from xml.etree import ElementTree

            xml_response = self.client.get(
                "/api/submissions/export.xml",
                params=filters,
            )
            self.assertEqual(xml_response.status_code, 200, xml_response.text)
            self.assertEqual(
                xml_response.headers["content-type"].split(";")[0],
                "application/xml",
            )
            xml_root = ElementTree.fromstring(xml_response.content)
            self.assertEqual(xml_root.tag, "submissions")
            xml_submission = xml_root.find("submission")
            self.assertIsNotNone(xml_submission)
            response_field = xml_submission.find("./field[@name='response']")
            self.assertIsNotNone(response_field)
            self.assertEqual(
                response_field.text,
                '=HYPERLINK("https://example.test","open")',
            )
            filtered_csv = self.client.get(
                "/api/submissions/export.csv",
                params={
                    "project_id": self.project_id,
                    "form_id": self.form_id,
                    "review_status": "pending",
                    "date_from": submitted_at.date().isoformat(),
                    "date_to": submitted_at.date().isoformat(),
                },
            )
            self.assertEqual(filtered_csv.status_code, 200, filtered_csv.text)
            filtered_row = next(csv.DictReader(StringIO(filtered_csv.text)))
            self.assertEqual(filtered_row["submission_id"], row["submission_id"])
            for export_format in ("json", "geojson", "xml"):
                filtered_export = self.client.get(
                    f"/api/submissions/export.{export_format}",
                    params={
                        "project_id": self.project_id,
                        **filters,
                    },
                )
                self.assertEqual(filtered_export.status_code, 200, filtered_export.text)
                if export_format == "json":
                    exported_count = len(filtered_export.json()["submissions"])
                elif export_format == "geojson":
                    exported_count = len(filtered_export.json()["features"])
                else:
                    exported_count = len(
                        ElementTree.fromstring(filtered_export.content).findall("submission"),
                    )
                self.assertEqual(exported_count, 1)
            from openpyxl import load_workbook

            filtered_xlsx = self.client.get(
                "/api/submissions/export.xlsx",
                params={
                    "project_id": self.project_id,
                    "form_id": self.form_id,
                    "review_status": "pending",
                    "date_from": submitted_at.date().isoformat(),
                    "date_to": submitted_at.date().isoformat(),
                },
            )
            self.assertEqual(filtered_xlsx.status_code, 200)
            filtered_workbook = load_workbook(
                BytesIO(filtered_xlsx.content),
                read_only=True,
                data_only=True,
            )
            filtered_sheet = filtered_workbook["Submissions"]
            filtered_headers = next(filtered_sheet.iter_rows(values_only=True))
            filtered_data = next(
                filtered_sheet.iter_rows(min_row=2, values_only=True),
            )
            self.assertEqual(
                dict(zip(filtered_headers, filtered_data))["submission_id"],
                int(row["submission_id"]),
            )
            filtered_workbook.close()
            self.assertEqual(
                self.client.get(
                    "/api/submissions/export.csv",
                    params={"review_status": "unknown"},
                ).status_code,
                422,
            )
            self.assertEqual(
                self.client.get(
                    "/api/submissions/export.csv",
                    params={
                        "date_from": submitted_at.date().isoformat(),
                        "date_to": (submitted_at.date() - timedelta(days=1)).isoformat(),
                    },
                ).status_code,
                422,
            )
            self.assertEqual(
                self.client.get(
                    "/api/submissions/export.csv",
                    params={"form_id": 999999},
                ).status_code,
                404,
            )
            empty_export = self.client.get(
                "/api/submissions/export.csv",
                params={"review_status": "approved"},
            )
            self.assertEqual(empty_export.status_code, 200, empty_export.text)
            self.assertIn("submission_id", empty_export.text.splitlines()[0])
            excel_response = self.client.get("/api/submissions/export.xlsx")
            self.assertEqual(excel_response.status_code, 200)

            styled_workbook = load_workbook(
                BytesIO(excel_response.content),
                read_only=False,
                data_only=False,
            )
            styled_sheet = styled_workbook["Submissions"]
            self.assertEqual(styled_sheet.freeze_panes, "A2")
            self.assertTrue(styled_sheet["A1"].font.bold)
            self.assertTrue(styled_sheet["A1"].fill.fgColor.rgb.endswith("C8102E"))
            styled_workbook.close()

            workbook = load_workbook(
                BytesIO(excel_response.content),
                read_only=True,
                data_only=True,
            )
            worksheet = workbook["Submissions"]
            headers = next(worksheet.iter_rows(values_only=True))
            row_data = next(worksheet.iter_rows(min_row=2, values_only=True))
            exported = dict(zip(headers, row_data))
            self.assertEqual(exported["form_version_number"], 1)
            self.assertEqual(exported["enumerator_name"], "Test Enumerator")
            self.assertTrue(exported["response"].startswith("'="))
            workbook.close()
            with SessionLocal() as db:
                export_audits = db.query(AuditLog).filter_by(
                    organization_id=self.organization_id,
                    action="submission.exported",
                ).all()
                audited_formats = {event.details.get("format") for event in export_audits}
                self.assertEqual(
                    audited_formats,
                    {"csv", "xlsx", "json", "geojson", "xml"},
                )
                json_audit = next(
                    event for event in export_audits
                    if event.details.get("format") == "json"
                )
                self.assertEqual(json_audit.details["form_id"], self.form_id)
                self.assertEqual(json_audit.details["record_count"], 1)
                self.assertNotIn("answers", json_audit.details)
                self.assertNotIn("respondent_name", json_audit.details)
                self.assertNotIn("HYPERLINK", str(json_audit.details))
        finally:
            main.app.dependency_overrides[main.current_user] = prior_override

    def test_assignment_target_rejects_non_integer_values(self):
        with SessionLocal() as db:
            project = Project(
                organization_id=self.organization_id,
                project_code=f"target-{uuid.uuid4().hex[:8]}",
                name="Target validation",
                created_by=self.admin_id,
            )
            db.add(project)
            db.commit()
            project_id = project.id

        prior_override = main.app.dependency_overrides[main.current_user]
        main.app.dependency_overrides[main.current_user] = self._current_admin
        try:
            response = self.client.post(
                f"/api/projects/{project_id}/assignments",
                json={
                    "form_id": self.form_id,
                    "enumerator_id": self.user_id,
                    "target_count": "not-a-number",
                },
            )
            self.assertEqual(response.status_code, 422, response.text)
        finally:
            main.app.dependency_overrides[main.current_user] = prior_override

    def _access_request_payload(self, **overrides):
        payload = {
            "full_name": "CMRG Access Applicant",
            "email": f"{uuid.uuid4().hex}@gmail.com",
            "confirm_email": "",
            "phone": "+2348012345678",
            "department": "Field Operations",
            "requested_role": "Enumerator",
            "reason": "I will support field interviews.",
            "password": "StrongPassword!2026",
            "confirm_password": "StrongPassword!2026",
        }
        payload["confirm_email"] = payload["email"]
        payload.update(overrides)
        return payload

    def _cmrg_admin_override(self):
        with SessionLocal() as db:
            organization = db.query(Organization).filter_by(slug="cmrg").one()
            admin = User(
                organization_id=organization.id,
                full_name="CMRG Approval Administrator",
                email=f"{uuid.uuid4().hex}@cmrg.test",
                password_hash="unused",
                access_code="778899",
                role="super_admin",
                department="Administration",
            )
            db.add(admin)
            db.commit()
            admin_id = admin.id

        def current_cmrg_admin():
            with SessionLocal() as db:
                return db.get(User, admin_id)

        main.app.dependency_overrides[main.current_user] = current_cmrg_admin
        return admin_id

    def _create_and_verify_access_request(self, payload=None):
        payload = payload or self._access_request_payload()
        with patch.object(main, "send_email") as send_message:
            response = self.client.post("/api/auth/access-requests", json=payload)
        self.assertEqual(response.status_code, 201, response.text)
        send_message.assert_not_called()
        with SessionLocal() as db:
            access_request = db.query(main.AccessRequest).filter_by(email=payload["email"].lower()).one()
            request_id = access_request.id
            self.assertNotEqual(access_request.password_hash, payload["password"])
            self.assertTrue(access_request.email_verified)
        return payload, request_id

    def test_admin_invitation_verifies_personal_email_before_creating_user(self):
        admin_id = self._cmrg_admin_override()
        email = f"{uuid.uuid4().hex}@gmail.com"
        payload = {
            "full_name": "Invited Enumerator",
            "email": email,
            "phone": "+2348012345678",
            "role": "enumerator",
            "department": "Field Operations",
        }
        with patch.object(main, "send_email") as send_message:
            created = self.client.post("/api/admin/staff-invitations", json=payload)
        self.assertEqual(created.status_code, 201, created.text)
        self.assertEqual(send_message.call_args.args[0], email)
        self.assertIn("staff_invitation=", send_message.call_args.args[2])

        with SessionLocal() as db:
            invitation = db.get(main.StaffInvitation, created.json()["id"])
            self.assertEqual(invitation.status, "pending")
            self.assertEqual(invitation.role, "enumerator")
            self.assertIsNone(db.query(User).filter_by(email=email).first())

        invitation_url = next(
            line for line in send_message.call_args.args[2].splitlines()
            if "staff_invitation=" in line
        )
        invitation_token = parse_qs(urlparse(invitation_url).query)["staff_invitation"][0]
        accepted = self.client.post(
            "/api/auth/staff-invitations/accept",
            json={
                "token": invitation_token,
                "password": "StrongPassword!2026",
                "confirm_password": "StrongPassword!2026",
            },
        )
        self.assertEqual(accepted.status_code, 200, accepted.text)
        self.assertEqual(accepted.json()["email"], email)
        replay = self.client.post(
            "/api/auth/staff-invitations/accept",
            json={
                "token": invitation_token,
                "password": "StrongPassword!2026",
                "confirm_password": "StrongPassword!2026",
            },
        )
        self.assertEqual(replay.status_code, 400)

        with SessionLocal() as db:
            account = db.query(User).filter_by(email=email).one()
            self.assertTrue(account.email_verified)
            self.assertTrue(account.active)
            self.assertEqual(account.role, "enumerator")
            invitation = db.get(main.StaffInvitation, created.json()["id"])
            self.assertEqual(invitation.status, "accepted")
            self.assertEqual(invitation.accepted_user_id, account.id)
            self.assertEqual(
                db.query(AuditLog).filter(
                    AuditLog.action.in_(("staff_invitation.created", "staff_invitation.accepted")),
                ).filter_by(
                    organization_id=invitation.organization_id,
                    resource_type="staff_invitation",
                    resource_id=str(invitation.id),
                ).count(),
                2,
            )

        main.app.dependency_overrides.pop(main.current_user, None)
        login = self.client.post(
            "/api/auth/login",
            json={"email": email, "password": "StrongPassword!2026"},
        )
        self.assertEqual(login.status_code, 200, login.text)
        self.assertEqual(login.json()["user"]["role"], "enumerator")
        main.app.dependency_overrides[main.current_user] = lambda: self._load_user(admin_id)

    def test_invitation_resend_rotates_token_and_revocation_prevents_acceptance(self):
        self._cmrg_admin_override()
        with patch.object(main, "send_email") as send_message:
            created = self.client.post(
                "/api/admin/staff-invitations",
                json={
                    "full_name": "Invitation Recipient",
                    "email": f"{uuid.uuid4().hex}@yahoo.com",
                    "role": "data_analyst",
                    "department": "Data Processing and Analytics",
                },
            )
        self.assertEqual(created.status_code, 201, created.text)
        first_url = next(
            line for line in send_message.call_args.args[2].splitlines()
            if "staff_invitation=" in line
        )
        first_token = parse_qs(urlparse(first_url).query)["staff_invitation"][0]
        with SessionLocal() as db:
            invitation = db.get(main.StaffInvitation, created.json()["id"])
            invitation.expires_at = datetime.now(timezone.utc) - timedelta(minutes=1)
            db.commit()
        expired = self.client.get("/api/admin/staff-invitations")
        self.assertEqual(expired.json()["items"][0]["status"], "expired")

        with patch.object(main, "send_email") as resend_message:
            resent = self.client.post(
                f"/api/admin/staff-invitations/{created.json()['id']}/resend",
            )
        self.assertEqual(resent.status_code, 200, resent.text)
        second_url = next(
            line for line in resend_message.call_args.args[2].splitlines()
            if "staff_invitation=" in line
        )
        second_token = parse_qs(urlparse(second_url).query)["staff_invitation"][0]
        self.assertNotEqual(first_token, second_token)
        self.assertEqual(
            self.client.post(
                "/api/auth/staff-invitations/accept",
                json={
                    "token": first_token,
                    "password": "StrongPassword!2026",
                    "confirm_password": "StrongPassword!2026",
                },
            ).status_code,
            400,
        )

        revoked = self.client.delete(f"/api/admin/staff-invitations/{created.json()['id']}")
        self.assertEqual(revoked.status_code, 200, revoked.text)
        self.assertEqual(
            self.client.post(
                "/api/auth/staff-invitations/accept",
                json={
                    "token": second_token,
                    "password": "StrongPassword!2026",
                    "confirm_password": "StrongPassword!2026",
                },
            ).status_code,
            400,
        )
        listed = self.client.get("/api/admin/staff-invitations")
        self.assertEqual(listed.status_code, 200, listed.text)
        self.assertEqual(listed.json()["items"][0]["status"], "revoked")

    def test_company_email_domain_alone_does_not_create_or_approve_an_account(self):
        email = f"not-invited-{uuid.uuid4().hex}@cmrgltd.com"
        payload = self._access_request_payload(email=email, confirm_email=email)
        with patch.object(main, "send_email"):
            requested = self.client.post("/api/auth/access-requests", json=payload)
        self.assertEqual(requested.status_code, 201, requested.text)
        blocked = self.client.post(
            "/api/auth/login",
            json={"email": email, "password": payload["password"]},
        )
        self.assertEqual(blocked.status_code, 403)
        with SessionLocal() as db:
            self.assertIsNone(db.query(User).filter_by(email=email).first())
            request_row = db.query(main.AccessRequest).filter_by(email=email).one()
            self.assertEqual(request_row.status, "pending_review")
            self.assertTrue(request_row.email_verified)

    def test_invitation_delivery_failure_does_not_save_a_pending_invitation(self):
        admin_id = self._cmrg_admin_override()
        email = f"{uuid.uuid4().hex}@example.com"
        organization_id = self._load_user(admin_id).organization_id
        with SessionLocal() as db:
            previous_created_audits = db.query(AuditLog).filter_by(
                organization_id=organization_id,
                action="staff_invitation.created",
            ).count()
        with patch.object(main, "send_email", side_effect=RuntimeError("relay unavailable")):
            failed = self.client.post(
                "/api/admin/staff-invitations",
                json={
                    "full_name": "Delivery Failure Test",
                    "email": email,
                    "role": "supervisor",
                    "department": "Field Operations",
                },
            )
        self.assertEqual(failed.status_code, 503)
        with SessionLocal() as db:
            self.assertIsNone(db.query(main.StaffInvitation).filter_by(email=email).first())
            self.assertEqual(
                db.query(AuditLog).filter_by(
                    organization_id=organization_id,
                    action="staff_invitation.created",
                ).count(),
                previous_created_audits,
            )

    def test_only_administrators_can_create_staff_invitations(self):
        response = self.client.post(
            "/api/admin/staff-invitations",
            json={
                "full_name": "Unauthorized Invite",
                "email": f"{uuid.uuid4().hex}@example.test",
                "role": "enumerator",
                "department": "Field Operations",
            },
        )
        self.assertEqual(response.status_code, 403, response.text)

    def test_direct_admin_account_creation_is_closed_in_favor_of_verified_invites(self):
        self._cmrg_admin_override()
        response = self.client.post("/api/admin/users")
        self.assertEqual(response.status_code, 410, response.text)

    def test_registration_requires_strong_fields_without_email_verification(self):
        payload = self._access_request_payload()
        self.assertEqual(
            self.client.post("/api/auth/access-requests", json={**payload, "confirm_email": "other@yahoo.com"}).status_code,
            422,
        )
        self.assertEqual(
            self.client.post("/api/auth/access-requests", json={**payload, "password": "weak", "confirm_password": "weak"}).status_code,
            422,
        )
        with patch.object(main, "send_email"):
            created = self.client.post("/api/auth/access-requests", json=payload)
        self.assertEqual(created.status_code, 201, created.text)
        duplicate = self.client.post("/api/auth/access-requests", json=payload)
        self.assertEqual(duplicate.status_code, 409)
        pending_email = self.client.post("/api/auth/login", json={"email": payload["email"], "password": payload["password"]})
        self.assertEqual(pending_email.status_code, 403)
        self.assertIn("waiting for administrator approval", pending_email.json()["detail"])
        self.assertIsNone(pending_email.cookies.get("cmrg_session"))

    def test_verified_request_admin_approval_assigns_role_and_uses_revocable_csrf_protected_cookie(self):
        payload, request_id = self._create_and_verify_access_request()
        self.assertEqual(
            self.client.post("/api/auth/login", json={"email": payload["email"], "password": payload["password"]}).json()["detail"].startswith("Your email is verified"),
            True,
        )
        admin_id = self._cmrg_admin_override()
        listed = self.client.get("/api/admin/access-requests?status=pending_review&q=Applicant")
        self.assertEqual(listed.status_code, 200, listed.text)
        self.assertEqual(listed.json()["items"][0]["id"], request_id)
        with patch.object(main, "send_email"):
            approved = self.client.post(
                f"/api/admin/access-requests/{request_id}/review",
                json={
                    "action": "approve",
                    "assigned_role": "situation_room_officer",
                    "department": "Situation Room",
                    "note": "Approved for monitoring duties.",
                },
            )
        self.assertEqual(approved.status_code, 200, approved.text)
        self.assertEqual(approved.json()["status"], "approved")
        history = self.client.get(f"/api/admin/access-requests/{request_id}/history")
        self.assertEqual(history.status_code, 200, history.text)
        self.assertIn("request.approved", [event["action"] for event in history.json()])

        main.app.dependency_overrides.pop(main.current_user, None)
        login = self.client.post(
            "/api/auth/login",
            json={"email": payload["email"], "password": payload["password"], "remember_device": True},
        )
        self.assertEqual(login.status_code, 200, login.text)
        self.assertEqual(login.json()["user"]["role"], "situation_room_officer")
        self.assertEqual(login.json()["user"]["department"], "Situation Room")
        self.assertIn("HttpOnly", login.headers["set-cookie"])
        self.assertIn("Max-Age=2592000", login.headers["set-cookie"])
        self.assertEqual(self.client.get("/api/me").status_code, 200)

        missing_csrf = self.client.post("/api/auth/logout")
        self.assertEqual(missing_csrf.status_code, 403)
        csrf = self.client.cookies.get("cmrg_csrf")
        logout = self.client.post("/api/auth/logout", headers={"X-CSRF-Token": csrf})
        self.assertEqual(logout.status_code, 204, logout.text)
        self.assertEqual(self.client.get("/api/me").status_code, 401)

        main.app.dependency_overrides[main.current_user] = lambda: self._load_user(admin_id)
        user = self.client.post(
            "/api/auth/login",
            json={"email": payload["email"], "password": payload["password"]},
        )
        self.assertEqual(user.status_code, 200, user.text)
        csrf = self.client.cookies.get("cmrg_csrf")
        suspended = self.client.patch(
            f"/api/admin/users/{user.json()['user']['id']}",
            json={"active": False},
            headers={"X-CSRF-Token": csrf},
        )
        self.assertEqual(suspended.status_code, 200, suspended.text)
        main.app.dependency_overrides.pop(main.current_user, None)
        self.assertEqual(self.client.get("/api/me").status_code, 401)
        suspended_login = self.client.post(
            "/api/auth/login",
            json={"email": payload["email"], "password": payload["password"]},
            headers={"X-CSRF-Token": self.client.cookies.get("cmrg_csrf")},
        )
        self.assertEqual(suspended_login.status_code, 403)
        self.assertIn("suspended", suspended_login.json()["detail"].lower())

    def _load_user(self, user_id):
        with SessionLocal() as db:
            return db.get(User, user_id)

    def test_password_recovery_revokes_old_sessions_and_preserves_generic_response(self):
        payload, _ = self._create_and_verify_access_request()
        admin_id = self._cmrg_admin_override()
        with SessionLocal() as db:
            access_request = db.query(main.AccessRequest).filter_by(email=payload["email"].lower()).one()
            request_id = access_request.id
        with patch.object(main, "send_email"):
            approved = self.client.post(
                f"/api/admin/access-requests/{request_id}/review",
                json={"action": "approve", "assigned_role": "enumerator", "department": "Field Operations"},
            )
        self.assertEqual(approved.status_code, 200, approved.text)
        main.app.dependency_overrides.pop(main.current_user, None)
        old_login = self.client.post("/api/auth/login", json={"email": payload["email"], "password": payload["password"]})
        self.assertEqual(old_login.status_code, 200, old_login.text)
        csrf = self.client.cookies.get("cmrg_csrf")
        self.client.post("/api/auth/logout", headers={"X-CSRF-Token": csrf})

        with patch.object(main, "send_email") as send_message:
            forgot = self.client.post("/api/auth/password/forgot", json={"email": payload["email"]})
        self.assertEqual(forgot.status_code, 200, forgot.text)
        self.assertEqual(
            self.client.post("/api/auth/password/forgot", json={"email": "nobody@example.com"}).json(),
            forgot.json(),
        )
        reset_message = send_message.call_args_list[0].args[2]
        reset_url = next(line for line in reset_message.splitlines() if "password_reset=" in line)
        reset_token = parse_qs(urlparse(reset_url).query)["password_reset"][0]
        changed = self.client.post(
            "/api/auth/password/reset",
            json={
                "token": reset_token,
                "password": "NewStrongPassword!2026",
                "confirm_password": "NewStrongPassword!2026",
            },
        )
        self.assertEqual(changed.status_code, 200, changed.text)
        self.assertEqual(
            self.client.post("/api/auth/login", json={"email": payload["email"], "password": payload["password"]}).status_code,
            401,
        )
        self.assertEqual(
            self.client.post("/api/auth/login", json={"email": payload["email"], "password": "NewStrongPassword!2026"}).status_code,
            200,
        )

    def test_field_incident_report_is_tenant_scoped_audited_and_requires_resolution_note(self):
        mismatched_gps = self.client.post(
            "/api/situation-room/incidents",
            json={
                "category": "safety",
                "priority": "urgent",
                "description": "Need immediate supervisor help.",
                "latitude": 6.5,
            },
        )
        self.assertEqual(mismatched_gps.status_code, 422)

        report = self.client.post(
            "/api/situation-room/incidents",
            json={
                "category": "safety",
                "priority": "urgent",
                "description": "Need immediate supervisor help.",
                "latitude": 6.5,
                "longitude": 3.4,
            },
        )
        self.assertEqual(report.status_code, 201, report.text)
        report_id = report.json()["id"]
        self.assertEqual(report.json()["status"], "open")
        self.assertEqual(report.json()["reporter_id"], self.user_id)
        self.assertEqual(self.client.get("/api/situation-room/incidents").status_code, 403)
        mine = self.client.get("/api/situation-room/my-incidents")
        self.assertEqual(mine.status_code, 200, mine.text)
        self.assertEqual(mine.json()["items"][0]["id"], report_id)

        prior_override = main.app.dependency_overrides[main.current_user]
        main.app.dependency_overrides[main.current_user] = self._current_admin
        try:
            reports = self.client.get("/api/situation-room/incidents?status=open")
            self.assertEqual(reports.status_code, 200, reports.text)
            self.assertEqual(reports.json()["items"][0]["reporter_name"], "Test Enumerator")
            unresolved = self.client.patch(
                f"/api/situation-room/incidents/{report_id}",
                json={"status": "resolved", "supervisor_note": ""},
            )
            self.assertEqual(unresolved.status_code, 422)
            closed = self.client.patch(
                f"/api/situation-room/incidents/{report_id}",
                json={"status": "resolved", "supervisor_note": "Reached the enumerator and arranged safe transport."},
            )
            self.assertEqual(closed.status_code, 200, closed.text)
            self.assertEqual(closed.json()["status"], "resolved")
            self.assertEqual(closed.json()["reviewer_name"], "Test Administrator")
            self.assertEqual(
                self.client.patch(
                    f"/api/situation-room/incidents/{report_id}",
                    json={"status": "acknowledged", "supervisor_note": "Reopen attempt"},
                ).status_code,
                409,
            )
            with SessionLocal() as db:
                audit = db.query(AuditLog).filter_by(
                    resource_type="field_incident",
                    resource_id=str(report_id),
                    action="field_incident.updated",
                ).one()
                self.assertEqual(audit.details["status"], "resolved")
                incident = db.get(FieldIncident, report_id)
                self.assertEqual(incident.reporter_id, self.user_id)

            other_org = Organization(name="Another tenant", slug=f"foreign-{uuid.uuid4().hex}")
            with SessionLocal() as db:
                db.add(other_org)
                db.commit()
                foreign_org_id = other_org.id
            foreign_admin = User(
                organization_id=foreign_org_id,
                full_name="Foreign Admin",
                email=f"{uuid.uuid4().hex}@example.test",
                password_hash="unused",
                access_code="445566",
                role="org_admin",
            )
            with SessionLocal() as db:
                db.add(foreign_admin)
                db.commit()
                foreign_admin_id = foreign_admin.id
            main.app.dependency_overrides[main.current_user] = lambda: self._load_user(foreign_admin_id)
            self.assertEqual(
                self.client.get(f"/api/situation-room/incidents?status=resolved").status_code,
                200,
            )
            self.assertEqual(
                self.client.patch(
                    f"/api/situation-room/incidents/{report_id}",
                    json={"status": "acknowledged", "supervisor_note": "not permitted"},
                ).status_code,
                404,
            )
        finally:
            main.app.dependency_overrides[main.current_user] = prior_override

    def test_odk_integration_is_restricted_to_platform_operators(self):
        main.app.dependency_overrides[main.current_user] = self._current_admin
        for endpoint in (
            "/api/integrations/odk/health",
            "/api/integrations/odk/projects",
            "/api/integrations/odk/projects/123/forms",
            "/api/integrations/odk/projects/123/forms/survey",
            "/api/integrations/odk/projects/123/forms/survey/xml",
            "/api/integrations/odk/projects/123/forms/survey/submissions.csv",
        ):
            response = self.client.get(endpoint)
            self.assertEqual(response.status_code, 403, response.text)
        response = self.client.post(
            "/api/integrations/odk/projects/123/forms/survey/submissions",
            content=b"<submission/>",
            headers={"Content-Type": "application/xml"},
        )
        self.assertEqual(response.status_code, 403, response.text)

    def test_research_manager_can_manage_projects_but_not_staff_administration(self):
        with SessionLocal() as db:
            manager = User(
                organization_id=self.organization_id,
                full_name="Research Manager",
                email=f"{uuid.uuid4().hex}@example.test",
                password_hash="unused",
                access_code="123987",
                role="research_manager",
            )
            db.add(manager)
            db.commit()
            manager_id = manager.id
        prior_override = main.app.dependency_overrides[main.current_user]
        main.app.dependency_overrides[main.current_user] = lambda: self._load_user(manager_id)
        try:
            project = self.client.post(
                "/api/projects",
                json={"name": "Manager-owned study"},
            )
            self.assertEqual(project.status_code, 200, project.text)
            self.assertEqual(
                self.client.get("/api/admin/access-requests").status_code,
                403,
            )
            self.assertEqual(
                self.client.get("/api/admin/users").status_code,
                403,
            )
        finally:
            main.app.dependency_overrides[main.current_user] = prior_override

    def test_workspace_enumerator_cannot_read_another_workspace_data(self):
        foreign_media_name = f"{uuid.uuid4().hex}.jpg"
        foreign_org_id = None
        foreign_form_id = None
        foreign_project_id = None
        foreign_media_id = None
        with SessionLocal() as db:
            organization = Organization(name="Other workspace", slug=f"other-{uuid.uuid4().hex}")
            db.add(organization)
            db.flush()
            foreign_org_id = organization.id
            other_user = User(
                organization_id=organization.id,
                full_name="Other Enumerator",
                email=f"{uuid.uuid4().hex}@example.test",
                password_hash="unused",
                access_code="112233",
                role="enumerator",
            )
            db.add(other_user)
            db.flush()
            project = Project(
                organization_id=organization.id,
                project_code=f"other-{uuid.uuid4().hex[:8]}",
                name="Other private project",
                created_by=other_user.id,
            )
            db.add(project)
            db.flush()
            form = Form(
                organization_id=organization.id,
                project_id=project.id,
                title="Other private form",
                schema={"fields": [], "groups": []},
            )
            db.add(form)
            db.flush()
            version = FormVersion(
                form_id=form.id,
                version_number=1,
                title=form.title,
                schema=form.schema,
                created_by=other_user.id,
            )
            db.add(version)
            asset = MediaAsset(
                organization_id=organization.id,
                uploader_id=other_user.id,
                original_name="private.jpg",
                stored_name=foreign_media_name,
                content_type="image/jpeg",
                size_bytes=1,
                sha256="b" * 64,
            )
            db.add(asset)
            db.commit()
            foreign_form_id = form.id
            foreign_project_id = project.id
            foreign_media_id = asset.id

        media_path = _temp_path / "uploads" / str(foreign_org_id) / foreign_media_name
        media_path.parent.mkdir(parents=True, exist_ok=True)
        media_path.write_bytes(b"x")
        try:
            forms = self.client.get("/api/forms")
            self.assertEqual(forms.status_code, 200, forms.text)
            self.assertEqual({form["id"] for form in forms.json()}, {self.form_id})
            prior_override = main.app.dependency_overrides[main.current_user]
            main.app.dependency_overrides[main.current_user] = self._current_admin
            try:
                self.assertEqual(
                    self.client.get(f"/api/forms/{foreign_form_id}/versions").status_code,
                    404,
                )
            finally:
                main.app.dependency_overrides[main.current_user] = prior_override
            self.assertEqual(
                self.client.get(f"/api/projects/{foreign_project_id}/forms").status_code,
                404,
            )
            self.assertEqual(self.client.get(f"/api/media/{foreign_media_id}").status_code, 404)
            rejected = self.client.post(
                "/api/submissions",
                json=self._payload(form_id=foreign_form_id),
            )
            self.assertEqual(rejected.status_code, 404)
        finally:
            if media_path.exists():
                media_path.unlink()

    def test_questionnaire_draft_requires_independent_approval_and_rejects_stale_publish(self):
        main.app.dependency_overrides[main.require_project_manager] = self._current_admin
        main.app.dependency_overrides[main.require_questionnaire_author] = self._current_admin
        main.app.dependency_overrides[main.require_questionnaire_reviewer] = self._current_reviewer
        valid_schema = {
            "schema_version": 1,
            "fields": [{
                "name": "satisfaction",
                "label": "How satisfied are you?",
                "type": "number",
                "required": True,
            }],
            "groups": [],
        }
        try:
            with SessionLocal() as db:
                forms_before = db.query(Form).filter_by(
                    organization_id=self.organization_id,
                ).count()

            created = self.client.post(
                "/api/forms",
                json={"title": "Approval-gated questionnaire", "schema": valid_schema},
            )
            self.assertEqual(created.status_code, 200, created.text)
            draft = created.json()
            self.assertEqual(draft["status"], "draft")
            with SessionLocal() as db:
                self.assertEqual(
                    db.query(Form).filter_by(
                        organization_id=self.organization_id,
                    ).count(),
                    forms_before,
                )

            submitted = self.client.post(
                f"/api/questionnaire-drafts/{draft['id']}/submit",
            )
            self.assertEqual(submitted.status_code, 200, submitted.text)
            self.assertEqual(submitted.json()["status"], "pending_review")

            main.app.dependency_overrides[main.require_questionnaire_reviewer] = self._current_admin
            self_approval = self.client.post(
                f"/api/questionnaire-drafts/{draft['id']}/approve",
            )
            self.assertEqual(self_approval.status_code, 403, self_approval.text)
            main.app.dependency_overrides[main.require_questionnaire_reviewer] = self._current_reviewer

            approved = self.client.post(
                f"/api/questionnaire-drafts/{draft['id']}/approve",
            )
            self.assertEqual(approved.status_code, 200, approved.text)
            self.assertEqual(approved.json()["status"], "approved")
            published = self.client.post(
                f"/api/questionnaire-drafts/{draft['id']}/publish",
            )
            self.assertEqual(published.status_code, 200, published.text)
            form = published.json()["form"]
            self.assertEqual(form["version_number"], 1)

            revision_a = self.client.post(
                f"/api/forms/{form['id']}/versions",
                json={"title": "Revision A", "schema": valid_schema},
            )
            revision_b = self.client.post(
                f"/api/forms/{form['id']}/versions",
                json={"title": "Revision B", "schema": valid_schema},
            )
            self.assertEqual(revision_a.status_code, 200, revision_a.text)
            self.assertEqual(revision_b.status_code, 200, revision_b.text)
            for revision in (revision_a.json(), revision_b.json()):
                submitted_revision = self.client.post(
                    f"/api/questionnaire-drafts/{revision['id']}/submit",
                )
                self.assertEqual(submitted_revision.status_code, 200, submitted_revision.text)
                approved_revision = self.client.post(
                    f"/api/questionnaire-drafts/{revision['id']}/approve",
                )
                self.assertEqual(approved_revision.status_code, 200, approved_revision.text)

            published_revision = self.client.post(
                f"/api/questionnaire-drafts/{revision_a.json()['id']}/publish",
            )
            self.assertEqual(published_revision.status_code, 200, published_revision.text)
            stale_publish = self.client.post(
                f"/api/questionnaire-drafts/{revision_b.json()['id']}/publish",
            )
            self.assertEqual(stale_publish.status_code, 409, stale_publish.text)

            denied_history = self.client.get(f"/api/forms/{form['id']}/versions")
            self.assertEqual(denied_history.status_code, 403, denied_history.text)
            main.app.dependency_overrides[main.current_user] = self._current_admin
            history = self.client.get(f"/api/forms/{form['id']}/versions")
            self.assertEqual(history.status_code, 200, history.text)
            self.assertEqual([item["version_number"] for item in history.json()], [2, 1])
            main.app.dependency_overrides[main.current_user] = self._current_user
        finally:
            main.app.dependency_overrides.pop(main.require_project_manager, None)
            main.app.dependency_overrides.pop(main.require_questionnaire_author, None)
            main.app.dependency_overrides.pop(main.require_questionnaire_reviewer, None)

    def test_supervisor_reads_exports_and_situation_room_are_project_scoped(self):
        now = datetime.now(timezone.utc)
        schema = {
            "fields": [
                {
                    "name": "region",
                    "label": "Region",
                    "type": "select",
                    "choices": [{"value": "north", "label": "North"}],
                },
                {
                    "name": "channel",
                    "label": "Channel",
                    "type": "select",
                    "choices": [{"value": "phone", "label": "Phone"}],
                },
                {"name": "age", "label": "Age", "type": "number"},
            ],
            "groups": [],
        }
        with SessionLocal() as db:
            project_a = Project(
                organization_id=self.organization_id,
                project_code=f"scope-a-{uuid.uuid4().hex[:8]}",
                name="Supervisor project",
                created_by=self.admin_id,
                boundary_geojson={
                    "type": "FeatureCollection",
                    "features": [],
                    "properties": {"scope": "A"},
                },
            )
            project_b = Project(
                organization_id=self.organization_id,
                project_code=f"scope-b-{uuid.uuid4().hex[:8]}",
                name="Unrelated project",
                created_by=self.admin_id,
                boundary_geojson={
                    "type": "FeatureCollection",
                    "features": [],
                    "properties": {"scope": "B"},
                },
            )
            db.add_all([project_a, project_b])
            db.flush()
            form_a = db.get(Form, self.form_id)
            form_a.project_id = project_a.id
            form_a.schema = schema
            form_a.title = "Project A instrument"
            form_b = Form(
                organization_id=self.organization_id,
                project_id=project_b.id,
                title="Project B instrument",
                schema=schema,
            )
            enumerator_b = User(
                organization_id=self.organization_id,
                full_name="Project B Enumerator",
                email=f"{uuid.uuid4().hex}@example.test",
                password_hash="unused",
                access_code="445566",
                role="enumerator",
            )
            db.add_all([form_b, enumerator_b])
            db.flush()
            version_a = db.query(FormVersion).filter_by(
                form_id=form_a.id, version_number=1,
            ).first()
            version_a.title = form_a.title
            version_a.schema = schema
            version_b = FormVersion(
                form_id=form_b.id, version_number=1, title=form_b.title,
                schema=schema, created_by=self.admin_id,
            )
            db.add_all([version_a, version_b])
            db.flush()
            db.query(Assignment).filter_by(
                organization_id=self.organization_id,
                project_id=self.project_id,
                form_id=self.form_id,
                enumerator_id=self.user_id,
            ).update({"status": "paused"})
            assignment_a = Assignment(
                organization_id=self.organization_id,
                project_id=project_a.id,
                form_id=form_a.id,
                form_version_id=version_a.id,
                enumerator_id=self.user_id,
                assigned_by=self.admin_id,
                status="active",
                target_count=5,
            )
            assignment_b = Assignment(
                organization_id=self.organization_id,
                project_id=project_b.id,
                form_id=form_b.id,
                form_version_id=version_b.id,
                enumerator_id=enumerator_b.id,
                assigned_by=self.admin_id,
                status="active",
                target_count=5,
            )
            db.add_all([assignment_a, assignment_b])
            db.flush()
            foreign_project_draft = QuestionnaireDraft(
                organization_id=self.organization_id,
                project_id=project_b.id,
                title="Unrelated project draft",
                schema=schema,
                status="pending_review",
                created_by=self.admin_id,
                updated_by=self.admin_id,
                submitted_by=self.admin_id,
                submitted_at=now,
            )
            db.add(foreign_project_draft)
            db.add(ProjectMembership(
                organization_id=self.organization_id,
                project_id=project_a.id,
                user_id=self.reviewer_id,
                added_by=self.admin_id,
            ))
            submission_a = Submission(
                organization_id=self.organization_id,
                form_id=form_a.id,
                form_version_id=version_a.id,
                assignment_id=assignment_a.id,
                enumerator_id=self.user_id,
                instance_id=str(uuid.uuid4()),
                answers={"region": "north", "channel": "phone", "age": 34},
                latitude=6.5,
                longitude=3.4,
                submitted_at=now,
            )
            submission_b = Submission(
                organization_id=self.organization_id,
                form_id=form_b.id,
                form_version_id=version_b.id,
                assignment_id=assignment_b.id,
                enumerator_id=enumerator_b.id,
                instance_id=str(uuid.uuid4()),
                answers={"region": "north", "channel": "phone", "age": 51},
                latitude=7.5,
                longitude=4.4,
                submitted_at=now,
            )
            db.add_all([submission_a, submission_b])
            db.flush()
            db.add_all([
                LocationPing(
                    organization_id=self.organization_id,
                    user_id=self.user_id,
                    assignment_id=assignment_a.id,
                    latitude=6.5,
                    longitude=3.4,
                    recorded_at=now - timedelta(minutes=5),
                    captured_at=now - timedelta(minutes=5),
                ),
                LocationPing(
                    organization_id=self.organization_id,
                    user_id=enumerator_b.id,
                    assignment_id=assignment_b.id,
                    latitude=7.5,
                    longitude=4.4,
                    recorded_at=now,
                    captured_at=now,
                ),
            ])
            incident_a = FieldIncident(
                organization_id=self.organization_id,
                reporter_id=self.user_id,
                assignment_id=assignment_a.id,
                category="safety",
                description="Project A incident",
            )
            incident_b = FieldIncident(
                organization_id=self.organization_id,
                reporter_id=enumerator_b.id,
                assignment_id=assignment_b.id,
                category="safety",
                description="Project B incident",
            )
            db.add_all([incident_a, incident_b])
            db.flush()
            identity_ids = []
            for assignment, enumerator, suffix in (
                (assignment_a, self.user_id, "a"),
                (assignment_b, enumerator_b.id, "b"),
            ):
                asset = MediaAsset(
                    organization_id=self.organization_id,
                    uploader_id=enumerator,
                    original_name=f"identity-{suffix}.jpg",
                    stored_name=f"{uuid.uuid4().hex}.jpg",
                    content_type="image/jpeg",
                    size_bytes=0,
                    sha256=("a" if suffix == "a" else "b") * 64,
                )
                db.add(asset)
                db.flush()
                identity = IdentityVerification(
                    organization_id=self.organization_id,
                    assignment_id=assignment.id,
                    enumerator_id=enumerator,
                    media_asset_id=asset.id,
                    upload_key=f"identity-{uuid.uuid4().hex}",
                    latitude=6.5,
                    longitude=3.4,
                    accuracy=10,
                    captured_at=now,
                    gps_captured_at=now,
                    challenge="blink",
                    consent_given=True,
                    consented_at=now,
                    status="pending_review",
                    submitted_at=now,
                )
                db.add(identity)
                db.flush()
                identity_ids.append(identity.id)
            db.commit()
            project_a_id, project_b_id = project_a.id, project_b.id
            form_a_id, form_b_id = form_a.id, form_b.id
            version_a_id, version_b_id = version_a.id, version_b.id
            submission_a_id, submission_b_id = submission_a.id, submission_b.id
            incident_a_id, incident_b_id = incident_a.id, incident_b.id
            assignment_a_id, assignment_b_id = assignment_a.id, assignment_b.id
            foreign_project_draft_id = foreign_project_draft.id
            enumerator_b_id = enumerator_b.id

        prior_override = main.app.dependency_overrides[main.current_user]
        main.app.dependency_overrides[main.current_user] = self._current_reviewer
        try:
            for endpoint in ("boundary", "boundary.geojson"):
                allowed = self.client.get(f"/api/projects/{project_a_id}/{endpoint}")
                denied = self.client.get(f"/api/projects/{project_b_id}/{endpoint}")
                self.assertEqual(allowed.status_code, 200, allowed.text)
                self.assertEqual(denied.status_code, 404)

            visible_forms = self.client.get("/api/forms")
            self.assertEqual(visible_forms.status_code, 200, visible_forms.text)
            self.assertEqual(
                {row["id"] for row in visible_forms.json()},
                {form_a_id},
            )
            member_project_forms = self.client.get(
                f"/api/projects/{project_a_id}/forms",
            )
            self.assertEqual(member_project_forms.status_code, 200, member_project_forms.text)
            self.assertEqual(
                {row["id"] for row in member_project_forms.json()},
                {form_a_id},
            )
            self.assertEqual(
                self.client.get(
                    f"/api/projects/{project_b_id}/forms",
                ).status_code,
                404,
            )
            self.assertEqual(
                self.client.get(f"/api/forms/{form_a_id}/codebook.json").status_code,
                200,
            )
            self.assertEqual(
                self.client.get(f"/api/forms/{form_b_id}/codebook.json").status_code,
                404,
            )
            self.assertEqual(
                self.client.get(
                    f"/api/forms/{form_a_id}/versions/{version_a_id}",
                ).status_code,
                200,
            )
            self.assertEqual(
                self.client.get(
                    f"/api/forms/{form_b_id}/versions/{version_b_id}",
                ).status_code,
                404,
            )

            submissions = self.client.get("/api/submissions")
            self.assertEqual(submissions.status_code, 200, submissions.text)
            self.assertEqual({row["id"] for row in submissions.json()}, {submission_a_id})
            exported = self.client.get("/api/submissions/export.json")
            self.assertEqual(exported.status_code, 200, exported.text)
            self.assertEqual(
                {row["submission_id"] for row in exported.json()["submissions"]},
                {submission_a_id},
            )
            self.assertEqual(
                self.client.get(
                    "/api/submissions/export.json",
                    params={"project_id": project_b_id},
                ).status_code,
                404,
            )
            project_a_export = self.client.get(
                "/api/submissions/export.json",
                params={"project_id": project_a_id},
            )
            self.assertEqual(project_a_export.status_code, 200, project_a_export.text)
            self.assertEqual(
                {row["submission_id"] for row in project_a_export.json()["submissions"]},
                {submission_a_id},
            )
            self.assertEqual(
                self.client.post(
                    f"/api/submissions/{submission_b_id}/review",
                    json={"status": "approved", "note": "Cross-project attempt"},
                ).status_code,
                404,
            )
            self.assertEqual(
                self.client.post(
                    f"/api/submissions/{submission_a_id}/review",
                    json={"status": "approved", "note": "Reviewed in project"},
                ).status_code,
                200,
            )

            for endpoint, params in (
                ("frequency", {"question": "region"}),
                ("crosstab", {"row_question": "region", "column_question": "channel"}),
                ("numeric-summary", {"question": "age"}),
            ):
                allowed = self.client.get(
                    f"/api/analysis/{endpoint}",
                    params={"form_id": form_a_id, **params},
                )
                denied = self.client.get(
                    f"/api/analysis/{endpoint}",
                    params={"form_id": form_b_id, **params},
                )
                self.assertEqual(allowed.status_code, 200, allowed.text)
                self.assertEqual(denied.status_code, 404)

            dashboard = self.client.get("/api/situation-room/dashboard")
            self.assertEqual(dashboard.status_code, 200, dashboard.text)
            self.assertEqual(dashboard.json()["stats"]["total_received"], 1)
            self.assertEqual(
                {row["user_id"] for row in dashboard.json()["enumerators"]},
                {self.user_id},
            )
            self.assertEqual(
                {row["id"] for row in dashboard.json()["submissions"]},
                {submission_a_id},
            )

            map_data = self.client.get("/api/situation-room/map-data")
            self.assertEqual(map_data.status_code, 200, map_data.text)
            self.assertEqual(
                {row["project_id"] for row in map_data.json()["projects"]},
                {project_a_id},
            )
            self.assertEqual(
                {row["user_id"] for row in map_data.json()["locations"]},
                {self.user_id},
            )
            self.assertEqual(
                {row["id"] for row in map_data.json()["interviews"]},
                {submission_a_id},
            )
            self.assertEqual(
                self.client.get(
                    "/api/situation-room/map-data",
                    params={"project_id": project_b_id},
                ).status_code,
                404,
            )
            watch = self.client.get("/api/virtual-watch")
            self.assertEqual(watch.status_code, 200, watch.text)
            self.assertEqual(
                {row["user_id"] for row in watch.json()["enumerators"]},
                {self.user_id},
            )

            incidents = self.client.get("/api/situation-room/incidents")
            self.assertEqual(incidents.status_code, 200, incidents.text)
            self.assertEqual(
                {row["id"] for row in incidents.json()["items"]},
                {incident_a_id},
            )
            update_other_incident = self.client.patch(
                f"/api/situation-room/incidents/{incident_b_id}",
                json={"status": "acknowledged", "supervisor_note": "Reviewed"},
            )
            self.assertEqual(update_other_incident.status_code, 404)
            create_other_incident = self.client.post(
                "/api/situation-room/incidents",
                json={
                    "assignment_id": assignment_b_id,
                    "category": "safety",
                    "description": "Attempt to report another project incident.",
                },
            )
            self.assertEqual(create_other_incident.status_code, 404)

            identities = self.client.get("/api/identity-verifications")
            self.assertEqual(identities.status_code, 200, identities.text)
            self.assertEqual(
                {row["id"] for row in identities.json()},
                {identity_ids[0]},
            )
            review_other_identity = self.client.post(
                f"/api/identity-verifications/{identity_ids[1]}/review",
                json={"status": "verified", "note": "Reviewed"},
            )
            self.assertEqual(review_other_identity.status_code, 404)
            review_member_identity = self.client.post(
                f"/api/identity-verifications/{identity_ids[0]}/review",
                json={"status": "verified", "note": "Project member review"},
            )
            self.assertEqual(review_member_identity.status_code, 200)

            with SessionLocal() as db:
                enumerator = db.get(User, self.user_id)
                enumerator_assignment = db.get(Assignment, assignment_a_id)
                self.assertEqual(enumerator_assignment.enumerator_id, enumerator.id)
            main.app.dependency_overrides[main.current_user] = self._current_user
            enumerator_forms = self.client.get("/api/forms")
            self.assertEqual(
                {row["id"] for row in enumerator_forms.json()},
                {form_a_id},
            )
            enumerator_project_forms = self.client.get(
                f"/api/projects/{project_a_id}/forms",
            )
            self.assertEqual(
                {row["id"] for row in enumerator_project_forms.json()},
                {form_a_id},
            )
            self.assertEqual(
                self.client.get(
                    f"/api/forms/{form_a_id}/versions/{version_a_id}",
                ).status_code,
                200,
            )
            self.assertEqual(
                self.client.get(
                    f"/api/forms/{form_b_id}/versions/{version_b_id}",
                ).status_code,
                404,
            )
            self.assertNotEqual(enumerator_b_id, self.user_id)
        finally:
            main.app.dependency_overrides[main.current_user] = prior_override

    @unittest.skip("Messenger channels are intentionally disabled in this CMRG stabilization build")
    def test_project_messenger_enforces_assignment_scope_and_tracks_read_receipts(self):
        with SessionLocal() as db:
            project = Project(
                organization_id=self.organization_id,
                project_code=f"messenger-{uuid.uuid4().hex[:8]}",
                name="Messenger test project",
                status="active",
                created_by=self.admin_id,
            )
            db.add(project)
            db.flush()
            form = db.get(Form, self.form_id)
            form.project_id = project.id
            assignment = Assignment(
                organization_id=self.organization_id,
                project_id=project.id,
                form_id=form.id,
                enumerator_id=self.user_id,
                assigned_by=self.admin_id,
                status="active",
            )
            db.add_all([
                assignment,
                ProjectMembership(
                    organization_id=self.organization_id,
                    project_id=project.id,
                    user_id=self.reviewer_id,
                    added_by=self.admin_id,
                ),
            ])
            outsider = User(
                organization_id=self.organization_id,
                full_name="Unassigned Enumerator",
                email=f"{uuid.uuid4().hex}@example.test",
                password_hash="unused",
                access_code="876543",
                role="enumerator",
            )
            db.add(outsider)
            db.commit()
            project_id = project.id
            outsider_id = outsider.id

        prior_override = main.app.dependency_overrides[main.current_user]
        main.app.dependency_overrides[main.current_user] = self._current_reviewer
        try:
            channel = self.client.post(
                f"/api/messenger/projects/{project_id}/broadcast",
            )
            self.assertEqual(channel.status_code, 200, channel.text)
            thread_id = channel.json()["id"]

            main.app.dependency_overrides[main.current_user] = self._current_user
            listed = self.client.get("/api/messenger/threads")
            self.assertEqual(listed.status_code, 200, listed.text)
            self.assertEqual([item["id"] for item in listed.json()], [thread_id])

            client_id = f"field-{uuid.uuid4().hex}"
            sent = self.client.post(
                f"/api/messenger/threads/{thread_id}/messages",
                json={
                    "client_id": client_id,
                    "body": "Arrived at the approved interview location.",
                    "latitude": 6.5244,
                    "longitude": 3.3792,
                },
            )
            self.assertEqual(sent.status_code, 201, sent.text)
            duplicate = self.client.post(
                f"/api/messenger/threads/{thread_id}/messages",
                json={
                    "client_id": client_id,
                    "body": "Arrived at the approved interview location.",
                    "latitude": 6.5244,
                    "longitude": 3.3792,
                },
            )
            self.assertEqual(duplicate.status_code, 200, duplicate.text)
            self.assertEqual(duplicate.json()["id"], sent.json()["id"])

            main.app.dependency_overrides[main.current_user] = self._current_reviewer
            read = self.client.post(f"/api/messenger/threads/{thread_id}/read")
            self.assertEqual(read.status_code, 200, read.text)

            main.app.dependency_overrides[main.current_user] = self._current_user
            messages = self.client.get(
                f"/api/messenger/threads/{thread_id}/messages",
            )
            self.assertEqual(messages.status_code, 200, messages.text)
            self.assertEqual(len(messages.json()), 1)
            receipt = messages.json()[0]["read_receipts"]
            self.assertEqual([item["user_id"] for item in receipt], [self.reviewer_id])

            bad_photo = self.client.post(
                f"/api/messenger/threads/{thread_id}/messages",
                json={
                    "client_id": f"photo-{uuid.uuid4().hex}",
                    "photo_base64": base64.b64encode(b"not an image").decode(),
                    "photo_mime": "image/png",
                },
            )
            self.assertEqual(bad_photo.status_code, 422, bad_photo.text)
            image_bytes = base64.b64decode(
                "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/lE8AAAAASUVORK5CYII=",
            )
            photo_message = self.client.post(
                f"/api/messenger/threads/{thread_id}/messages",
                json={
                    "client_id": f"photo-{uuid.uuid4().hex}",
                    "photo_base64": base64.b64encode(image_bytes).decode(),
                    "photo_mime": "image/png",
                },
            )
            self.assertEqual(photo_message.status_code, 201, photo_message.text)
            photo_response = self.client.get(photo_message.json()["photo_url"])
            self.assertEqual(photo_response.status_code, 200, photo_response.text)
            self.assertEqual(photo_response.content, image_bytes)

            with SessionLocal() as db:
                self.assertEqual(
                    db.query(MessengerMessage).filter_by(
                        thread_id=thread_id,
                    ).count(),
                    2,
                )

            def current_outsider():
                with SessionLocal() as db:
                    return db.get(User, outsider_id)

            main.app.dependency_overrides[main.current_user] = current_outsider
            self.assertEqual(self.client.get("/api/messenger/threads").json(), [])
            self.assertEqual(
                self.client.get(
                    f"/api/messenger/threads/{thread_id}/messages",
                ).status_code,
                404,
            )
            self.assertEqual(
                self.client.get(photo_message.json()["photo_url"]).status_code,
                404,
            )
        finally:
            main.app.dependency_overrides[main.current_user] = prior_override

    @unittest.skip("Messenger channels are intentionally disabled in this CMRG stabilization build")
    def test_messenger_broadcast_is_delivered_to_assigned_enumerator_socket(self):
        with SessionLocal() as db:
            project = Project(
                organization_id=self.organization_id,
                project_code=f"messenger-live-{uuid.uuid4().hex[:8]}",
                name="Live messenger test",
                status="active",
                created_by=self.admin_id,
            )
            db.add(project)
            db.flush()
            form = db.get(Form, self.form_id)
            form.project_id = project.id
            db.add_all([
                Assignment(
                    organization_id=self.organization_id,
                    project_id=project.id,
                    form_id=form.id,
                    enumerator_id=self.user_id,
                    assigned_by=self.admin_id,
                    status="active",
                ),
                ProjectMembership(
                    organization_id=self.organization_id,
                    project_id=project.id,
                    user_id=self.reviewer_id,
                    added_by=self.admin_id,
                ),
            ])
            db.commit()
            project_id = project.id

        prior_override = main.app.dependency_overrides[main.current_user]
        main.app.dependency_overrides[main.current_user] = self._current_reviewer
        try:
            thread = self.client.post(
                f"/api/messenger/projects/{project_id}/broadcast",
            ).json()
            token = main.make_token(self.user_id)
            with self.client.websocket_connect(
                f"/api/live/{self.organization_id}",
                subprotocols=["cmrg-auth", token],
            ) as websocket:
                self.assertEqual(websocket.accepted_subprotocol, "cmrg-auth")
                sent = self.client.post(
                    f"/api/messenger/threads/{thread['id']}/messages",
                    json={
                        "client_id": f"live-{uuid.uuid4().hex}",
                        "body": "Supervisor dispatch test",
                    },
                )
                self.assertEqual(sent.status_code, 201, sent.text)
                event = websocket.receive_json()
                self.assertEqual(event["type"], "messenger_message")
                self.assertEqual(event["thread_id"], thread["id"])
                self.assertEqual(event["message"]["body"], "Supervisor dispatch test")
                main.app.dependency_overrides[main.current_user] = self._current_user
                read = self.client.post(f"/api/messenger/threads/{thread['id']}/read")
                self.assertEqual(read.status_code, 200, read.text)
                receipt = websocket.receive_json()
                self.assertEqual(receipt["type"], "messenger_read")
                self.assertEqual(receipt["message_ids"], [sent.json()["id"]])
        finally:
            main.app.dependency_overrides[main.current_user] = prior_override

    @unittest.skip("Messenger channels are intentionally disabled in this CMRG stabilization build")
    def test_direct_messenger_is_limited_to_supervisor_and_assigned_enumerator(self):
        with SessionLocal() as db:
            project = Project(
                organization_id=self.organization_id,
                project_code=f"messenger-direct-{uuid.uuid4().hex[:8]}",
                name="Direct support test",
                status="active",
                created_by=self.admin_id,
            )
            db.add(project)
            db.flush()
            form = db.get(Form, self.form_id)
            form.project_id = project.id
            assignment = Assignment(
                organization_id=self.organization_id,
                project_id=project.id,
                form_id=form.id,
                enumerator_id=self.user_id,
                assigned_by=self.admin_id,
                status="active",
            )
            db.add_all([
                assignment,
                ProjectMembership(
                    organization_id=self.organization_id,
                    project_id=project.id,
                    user_id=self.reviewer_id,
                    added_by=self.admin_id,
                ),
            ])
            db.flush()
            submission = Submission(
                organization_id=self.organization_id,
                form_id=form.id,
                assignment_id=assignment.id,
                enumerator_id=self.user_id,
                instance_id=f"qc-{uuid.uuid4().hex}",
                answers={"response": "synthetic QC test"},
                review_status="pending",
                submitted_at=datetime.now(timezone.utc),
            )
            db.add(submission)
            db.commit()
            project_id = project.id
            submission_id = submission.id

        prior_override = main.app.dependency_overrides[main.current_user]
        main.app.dependency_overrides[main.current_user] = self._current_reviewer
        try:
            created = self.client.post(
                "/api/messenger/direct",
                json={
                    "project_id": project_id,
                    "enumerator_id": self.user_id,
                },
            )
            self.assertEqual(created.status_code, 200, created.text)
            self.assertEqual(created.json()["kind"], "support_direct")
            thread_id = created.json()["id"]
            again = self.client.post(
                "/api/messenger/direct",
                json={
                    "project_id": project_id,
                    "enumerator_id": self.user_id,
                },
            )
            self.assertEqual(again.status_code, 200, again.text)
            self.assertEqual(again.json()["id"], thread_id)

            reviewed = self.client.post(
                f"/api/submissions/{submission_id}/review",
                json={
                    "status": "needs_correction",
                    "note": "Audio recording is unclear/bad — please redo the interview.",
                },
            )
            self.assertEqual(reviewed.status_code, 200, reviewed.text)
            self.assertEqual(reviewed.json()["review_status"], "needs_correction")
            sent = self.client.post(
                f"/api/messenger/threads/{thread_id}/messages",
                json={
                    "client_id": f"direct-{uuid.uuid4().hex}",
                    "body": "Please call at the next safe break.",
                    "submission_id": submission_id,
                },
            )
            self.assertEqual(sent.status_code, 201, sent.text)
            self.assertEqual(sent.json()["submission_id"], submission_id)

            wrong_reference = self.client.post(
                f"/api/messenger/threads/{thread_id}/messages",
                json={
                    "client_id": f"wrong-ref-{uuid.uuid4().hex}",
                    "body": "This reference should be rejected.",
                    "submission_id": 999999,
                },
            )
            self.assertEqual(wrong_reference.status_code, 404)

            main.app.dependency_overrides[main.current_user] = self._current_user
            received = self.client.get(
                f"/api/messenger/threads/{thread_id}/messages",
            )
            self.assertEqual(received.status_code, 200, received.text)
            self.assertEqual(received.json()[0]["body"], "Please call at the next safe break.")
            self.assertEqual(received.json()[0]["submission_id"], submission_id)
            self.assertEqual(
                self.client.post(
                    "/api/messenger/direct",
                    json={
                        "project_id": project_id,
                        "enumerator_id": self.user_id,
                    },
                ).status_code,
                403,
            )
            unauthorized_reference = self.client.post(
                f"/api/messenger/threads/{thread_id}/messages",
                json={
                    "client_id": f"enum-ref-{uuid.uuid4().hex}",
                    "body": "Enumerator cannot create QC references.",
                    "submission_id": submission_id,
                },
            )
            self.assertEqual(unauthorized_reference.status_code, 403)

            self.client.post(f"/api/messenger/threads/{thread_id}/read")
            main.app.dependency_overrides[main.current_user] = self._current_reviewer
            reviewed = self.client.get(
                f"/api/messenger/threads/{thread_id}/messages",
            )
            self.assertEqual(reviewed.status_code, 200, reviewed.text)
            self.assertEqual(
                [receipt["user_id"] for receipt in reviewed.json()[0]["read_receipts"]],
                [self.user_id],
            )
        finally:
            main.app.dependency_overrides[main.current_user] = prior_override

    def test_workspace_ai_provider_settings_are_encrypted_masked_and_authorized(self):
        previous_keys = (
            main.settings.openai_api_key,
            main.settings.gemini_api_key,
            main.settings.groq_api_key,
        )
        main.settings.openai_api_key = ""
        main.settings.gemini_api_key = ""
        main.settings.groq_api_key = ""
        vault_path = _temp_path / "ai-provider-vault" / f"{uuid.uuid4().hex}.json"
        try:
            with patch(
                "app.questionnaire_ai_settings._vault_path",
                return_value=vault_path,
            ):
                main.app.dependency_overrides[main.current_user] = self._current_researcher
                saved = self.client.put(
                    "/api/questionnaires/ai-provider",
                    json={
                        "provider": "groq",
                        "model": "llama-test",
                        "api_key": "test-workspace-groq-secret",
                    },
                )
                self.assertEqual(saved.status_code, 200, saved.text)
                self.assertEqual(saved.json()["provider"], "groq")
                self.assertEqual(saved.json()["masked_api_key"], "••••••••")
                self.assertEqual(saved.json()["key_source"], "workspace")
                self.assertNotIn("test-workspace-groq-secret", saved.text)
                self.assertNotIn(
                    "test-workspace-groq-secret",
                    vault_path.read_text(encoding="utf-8"),
                )
                self.assertEqual(
                    self.client.put(
                        "/api/questionnaires/ai-provider",
                        json={
                            "provider": "custom",
                            "model": "local-model",
                            "base_url": "http://localhost:11434/v1",
                        },
                    ).status_code,
                    403,
                )

                with patch(
                    "app.main.generate_questionnaire_from_brief",
                    new=AsyncMock(return_value={
                        "title": "Generated",
                        "schema": {
                            "schema_version": 1,
                            "fields": [{
                                "name": "answer",
                                "label": "Answer",
                                "type": "text",
                            }],
                            "groups": [],
                        },
                        "provider": "groq",
                        "warnings": [],
                    }),
                ) as generator:
                    generated = self.client.post(
                        "/api/questionnaires/ai-generate",
                        json={"brief": "Create a household survey with demographics"},
                    )
                self.assertEqual(generated.status_code, 200, generated.text)
                self.assertEqual(generator.await_args.args[2].provider, "groq")
                self.assertEqual(
                    generator.await_args.args[2].api_key,
                    "test-workspace-groq-secret",
                )
                self.assertNotIn("test-workspace-groq-secret", generated.text)

                with patch(
                    "app.main.test_questionnaire_ai_provider_connection",
                    new=AsyncMock(),
                ) as connection:
                    tested = self.client.post("/api/questionnaires/ai-provider/test")
                self.assertEqual(tested.status_code, 200, tested.text)
                self.assertEqual(tested.json(), {
                    "connected": True,
                    "provider": "groq",
                    "model": "llama-test",
                })
                self.assertEqual(
                    connection.await_args.args[0].api_key,
                    "test-workspace-groq-secret",
                )

                main.app.dependency_overrides[main.current_user] = self._current_user
                self.assertEqual(
                    self.client.get("/api/questionnaires/ai-provider").status_code,
                    403,
                )
                self.assertEqual(
                    self.client.put(
                        "/api/questionnaires/ai-provider",
                        json={"provider": "local"},
                    ).status_code,
                    403,
                )

                main.app.dependency_overrides[main.current_user] = self._current_admin
                custom_provider = self.client.put(
                    "/api/questionnaires/ai-provider",
                    json={
                        "provider": "custom",
                        "model": "workspace-model",
                        "base_url": "https://llm.example.test/v1",
                    },
                )
                self.assertEqual(custom_provider.status_code, 200, custom_provider.text)
                self.assertEqual(custom_provider.json()["base_url"], "https://llm.example.test/v1")
                self.assertTrue(custom_provider.json()["custom_endpoint_editable"])

                main.app.dependency_overrides[main.current_user] = self._current_researcher
                researcher_provider = self.client.get("/api/questionnaires/ai-provider")
                self.assertEqual(researcher_provider.status_code, 200, researcher_provider.text)
                self.assertEqual(researcher_provider.json()["base_url"], "")
                self.assertFalse(researcher_provider.json()["custom_endpoint_editable"])
        finally:
            (
                main.settings.openai_api_key,
                main.settings.gemini_api_key,
                main.settings.groq_api_key,
            ) = previous_keys


if __name__ == "__main__":
    unittest.main()
