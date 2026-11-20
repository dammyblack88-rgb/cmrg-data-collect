import sys
import unittest
from pathlib import Path
import secrets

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

    def test_production_database_must_be_postgres_with_credentials(self):
        from app.config import validate_production_database

        for value in ("sqlite:///./fieldops.db", "postgresql+psycopg://user@db/fieldops"):
            with self.subTest(database_url=value):
                with self.assertRaises(RuntimeError):
                    validate_production_database(value)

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
        validate_email_settings(Settings(smtp_host="smtp.example.test", smtp_sender="noreply@example.test"))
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


if __name__ == "__main__":
    unittest.main()
