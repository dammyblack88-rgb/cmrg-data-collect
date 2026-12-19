import sys
import unittest
from pathlib import Path
import secrets
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))


class ProductionSecretTests(unittest.TestCase):
    def test_long_random_secret_is_accepted(self):
        from app.config import validate_production_secret

        self.assertIsNone(validate_production_secret(secrets.token_urlsafe(32)))

    def test_short_and_published_placeholders_are_rejected(self):
        from app.config import validate_production_secret

        invalid_secrets = (
            "short-secret",
            "REPLACE_WITH_AT_LEAST_64_RANDOM_CHARACTERS",
            "replace-with-a-long-random-secret",
            "a" * 64,
        )
        for secret in invalid_secrets:
            with self.subTest(secret=secret):
                with self.assertRaises(RuntimeError):
                    validate_production_secret(secret)

    def test_backup_key_requires_random_looking_32_byte_value(self):
        import base64
        from app.backup_crypto import decode_backup_key

        valid_key = base64.urlsafe_b64encode(secrets.token_bytes(32)).decode("ascii").rstrip("=")
        self.assertEqual(len(decode_backup_key(valid_key)), 32)
        for invalid_key in ("", "not-base64", base64.urlsafe_b64encode(b"\x00" * 32).decode("ascii")):
            with self.subTest(key=invalid_key):
                with self.assertRaises(ValueError):
                    decode_backup_key(invalid_key)

    def test_postgres_settings_encode_passwords_without_url_interpolation(self):
        from app.config import Settings, validate_production_database
        from sqlalchemy.engine import make_url

        password = "p@ss:/%? #word"
        settings = Settings(
            database_url=None,
            database_host="db.internal",
            database_name="fieldops",
            database_user="fieldops",
            database_password=password,
        )
        url = settings.resolved_database_url
        self.assertEqual(make_url(url).password, password)
        validate_production_database(url)

    def test_production_requires_database_url_instead_of_legacy_fields_or_sqlite(self):
        from app.config import Settings

        with patch.dict("os.environ", {"ENVIRONMENT": "production"}, clear=False):
            for configuration in (
                Settings(database_url=None),
                Settings(
                    database_url=None,
                    database_host="db.example.test",
                    database_name="fieldops",
                    database_user="fieldops",
                    database_password="synthetic-test-password",
                ),
            ):
                with self.subTest(database_host=configuration.database_host):
                    with self.assertRaisesRegex(RuntimeError, "Production requires DATABASE_URL"):
                        configuration.resolved_database_url

    def test_standard_managed_postgres_url_uses_psycopg_and_preserves_tls(self):
        from app.config import Settings, validate_production_database
        from sqlalchemy.engine import make_url

        configuration = Settings(
            database_url=(
                "postgresql://fieldops:p%40ss%2Fword@db.example.test:5432/fieldops"
                "?sslmode=require"
            )
        )
        url = make_url(configuration.resolved_database_url)

        self.assertEqual(url.drivername, "postgresql+psycopg")
        self.assertEqual(url.password, "p@ss/word")
        self.assertEqual(url.query["sslmode"], "require")
        validate_production_database(url)

    def test_production_database_must_be_postgres_with_credentials(self):
        from app.config import validate_production_database

        for value in (
            "sqlite:///./fieldops.db",
            "postgresql+psycopg://user@db/fieldops",
            "postgresql+psycopg2://user:password@db/fieldops",
        ):
            with self.subTest(database_url=value):
                with self.assertRaises(RuntimeError):
                    validate_production_database(value)

    def test_external_production_database_can_require_tls(self):
        from app.config import validate_production_database

        validate_production_database(
            "postgresql+psycopg://user:password@db.example.test/fieldops?sslmode=require",
            require_tls=True,
        )
        for mode in ("", "disable", "prefer", "allow"):
            query = f"?sslmode={mode}" if mode else ""
            with self.subTest(sslmode=mode):
                with self.assertRaisesRegex(RuntimeError, "must require TLS"):
                    validate_production_database(
                        f"postgresql+psycopg://user:password@db.example.test/fieldops{query}",
                        require_tls=True,
                    )

    def test_custom_sms_webhooks_must_use_https_without_embedded_credentials(self):
        from app.config import Settings, validate_email_settings, validate_odk_central_url, validate_public_app_url, validate_sms_webhook_url

        validate_sms_webhook_url("")
        validate_sms_webhook_url("https://sms.example.test/deliver")
        for value in (
            "http://sms.example.test/deliver",
            "https:///missing-host",
            "https://user:password@sms.example.test/deliver",
        ):
            with self.subTest(url=value):
                with self.assertRaises(RuntimeError):
                    validate_sms_webhook_url(value)
        validate_public_app_url("https://collect.example.test")
        with self.assertRaises(RuntimeError):
            validate_public_app_url("http://collect.example.test")
        validate_email_settings(Settings(
            smtp_host="smtp.example.test",
            smtp_sender="noreply@example.test",
            smtp_auth_required=False,
        ))
        with self.assertRaises(RuntimeError):
            validate_email_settings(Settings())
        validate_odk_central_url("")
        validate_odk_central_url("https://odk.example.test")
        for value in (
            "http://odk.example.test",
            "https://user:password@odk.example.test",
            "https://odk.example.test/v1?debug=true",
        ):
            with self.subTest(odk_url=value):
                with self.assertRaises(RuntimeError):
                    validate_odk_central_url(value)

    def test_zoho_smtp_configuration_requires_auth_and_supports_implicit_ssl(self):
        from app.config import Settings, validate_email_settings

        configuration = Settings(
            smtp_host="smtppro.zoho.com",
            smtp_port=465,
            smtp_secure=True,
            smtp_starttls=False,
            smtp_user="mailer@example.test",
            smtp_password="app-specific-test-secret",
            smtp_from_name="CMRG Data Collect",
            smtp_from_email="no-reply@example.test",
            smtp_auth_required=True,
        )
        self.assertIsNone(validate_email_settings(configuration))

        configuration.smtp_password = ""
        with self.assertRaisesRegex(RuntimeError, "SMTP_USER and SMTP_PASSWORD"):
            validate_email_settings(configuration)

        configuration.smtp_secure = False
        configuration.smtp_password = "app-specific-test-secret"
        configuration.smtp_auth_required = True
        with self.assertRaisesRegex(RuntimeError, "SMTP_SECURE=true"):
            validate_email_settings(configuration)
        configuration.smtp_secure = True
        configuration.smtp_auth_required = False
        with self.assertRaisesRegex(RuntimeError, "SMTP_AUTH_REQUIRED=true"):
            validate_email_settings(configuration)

    def test_legacy_sender_identity_remains_supported(self):
        from app.config import Settings, validate_email_settings

        configuration = Settings(
            smtp_host="mailpit",
            smtp_sender="CMRG Staging <no-reply@example.test>",
            smtp_auth_required=False,
        )
        validate_email_settings(configuration)
        self.assertEqual(configuration.resolved_smtp_sender_name, "CMRG Staging")
        self.assertEqual(configuration.resolved_smtp_sender_email, "no-reply@example.test")


if __name__ == "__main__":
    unittest.main()
