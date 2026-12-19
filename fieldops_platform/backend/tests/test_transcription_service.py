import tempfile
import unittest
import wave
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

from app.transcription_service import transcribe_audio_file


class TranscriptionServiceTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory(prefix="cmrg-audio-fixture-")
        self.audio_path = Path(self.directory.name) / "silence.wav"
        with wave.open(str(self.audio_path), "wb") as audio_file:
            audio_file.setnchannels(1)
            audio_file.setsampwidth(2)
            audio_file.setframerate(16000)
            audio_file.writeframes(b"\x00\x00" * 16000)

    def tearDown(self):
        self.directory.cleanup()

    def test_silence_is_flagged_for_audio_quality_review(self):
        model = SimpleNamespace(
            transcribe=lambda samples, **kwargs: (
                iter(()),
                SimpleNamespace(language="en", language_probability=0.8),
            ),
        )
        with patch(
            "app.transcription_service._get_model",
            return_value=(model, "tiny"),
        ):
            result = transcribe_audio_file(str(self.audio_path))

        self.assertEqual(result["transcript_text"], "")
        self.assertEqual(result["quality_status"], "review")
        self.assertIn("silence or unclear audio", result["quality_warning"])
        self.assertEqual(result["confidence_score"], 0)
        self.assertEqual(result["no_speech_probability"], 1)

    def test_low_confidence_segment_is_flagged_without_losing_its_transcript(self):
        segment = SimpleNamespace(
            start=0,
            end=1,
            text="unclear response",
            avg_logprob=-2.0,
            no_speech_prob=0.1,
        )
        model = SimpleNamespace(
            transcribe=lambda samples, **kwargs: (
                iter((segment,)),
                SimpleNamespace(language="en", language_probability=0.8),
            ),
        )
        with patch(
            "app.transcription_service._get_model",
            return_value=(model, "tiny"),
        ):
            result = transcribe_audio_file(str(self.audio_path))

        self.assertEqual(result["transcript_text"], "unclear response")
        self.assertEqual(result["quality_status"], "review")
        self.assertGreater(result["confidence_score"], 0)


if __name__ == "__main__":
    unittest.main()
