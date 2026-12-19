import sys
import json
import unittest
from pathlib import Path
from unittest.mock import AsyncMock, Mock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.config import Settings
from app.questionnaire_ai_settings import QuestionnaireAIProvider
from app.questionnaire_generation import (
    _generate_with_gemini,
    _generate_with_openai,
    generate_local_questionnaire,
    generate_questionnaire_from_brief,
    test_questionnaire_ai_provider_connection as check_questionnaire_ai_provider_connection,
)
from app.questionnaire_schema import validate_questionnaire_schema


class QuestionnaireGenerationTests(unittest.IsolatedAsyncioTestCase):
    async def test_local_generation_creates_valid_schema_with_requested_media_and_logic(self):
        brief = (
            "Create a household health and brand awareness survey in Lagos "
            "with demographics, GPS, photo, and audio consent"
        )
        generated = await generate_questionnaire_from_brief(
            brief,
            Settings(_env_file=None, openai_api_key="", gemini_api_key=""),
        )

        self.assertEqual(generated["provider"], "local")
        self.assertTrue(validate_questionnaire_schema(generated["schema"])["valid"])
        self.assertIn("Lagos", generated["title"])
        self.assertEqual(generated["schema"]["default_language"], "en")
        fields = [
            field
            for group in generated["schema"]["groups"]
            for field in group["fields"]
        ]
        field_types = {field["type"] for field in fields}
        self.assertTrue({"number", "select", "select_multiple", "gps", "photo", "audio"} <= field_types)
        self.assertTrue(any(field.get("relevant") for field in fields))
        self.assertTrue(any("consent" in field["name"] for field in fields))

    def test_local_generation_obeys_explicit_section_count_and_adds_skip_logic(self):
        generated = generate_local_questionnaire(
            "Create a 3 section energy drink survey with demographics and skip logic"
        )

        self.assertEqual(len(generated["schema"]["groups"]), 3)
        self.assertTrue(validate_questionnaire_schema(generated["schema"])["valid"])
        self.assertTrue(any(
            field.get("relevant")
            for group in generated["schema"]["groups"]
            for field in group["fields"]
        ))

    def test_local_generation_preserves_a_requested_single_section(self):
        generated = generate_local_questionnaire(
            "Create a 1 section customer satisfaction survey"
        )

        self.assertEqual(len(generated["schema"]["groups"]), 1)
        self.assertTrue(validate_questionnaire_schema(generated["schema"])["valid"])

    async def test_local_fallback_does_not_require_external_provider_keys(self):
        with patch(
            "app.questionnaire_generation.httpx.AsyncClient",
            side_effect=AssertionError("local generation must not make a network request"),
        ) as client:
            generated = await generate_questionnaire_from_brief(
                "Create a short household questionnaire with age and household size",
                Settings(_env_file=None, openai_api_key="", gemini_api_key=""),
            )

        client.assert_not_called()
        self.assertEqual(generated["provider"], "local")
        self.assertEqual(generated["warnings"], [])

    async def test_configured_openai_provider_is_selected_and_its_schema_is_validated(self):
        template = generate_local_questionnaire("Create a household survey with demographics")
        response = {**template, "provider": "openai"}
        configuration = Settings(
            _env_file=None,
            openai_api_key="configured-openai-key",
            gemini_api_key="configured-gemini-key",
        )
        with patch(
            "app.questionnaire_generation._generate_with_openai_compatible",
            new=AsyncMock(return_value=response),
        ) as openai, patch(
            "app.questionnaire_generation._generate_with_gemini_provider",
            new=AsyncMock(),
        ) as gemini:
            generated = await generate_questionnaire_from_brief(
                "Create a household survey with demographics",
                configuration,
            )

        openai.assert_awaited_once()
        gemini.assert_not_awaited()
        self.assertTrue(validate_questionnaire_schema(generated["schema"])["valid"])

    async def test_openai_response_is_parsed_without_exposing_provider_credentials(self):
        template = generate_local_questionnaire("Create a household survey")
        response = Mock()
        response.json.return_value = {
            "choices": [{"message": {"content": json.dumps(template)}}],
        }
        client = AsyncMock()
        client.post.return_value = response
        client_context = AsyncMock()
        client_context.__aenter__.return_value = client
        configuration = Settings(
            _env_file=None,
            openai_api_key="test-openai-key",
            openai_questionnaire_model="test-model",
        )

        with patch("app.questionnaire_generation.httpx.AsyncClient", return_value=client_context):
            generated = await _generate_with_openai("Create a household survey", configuration)

        request = client.post.await_args
        self.assertEqual(request.args[0], "https://api.openai.com/v1/chat/completions")
        self.assertEqual(request.kwargs["headers"]["Authorization"], "Bearer test-openai-key")
        self.assertEqual(generated["provider"], "openai")

    async def test_gemini_response_is_parsed_using_configured_model(self):
        template = generate_local_questionnaire("Create a household survey")
        response = Mock()
        response.json.return_value = {
            "candidates": [{
                "content": {"parts": [{"text": json.dumps(template)}]},
            }],
        }
        client = AsyncMock()
        client.post.return_value = response
        client_context = AsyncMock()
        client_context.__aenter__.return_value = client
        configuration = Settings(
            _env_file=None,
            gemini_api_key="test-gemini-key",
            gemini_questionnaire_model="test-gemini-model",
        )

        with patch("app.questionnaire_generation.httpx.AsyncClient", return_value=client_context):
            generated = await _generate_with_gemini("Create a household survey", configuration)

        request = client.post.await_args
        self.assertIn("test-gemini-model", request.args[0])
        self.assertEqual(request.kwargs["headers"], {"x-goog-api-key": "test-gemini-key"})
        self.assertEqual(generated["provider"], "gemini")

    async def test_workspace_provider_routes_groq_and_custom_without_exposing_key(self):
        template = generate_local_questionnaire("Create a household survey")
        for selected, endpoint in (
            (
                QuestionnaireAIProvider("groq", "llama-test", "", "workspace-groq-key", "workspace"),
                "https://api.groq.com/openai/v1/chat/completions",
            ),
            (
                QuestionnaireAIProvider("custom", "local-model", "http://localhost:11434/v1", "", ""),
                "http://localhost:11434/v1/chat/completions",
            ),
        ):
            with self.subTest(provider=selected.provider), patch(
                "app.questionnaire_generation._generate_with_openai_compatible",
                new=AsyncMock(return_value={**template, "provider": selected.provider}),
            ) as request:
                generated = await generate_questionnaire_from_brief(
                    "Create a household survey",
                    Settings(_env_file=None),
                    selected,
                )

            self.assertEqual(generated["provider"], selected.provider)
            self.assertEqual(request.await_args.args[1], selected)
            self.assertEqual(request.await_args.args[2], endpoint)
            if selected.api_key:
                self.assertNotIn(selected.api_key, json.dumps(generated))

    async def test_test_connection_sends_groq_key_only_to_provider_request(self):
        response = Mock()
        response.json.return_value = {"choices": [{"message": {"content": "OK"}}]}
        client = AsyncMock()
        client.post.return_value = response
        client_context = AsyncMock()
        client_context.__aenter__.return_value = client
        selected = QuestionnaireAIProvider(
            "groq",
            "llama-test",
            "",
            "workspace-groq-key",
            "workspace",
        )

        with patch("app.questionnaire_generation.httpx.AsyncClient", return_value=client_context):
            await check_questionnaire_ai_provider_connection(selected)

        self.assertEqual(
            client.post.await_args.kwargs["headers"]["Authorization"],
            "Bearer workspace-groq-key",
        )
        self.assertNotIn("workspace-groq-key", str(client.post.await_args.args))
