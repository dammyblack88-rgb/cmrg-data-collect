import sys
import unittest
from pathlib import Path
from unittest.mock import MagicMock, patch
import smtplib

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.config import Settings
from app.email_service import EmailDeliveryError, send_email


class EmailServiceTests(unittest.TestCase):
    def secure_config(self):
        return Settings(
            smtp_host="smtppro.zoho.com",
            smtp_port=465,
            smtp_secure=True,
            smtp_user="mailer@example.test",
            smtp_password="test-app-password",
            smtp_auth_required=True,
            smtp_from_name="CMRG Data Collect",
            smtp_from_email="no-reply@example.test",
        )

    @patch("app.email_service.smtplib.SMTP_SSL")
    def test_zoho_uses_implicit_ssl_auth_and_configured_from_identity(self, smtp_ssl):
        client = smtp_ssl.return_value.__enter__.return_value

        send_email(
            "enumerator@gmail.test",
            "New assignment",
            "Sign in to review your assignment.",
            category="assignment",
            configuration=self.secure_config(),
        )

        smtp_ssl.assert_called_once()
        self.assertEqual(smtp_ssl.call_args.args, ("smtppro.zoho.com", 465))
        client.login.assert_called_once_with("mailer@example.test", "test-app-password")
        message = client.send_message.call_args.args[0]
        self.assertEqual(message["From"], "CMRG Data Collect <no-reply@example.test>")
        self.assertEqual(message["To"], "enumerator@gmail.test")

    @patch("app.email_service.smtplib.SMTP")
    def test_mailpit_starttls_without_authentication_remains_supported(self, smtp):
        client = smtp.return_value.__enter__.return_value
        configuration = Settings(
            smtp_host="mailpit",
            smtp_port=1025,
            smtp_starttls=True,
            smtp_auth_required=False,
            smtp_from_email="no-reply@example.test",
        )

        send_email(
            "enumerator@yahoo.test",
            "Verification",
            "Synthetic test message",
            category="verification",
            configuration=configuration,
        )

        client.starttls.assert_called_once()
        client.login.assert_not_called()
        client.send_message.assert_called_once()

    @patch("app.email_service.smtplib.SMTP_SSL")
    def test_authentication_failure_is_sanitized_in_logs_and_exception(self, smtp_ssl):
        client = smtp_ssl.return_value.__enter__.return_value
        client.login.side_effect = smtplib.SMTPAuthenticationError(
            535, b"test-app-password rejected for sensitive-recipient@example.test"
        )

        with self.assertLogs("cmrg.email", level="ERROR") as captured:
            with self.assertRaises(EmailDeliveryError) as raised:
                send_email(
                    "sensitive-recipient@example.test",
                    "Private subject",
                    "Private body",
                    configuration=self.secure_config(),
                )

        output = "\n".join(captured.output) + str(raised.exception)
        for secret in (
            "test-app-password",
            "sensitive-recipient@example.test",
            "Private subject",
            "Private body",
        ):
            self.assertNotIn(secret, output)

    def test_authentication_is_required_for_zoho_configuration(self):
        configuration = self.secure_config()
        configuration.smtp_user = ""
        configuration.smtp_password = ""

        with self.assertRaises(RuntimeError):
            send_email(
                "enumerator@example.test",
                "Assignment",
                "Sign in.",
                configuration=configuration,
            )

    def test_failed_connection_is_reported_without_provider_error_details(self):
        configuration = self.secure_config()
        with patch(
            "app.email_service.smtplib.SMTP_SSL",
            side_effect=OSError("test-app-password leaked by test provider"),
        ):
            with self.assertLogs("cmrg.email", level="ERROR") as captured:
                with self.assertRaises(EmailDeliveryError) as raised:
                    send_email(
                        "enumerator@example.test",
                        "Assignment",
                        "Private body",
                        configuration=configuration,
                    )

        self.assertNotIn("test-app-password", "\n".join(captured.output))
        self.assertNotIn("test-app-password", str(raised.exception))


if __name__ == "__main__":
    unittest.main()
