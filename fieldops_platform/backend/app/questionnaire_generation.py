import json
import re
from typing import Any
from urllib.parse import quote

import httpx

from .config import Settings
from .questionnaire_ai_settings import QuestionnaireAIProvider
from .questionnaire_schema import validate_questionnaire_schema


class QuestionnaireGenerationError(Exception):
    pass


class QuestionnaireProviderNotConfigured(QuestionnaireGenerationError):
    pass


def _choice(label: str) -> dict[str, str]:
    return {
        "label": label,
        "value": re.sub(r"[^a-z0-9]+", "_", label.casefold()).strip("_"),
    }


def _field(name: str, label: str, question_type: str, **options: Any) -> dict[str, Any]:
    return {
        "name": name,
        "label": label,
        "type": question_type,
        **options,
    }


def _brief_title(brief: str) -> str:
    title = re.sub(
        r"^\s*(?:please\s+)?(?:create|generate|design|build|make)\s+(?:a|an|the)?\s*",
        "",
        brief,
        flags=re.IGNORECASE,
    )
    title = re.split(r"\b(?:with|including|include|and add)\b", title, maxsplit=1, flags=re.IGNORECASE)[0]
    title = re.sub(r"\s+", " ", title).strip(" .,:;")
    if title and "survey" not in title.casefold() and "questionnaire" not in title.casefold():
        title += " Survey"
    return title[:240].title().replace("Cmrg", "CMRG") or "Research Questionnaire"


def _section(name: str, label: str, fields: list[dict[str, Any]]) -> dict[str, Any]:
    return {
        "name": name,
        "label": label,
        "type": "group",
        "fields": fields,
        "groups": [],
    }


def generate_local_questionnaire(brief: str) -> dict[str, Any]:
    text = brief.casefold()
    sections: list[dict[str, Any]] = [
        _section("interview_consent", "Interview consent", [
            _field(
                "interview_consent",
                "Do you agree to take part in this interview?",
                "select",
                required=True,
                choices=[_choice("Yes"), _choice("No")],
            ),
        ]),
    ]

    demographics = any(term in text for term in (
        "demographic", "respondent", "age", "gender", "household",
    ))
    if demographics:
        fields = [
            _field("respondent_age", "What is your age in completed years?", "number", required=False),
            _field(
                "respondent_gender",
                "How do you describe your gender?",
                "select",
                required=False,
                choices=[_choice("Woman"), _choice("Man"), _choice("Another identity"), _choice("Prefer not to say")],
            ),
        ]
        if "household" in text:
            fields.append(_field("household_size", "How many people live in this household?", "number", required=False))
            sections.append(_section("household_profile", "Household profile", fields))
        else:
            sections.append(_section("respondent_profile", "Respondent profile", fields))

    if any(term in text for term in ("health", "clinic", "hospital", "wellbeing", "well-being")):
        sections.append(_section("health_access", "Health and access", [
            _field(
                "health_facility_visit",
                "Have you visited a health facility in the last 12 months?",
                "select",
                required=True,
                choices=[_choice("Yes"), _choice("No")],
            ),
            _field(
                "health_visit_reason",
                "What was the main reason for the visit?",
                "text",
                required=False,
                relevant="${health_facility_visit} = 'yes'",
            ),
            _field(
                "health_access_rating",
                "How easy was it to access the care you needed?",
                "select",
                required=False,
                choices=[_choice("Very easy"), _choice("Somewhat easy"), _choice("Somewhat difficult"), _choice("Very difficult")],
            ),
        ]))

    if any(term in text for term in ("brand", "product", "consumer", "awareness")):
        sections.append(_section("brand_awareness", "Brand awareness", [
            _field("brand_recall", "Which brands in this category come to mind first?", "text", required=False),
            _field(
                "brand_awareness",
                "Have you heard of the brands in this category?",
                "select",
                required=True,
                choices=[_choice("Yes"), _choice("No"), _choice("Not sure")],
            ),
            _field(
                "brand_purchase_frequency",
                "How often do you buy products in this category?",
                "select",
                required=False,
                relevant="${brand_awareness} = 'yes'",
                choices=[_choice("Weekly"), _choice("Monthly"), _choice("Less often"), _choice("Never")],
            ),
            _field(
                "brand_preferences",
                "Which factors influence your choice? Select all that apply.",
                "select_multiple",
                required=False,
                choices=[_choice("Price"), _choice("Quality"), _choice("Availability"), _choice("Recommendation"), _choice("Other")],
            ),
        ]))

    media_fields: list[dict[str, Any]] = []
    if re.search(r"\b(gps|location|geolocation|coordinates)\b", text):
        media_fields.append(_field("interview_location", "Capture the interview location", "gps", required=True))
    if re.search(r"\b(photo|photograph|image|picture)\b", text):
        media_fields.append(_field("supporting_photo", "Take an optional supporting photo", "photo", required=False))
    if re.search(r"\b(audio|record|recording)\b", text):
        media_fields.extend([
            _field(
                "audio_consent",
                "Do you consent to an audio recording?",
                "select",
                required=True,
                choices=[_choice("Yes"), _choice("No")],
            ),
            _field(
                "interview_audio",
                "Record the interview audio",
                "audio",
                required=False,
                relevant="${audio_consent} = 'yes'",
            ),
        ])
    if media_fields:
        sections.append(_section("field_evidence", "Location and field evidence", media_fields))

    requests_skip_logic = re.search(r"\b(skip logic|branching|conditional questions?)\b", text)
    has_skip_logic = any(
        field.get("relevant")
        for section in sections
        for field in section["fields"]
    )
    if requests_skip_logic and not has_skip_logic:
        sections.append(_section("screening_logic", "Screening and follow-up", [
            _field(
                "screening_applies",
                "Does this topic apply to you?",
                "select",
                required=True,
                choices=[_choice("Yes"), _choice("No")],
            ),
            _field(
                "screening_followup",
                "Please tell us more",
                "text",
                required=False,
                relevant="${screening_applies} = 'yes'",
            ),
        ]))

    if len(sections) == 1 and len(sections[0]["fields"]) == 1 and not demographics and not media_fields:
        sections.append(_section("research_topic", "Research topic", [
            _field("topic_response", "What would you like to share about this topic?", "text", required=False),
        ]))

    requested_sections = re.search(r"\b(\d{1,2})\s+sections?\b", text)
    if requested_sections:
        count = min(12, max(1, int(requested_sections.group(1))))
        if len(sections) > count:
            combined_fields = [
                field
                for section in sections
                for field in section["fields"]
            ]
            sections = [_section("survey_questions", "Survey questions", combined_fields)]
            while len(sections) < count:
                index = len(sections) + 1
                sections.append(_section(
                    f"additional_section_{index}",
                    f"Additional section {index}",
                    [_field(f"additional_topic_{index}", "What else would you like to tell us about this topic?", "text", required=False)],
                ))
        else:
            while len(sections) < count:
                index = len(sections) + 1
                sections.append(_section(
                    f"additional_section_{index}",
                    f"Additional section {index}",
                    [_field(f"additional_topic_{index}", "What else would you like to tell us about this topic?", "text", required=False)],
                ))

    schema = {
        "schema_version": 1,
        "default_language": "en",
        "fields": [],
        "groups": sections,
    }
    return {"title": _brief_title(brief), "schema": schema, "provider": "local"}


_GENERATION_INSTRUCTIONS = """Create a concise, ethical, field-ready questionnaire.
Return one JSON object with exactly these top-level keys: title and schema.
schema must use schema_version 1, default_language "en", fields (array), and groups (array).
Supported field types: text, number, date, time, datetime, select, select_multiple, gps, photo, audio, note, calculated.
Each group must have name, label, type "group" or "repeat", fields, and groups.
Each field must have a unique snake_case name, clear label, supported type, and required boolean.
select and select_multiple fields require choices with unique value and readable label.
Use relevant expressions like ${consent} = 'yes' for justified skip logic. Use translations only when requested.
Use only data collection requested by the brief; keep photo/audio optional unless explicitly required and include consent before recording.
Do not include markdown, commentary, respondent answers, or unsupported question types."""


def _parse_generated_content(content: Any) -> dict[str, Any]:
    if not isinstance(content, str) or not content.strip():
        raise QuestionnaireGenerationError("The configured AI provider returned an empty questionnaire response")
    text = content.strip()
    if text.startswith("```"):
        text = re.sub(r"^```(?:json)?\s*|\s*```$", "", text, flags=re.IGNORECASE)
    try:
        result = json.loads(text)
    except json.JSONDecodeError as exc:
        raise QuestionnaireGenerationError("The configured AI provider returned invalid JSON") from exc
    if not isinstance(result, dict):
        raise QuestionnaireGenerationError("The configured AI provider returned an invalid questionnaire")
    schema = result.get("schema")
    if not isinstance(schema, dict):
        raise QuestionnaireGenerationError("The configured AI provider response did not contain a questionnaire schema")
    title = result.get("title")
    if not isinstance(title, str) or not title.strip():
        raise QuestionnaireGenerationError("The configured AI provider response did not contain a questionnaire title")
    return {"title": title.strip()[:240], "schema": schema}


async def _generate_with_openai_compatible(
    brief: str,
    provider: QuestionnaireAIProvider,
    endpoint: str,
) -> dict[str, Any]:
    headers = {"Content-Type": "application/json"}
    if provider.api_key:
        headers["Authorization"] = f"Bearer {provider.api_key}"
    provider_name = {
        "openai": "OpenAI",
        "groq": "Groq",
        "custom": "Custom OpenAI-compatible provider",
    }.get(provider.provider, "OpenAI-compatible provider")
    try:
        async with httpx.AsyncClient(timeout=30, follow_redirects=False) as client:
            response = await client.post(
                endpoint,
                headers=headers,
                json={
                    "model": provider.model,
                    "temperature": 0.2,
                    **(
                        {"response_format": {"type": "json_object"}}
                        if provider.provider != "custom"
                        else {}
                    ),
                    "messages": [
                        {"role": "system", "content": _GENERATION_INSTRUCTIONS},
                        {"role": "user", "content": brief},
                    ],
                },
            )
            response.raise_for_status()
            content = response.json()["choices"][0]["message"]["content"]
    except httpx.HTTPStatusError as exc:
        raise QuestionnaireGenerationError(
            f"{provider_name} questionnaire generation failed (HTTP {exc.response.status_code})"
        ) from exc
    except (httpx.TimeoutException, httpx.RequestError) as exc:
        raise QuestionnaireGenerationError(
            f"{provider_name} questionnaire generation could not reach the provider"
        ) from exc
    except (KeyError, IndexError, TypeError, json.JSONDecodeError) as exc:
        raise QuestionnaireGenerationError(
            f"{provider_name} returned an invalid questionnaire response"
        ) from exc
    result = _parse_generated_content(content)
    result["provider"] = provider.provider
    return result


async def _generate_with_openai(brief: str, configuration: Settings) -> dict[str, Any]:
    return await _generate_with_openai_compatible(
        brief,
        QuestionnaireAIProvider(
            provider="openai",
            model=configuration.openai_questionnaire_model,
            base_url="",
            api_key=configuration.openai_api_key.strip(),
            key_source="environment",
        ),
        "https://api.openai.com/v1/chat/completions",
    )


async def _generate_with_groq(brief: str, configuration: Settings) -> dict[str, Any]:
    return await _generate_with_openai_compatible(
        brief,
        QuestionnaireAIProvider(
            provider="groq",
            model=configuration.groq_questionnaire_model,
            base_url="",
            api_key=configuration.groq_api_key.strip(),
            key_source="environment",
        ),
        "https://api.groq.com/openai/v1/chat/completions",
    )


async def _generate_with_custom(
    brief: str,
    provider: QuestionnaireAIProvider,
) -> dict[str, Any]:
    endpoint = provider.base_url.rstrip("/")
    if not endpoint.endswith("/chat/completions"):
        endpoint += "/chat/completions"
    return await _generate_with_openai_compatible(brief, provider, endpoint)


async def _generate_with_gemini_provider(
    brief: str,
    provider: QuestionnaireAIProvider,
) -> dict[str, Any]:
    headers = {"x-goog-api-key": provider.api_key}
    try:
        async with httpx.AsyncClient(timeout=30, follow_redirects=False) as client:
            response = await client.post(
                f"https://generativelanguage.googleapis.com/v1beta/models/{quote(provider.model, safe='-_.')}:generateContent",
                headers=headers,
                json={
                    "systemInstruction": {"parts": [{"text": _GENERATION_INSTRUCTIONS}]},
                    "contents": [{"parts": [{"text": brief}]}],
                    "generationConfig": {"temperature": 0.2, "responseMimeType": "application/json"},
                },
            )
            response.raise_for_status()
            content = response.json()["candidates"][0]["content"]["parts"][0]["text"]
    except httpx.HTTPStatusError as exc:
        raise QuestionnaireGenerationError(
            f"Gemini questionnaire generation failed (HTTP {exc.response.status_code})"
        ) from exc
    except (httpx.TimeoutException, httpx.RequestError) as exc:
        raise QuestionnaireGenerationError("Gemini questionnaire generation could not reach the provider") from exc
    except (KeyError, IndexError, TypeError, json.JSONDecodeError) as exc:
        raise QuestionnaireGenerationError("Gemini returned an invalid questionnaire response") from exc
    result = _parse_generated_content(content)
    result["provider"] = "gemini"
    return result


async def _generate_with_gemini(brief: str, configuration: Settings) -> dict[str, Any]:
    return await _generate_with_gemini_provider(
        brief,
        QuestionnaireAIProvider(
            provider="gemini",
            model=configuration.gemini_questionnaire_model,
            base_url="",
            api_key=configuration.gemini_api_key.strip(),
            key_source="environment",
        ),
    )


async def generate_questionnaire_from_brief(
    brief: str,
    configuration: Settings,
    selected_provider: QuestionnaireAIProvider | None = None,
) -> dict[str, Any]:
    if selected_provider is None:
        if configuration.openai_api_key.strip():
            selected_provider = QuestionnaireAIProvider(
                "openai",
                configuration.openai_questionnaire_model,
                "",
                configuration.openai_api_key.strip(),
                "environment",
            )
        elif configuration.gemini_api_key.strip():
            selected_provider = QuestionnaireAIProvider(
                "gemini",
                configuration.gemini_questionnaire_model,
                "",
                configuration.gemini_api_key.strip(),
                "environment",
            )
        elif configuration.groq_api_key.strip():
            selected_provider = QuestionnaireAIProvider(
                "groq",
                configuration.groq_questionnaire_model,
                "",
                configuration.groq_api_key.strip(),
                "environment",
            )
        else:
            selected_provider = QuestionnaireAIProvider("local", "", "", "", "")

    if selected_provider.provider == "local" or (
        selected_provider.provider != "custom" and not selected_provider.api_key
    ):
        result = generate_local_questionnaire(brief)
    elif selected_provider.provider == "openai":
        result = await _generate_with_openai_compatible(
            brief,
            selected_provider,
            "https://api.openai.com/v1/chat/completions",
        )
    elif selected_provider.provider == "gemini":
        result = await _generate_with_gemini_provider(brief, selected_provider)
    elif selected_provider.provider == "groq":
        result = await _generate_with_openai_compatible(
            brief,
            selected_provider,
            "https://api.groq.com/openai/v1/chat/completions",
        )
    elif selected_provider.provider == "custom":
        result = await _generate_with_custom(brief, selected_provider)
    else:
        raise QuestionnaireGenerationError("The selected questionnaire AI provider is unsupported")

    if selected_provider.provider not in {"local"} and result.get("provider") != "local":
        result["provider"] = selected_provider.provider
    diagnostics = validate_questionnaire_schema(result["schema"])
    if not diagnostics["valid"]:
        raise QuestionnaireGenerationError(
            "Generated questionnaire did not pass schema validation: "
            + "; ".join(issue["message"] for issue in diagnostics["errors"][:5])
        )
    result["warnings"] = diagnostics["warnings"]
    return result


async def test_questionnaire_ai_provider_connection(
    selected_provider: QuestionnaireAIProvider,
) -> None:
    if selected_provider.provider == "local":
        diagnostics = validate_questionnaire_schema(
            generate_local_questionnaire("Create a short sample questionnaire")["schema"]
        )
        if not diagnostics["valid"]:
            raise QuestionnaireGenerationError("The built-in questionnaire generator is unavailable")
        return

    if selected_provider.provider != "custom" and not selected_provider.api_key:
        raise QuestionnaireProviderNotConfigured(
            "No API key is configured for this provider; save a workspace key or configure its environment default"
        )

    headers = {"Content-Type": "application/json"}
    if selected_provider.api_key:
        headers["Authorization"] = f"Bearer {selected_provider.api_key}"
    try:
        async with httpx.AsyncClient(timeout=15, follow_redirects=False) as client:
            if selected_provider.provider == "gemini":
                response = await client.post(
                    f"https://generativelanguage.googleapis.com/v1beta/models/{quote(selected_provider.model, safe='-_.')}:generateContent",
                    headers={"x-goog-api-key": selected_provider.api_key},
                    json={
                        "contents": [{"parts": [{"text": "Reply with OK."}]}],
                        "generationConfig": {"maxOutputTokens": 1},
                    },
                )
                response.raise_for_status()
                payload = response.json()
                if not isinstance(payload, dict) or not isinstance(payload.get("candidates"), list) or not payload["candidates"]:
                    raise QuestionnaireGenerationError("Gemini returned no test response")
                return

            endpoint = (
                "https://api.openai.com/v1/chat/completions"
                if selected_provider.provider == "openai"
                else "https://api.groq.com/openai/v1/chat/completions"
                if selected_provider.provider == "groq"
                else selected_provider.base_url.rstrip("/")
            )
            if selected_provider.provider == "custom" and not endpoint.endswith("/chat/completions"):
                endpoint += "/chat/completions"
            response = await client.post(
                endpoint,
                headers=headers,
                json={
                    "model": selected_provider.model,
                    "messages": [{"role": "user", "content": "Reply with OK."}],
                    "max_tokens": 1,
                    "temperature": 0,
                },
            )
            response.raise_for_status()
            payload = response.json()
            if not isinstance(payload, dict) or not isinstance(payload.get("choices"), list) or not payload["choices"]:
                raise QuestionnaireGenerationError("The provider returned no test response")
    except httpx.HTTPStatusError as exc:
        raise QuestionnaireGenerationError(
            f"AI provider connection failed (HTTP {exc.response.status_code})"
        ) from exc
    except (httpx.TimeoutException, httpx.RequestError) as exc:
        raise QuestionnaireGenerationError("AI provider connection could not be established") from exc
    except (KeyError, TypeError, json.JSONDecodeError) as exc:
        raise QuestionnaireGenerationError("AI provider returned an invalid test response") from exc
