import sys
import unittest
from pathlib import Path
from pydantic import ValidationError

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from app.schemas import (
    AccessRequestIn,
    AccessRequestReviewIn,
    FormIn,
    LocationIn,
    LoginIn,
    QuestionnaireAIGenerateIn,
    QuestionnaireAIProviderSettingsIn,
    RegisterIn,
    StaffInvitationIn,
    SubmissionIn,
)


class RequestSchemaTests(unittest.TestCase):
    def test_location_bounds_are_enforced(self):
        self.assertEqual(LocationIn(latitude=6.5, longitude=3.4, battery=80).battery, 80)
        with self.assertRaises(ValidationError):
            LocationIn(latitude=120, longitude=3.4)
        with self.assertRaises(ValidationError):
            LocationIn(latitude=6.5, longitude=3.4, battery=150)

    def test_submission_duration_and_coordinates_are_bounded(self):
        item = SubmissionIn(form_id=1, instance_id="instance-123", answers={}, duration_seconds=90)
        self.assertEqual(item.duration_seconds, 90)
        with self.assertRaises(ValidationError):
            SubmissionIn(form_id=1, instance_id="instance-123", answers={}, duration_seconds=-1)
        with self.assertRaises(ValidationError):
            SubmissionIn(form_id=1, instance_id="instance-123", answers={}, latitude=95)

    def test_submission_timing_keeps_device_times_and_validates_event_identity(self):
        event = {
            "event_id": "timing-event-0001",
            "event_type": "interview_paused",
            "occurred_at": "2026-11-20T11:59:30Z",
        }
        item = SubmissionIn(
            form_id=1,
            instance_id="instance-123",
            answers={},
            duration_seconds=45,
            device_started_at="2026-11-20T11:59:00Z",
            device_finished_at="2026-11-20T12:00:00Z",
            elapsed_duration_seconds=60,
            active_duration_seconds=45,
            timing_events=[event],
        )
        self.assertEqual(item.active_duration_seconds, 45)
        self.assertEqual(item.timing_events[0].event_id, event["event_id"])

        with self.assertRaises(ValidationError):
            SubmissionIn(
                form_id=1,
                instance_id="instance-123",
                answers={},
                device_started_at="2026-11-20T11:59:00",
            )
        with self.assertRaises(ValidationError):
            SubmissionIn(
                form_id=1,
                instance_id="instance-123",
                answers={},
                timing_events=[event, event],
            )

    def test_geofence_radius_must_be_positive(self):
        with self.assertRaises(ValidationError):
            FormIn(title="Survey", schema={}, geofence_enabled=True, target_lat=6.5, target_lon=3.4, radius_m=0)

    def test_form_schema_alias_remains_api_compatible(self):
        form = FormIn(title="Sample survey", schema={"fields": []})
        self.assertEqual(form.schema_data, {"fields": []})

    def test_researcher_role_can_be_requested_and_only_assigned_by_workspace_review(self):
        request = AccessRequestIn(
            full_name="Survey Researcher",
            email="researcher@example.com",
            confirm_email="researcher@example.com",
            department="Research and Project Management",
            requested_role="Researcher / Survey Author",
            password="StrongPass123!",
            confirm_password="StrongPass123!",
        )
        invitation = StaffInvitationIn(
            full_name="Survey Researcher",
            email="researcher-invite@example.com",
            role="researcher",
            department="Research and Project Management",
        )
        review = AccessRequestReviewIn(action="approve", assigned_role="researcher")

        self.assertEqual(request.requested_role, "Researcher / Survey Author")
        self.assertEqual(invitation.role, "researcher")
        self.assertEqual(review.assigned_role, "researcher")

    def test_questionnaire_generation_brief_is_trimmed_and_bounded(self):
        request = QuestionnaireAIGenerateIn(brief="  Create a local household survey  ")
        self.assertEqual(request.brief, "Create a local household survey")
        with self.assertRaises(ValidationError):
            QuestionnaireAIGenerateIn(brief="short")

    def test_questionnaire_provider_keys_are_secret_and_bounded(self):
        key = "workspace-private-provider-key"
        request = QuestionnaireAIProviderSettingsIn(
            provider="groq",
            api_key=key,
        )
        self.assertNotIn(key, request.model_dump_json())
        with self.assertRaises(ValidationError) as error:
            QuestionnaireAIProviderSettingsIn(
                provider="groq",
                api_key="x" * 4097,
            )
        self.assertNotIn("x" * 100, str(error.exception))

    def test_password_byte_limit_matches_bcrypt_capacity(self):
        RegisterIn(
            organization_name="Research Org",
            organization_slug="research-org",
            full_name="Field Worker",
            email="worker@example.test",
            password="é" * 36,
        )
        with self.assertRaises(ValidationError):
            RegisterIn(
                organization_name="Research Org",
                organization_slug="research-org",
                full_name="Field Worker",
                email="worker@example.test",
                password="é" * 37,
            )
        with self.assertRaises(ValidationError):
            LoginIn(email="worker@example.test", password="é" * 37)
