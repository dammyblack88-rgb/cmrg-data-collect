import tempfile
import unittest
from pathlib import Path

import pyreadstat

from app.statistical_export import (
    StatisticalExportError,
    build_statistical_dataframe,
    write_statistical_export,
)


class StatisticalExportTests(unittest.TestCase):
    def setUp(self):
        self.form_id = 17
        self.version_id = 44
        self.rows = [{
            "submission_id": 1,
            "unique_instance_id": "instance-1",
            "form_id": self.form_id,
            "form_title": "Household survey",
            "form_version_id": self.version_id,
            "form_version_number": 2,
            "project_id": 9,
            "enumerator_id": 6,
            "enumerator_name": "Field worker",
            "enumerator_email": "worker@example.test",
            "submitted_at": "2026-01-02T03:04:05+00:00",
            "review_status": "approved",
            "review_note": None,
            "latitude": 6.5,
            "longitude": 3.4,
            "gps_accuracy": 8.0,
            "gps_captured_at": None,
            "geofence_verified": True,
            "distance_from_target_m": 2.0,
            "duration_seconds": 55,
            "device_started_at": None,
            "device_finished_at": None,
            "device_submitted_at": None,
            "elapsed_duration_seconds": 70,
            "active_duration_seconds": 55,
            "pause_count": 1,
            "timing_events": [],
            "quality_flags": "",
            "audio_transcript": "",
            "audio_transcription_quality": "",
            "audio_transcription_confidence": "",
            "age": "31",
            "gender": "f",
            "interests": ["health", "education"],
            "household": {"district": "Central"},
            "roster": [{"name": "Member A"}, {"name": "Member B"}],
        }]
        self.schemas = {
            self.form_id: [{
                "version_id": self.version_id,
                "version_number": 2,
                "schema": {
                    "fields": [
                        {"name": "age", "label": "Respondent age", "type": "number"},
                        {
                            "name": "gender",
                            "label": "Gender",
                            "type": "select",
                            "choices": [
                                {"value": "f", "label": "Female"},
                                {"value": "m", "label": "Male"},
                            ],
                        },
                        {
                            "name": "interests",
                            "label": "Interests",
                            "type": "select_multiple",
                            "choices": [
                                {"value": "health", "label": "Health"},
                                {"value": "education", "label": "Education"},
                            ],
                        },
                    ],
                    "groups": [
                        {
                            "name": "household",
                            "label": "Household",
                            "fields": [
                                {"name": "district", "label": "District", "type": "text"},
                            ],
                            "groups": [],
                        },
                        {
                            "name": "roster",
                            "label": "Household roster",
                            "type": "repeat",
                            "fields": [
                                {"name": "name", "label": "Member name", "type": "text"},
                            ],
                            "groups": [],
                        },
                    ],
                },
            }],
        }

    def _read_export(self, format_name):
        content = write_statistical_export(self.rows, self.schemas, format_name)
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / f"data.{format_name}"
            path.write_bytes(content)
            reader = pyreadstat.read_sav if format_name == "sav" else pyreadstat.read_dta
            return reader(str(path))

    def test_sav_and_dta_include_labeled_categories_and_repeat_json(self):
        for format_name in ("sav", "dta"):
            with self.subTest(format=format_name):
                dataframe, metadata = self._read_export(format_name)
                self.assertEqual(len(dataframe), 1)
                self.assertEqual(dataframe["f17_age"].iloc[0], 31)
                gender_column = "f17_gender"
                self.assertEqual(dataframe[gender_column].iloc[0], 1)
                self.assertEqual(
                    metadata.variable_value_labels[gender_column][1],
                    "Female",
                )
                self.assertEqual(dataframe["f17_interests_health"].iloc[0], 1)
                self.assertEqual(dataframe["f17_interests_education"].iloc[0], 1)
                self.assertEqual(
                    dataframe["f17_household_district"].iloc[0],
                    "Central",
                )
                self.assertEqual(
                    dataframe["f17_roster"].iloc[0],
                    '[{"name":"Member A"},{"name":"Member B"}]',
                )

    def test_rejects_malformed_numeric_answer_instead_of_silently_coercing(self):
        invalid_rows = [{**self.rows[0], "age": "thirty-one"}]
        with self.assertRaisesRegex(StatisticalExportError, "age"):
            build_statistical_dataframe(invalid_rows, self.schemas)

    def test_empty_export_still_contains_metadata_columns(self):
        dataframe, _, _ = build_statistical_dataframe([], {})
        self.assertIn("submission_id", dataframe.columns)
        self.assertIn("audio_transcript", dataframe.columns)
        self.assertEqual(len(dataframe), 0)


if __name__ == "__main__":
    unittest.main()
