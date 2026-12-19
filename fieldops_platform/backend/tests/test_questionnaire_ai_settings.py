import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.config import Settings
from app.questionnaire_ai_settings import (
    QuestionnaireAISettingsError,
    _vault_path,
    get_questionnaire_ai_provider,
    public_questionnaire_ai_provider,
    save_questionnaire_ai_provider,
    validate_custom_base_url,
)


class QuestionnaireAISettingsTests(unittest.TestCase):
    def setUp(self):
        self.temporary_directory = tempfile.TemporaryDirectory()
        self.vault_path = Path(self.temporary_directory.name) / "workspace-providers.json"
        self.settings = Settings(
            _env_file=None,
            session_secret="test-session-secret-with-sufficient-entropy",
            openai_api_key="",
            gemini_api_key="",
            groq_api_key="",
        )
        self.vault_path_patch = patch(
            "app.questionnaire_ai_settings._vault_path",
            return_value=self.vault_path,
        )
        self.vault_path_patch.start()

    def tearDown(self):
        self.vault_path_patch.stop()
        self.temporary_directory.cleanup()

    def test_workspace_key_is_encrypted_scoped_and_never_returned(self):
        api_key = "private-workspace-groq-key"
        result = save_questionnaire_ai_provider(
            12,
            self.settings,
            provider="groq",
            model="llama-test",
            api_key=api_key,
        )

        self.assertTrue(result["has_api_key"])
        self.assertEqual(result["masked_api_key"], "••••••••")
        self.assertEqual(result["key_source"], "workspace")
        self.assertNotIn(api_key, result.values())
        self.assertNotIn(api_key, self.vault_path.read_text(encoding="utf-8"))
        self.assertEqual(
            get_questionnaire_ai_provider(12, self.settings).api_key,
            api_key,
        )
        self.assertEqual(
            get_questionnaire_ai_provider(13, self.settings).provider,
            "local",
        )

    def test_environment_defaults_select_first_configured_provider(self):
        settings = Settings(
            _env_file=None,
            openai_api_key="",
            gemini_api_key="",
            groq_api_key="environment-groq-key",
        )

        selected = get_questionnaire_ai_provider(1, settings)

        self.assertEqual(selected.provider, "groq")
        self.assertEqual(selected.key_source, "environment")
        self.assertEqual(selected.api_key, "environment-groq-key")
        self.assertFalse(_vault_path().exists())

    def test_clearing_workspace_key_falls_back_to_environment_key(self):
        settings = Settings(
            _env_file=None,
            openai_api_key="",
            gemini_api_key="",
            groq_api_key="environment-groq-key",
        )
        save_questionnaire_ai_provider(
            2,
            settings,
            provider="groq",
            model="llama-test",
            api_key="workspace-groq-key",
        )

        cleared = save_questionnaire_ai_provider(
            2,
            settings,
            provider="groq",
            model="llama-test",
            clear_api_key=True,
        )

        selected = get_questionnaire_ai_provider(2, settings)
        self.assertEqual(cleared["key_source"], "environment")
        self.assertEqual(selected.api_key, "environment-groq-key")

    def test_workspace_key_is_not_reused_for_another_selected_provider(self):
        save_questionnaire_ai_provider(
            3,
            self.settings,
            provider="groq",
            model="llama-test",
            api_key="workspace-groq-key",
        )

        save_questionnaire_ai_provider(
            3,
            self.settings,
            provider="openai",
            model="gpt-test",
        )

        openai = get_questionnaire_ai_provider(3, self.settings)
        self.assertEqual(openai.provider, "openai")
        self.assertEqual(openai.api_key, "")
        save_questionnaire_ai_provider(
            3,
            self.settings,
            provider="groq",
            model="llama-test",
        )
        self.assertEqual(
            get_questionnaire_ai_provider(3, self.settings).api_key,
            "workspace-groq-key",
        )

    def test_custom_url_requires_valid_scheme_and_rejects_embedded_credentials(self):
        self.assertEqual(
            validate_custom_base_url("http://localhost:11434/v1/"),
            "http://localhost:11434/v1",
        )
        self.assertEqual(
            validate_custom_base_url("http://ollama:11434/v1"),
            "http://ollama:11434/v1",
        )
        self.assertEqual(
            validate_custom_base_url("https://llm.example.com/v1"),
            "https://llm.example.com/v1",
        )
        for value in (
            "http://llm.example.com/v1",
            "https://user:password@llm.example.com/v1",
            "https://llm.example.com/v1?key=secret",
            "file:///etc/passwd",
        ):
            with self.subTest(value=value), self.assertRaises(ValueError):
                validate_custom_base_url(value)

    def test_invalid_or_tampered_vault_is_reported(self):
        self.vault_path.parent.mkdir(parents=True, exist_ok=True)
        self.vault_path.write_text('{"organizations":[]}', encoding="utf-8")

        with self.assertRaises(QuestionnaireAISettingsError):
            get_questionnaire_ai_provider(1, self.settings)
