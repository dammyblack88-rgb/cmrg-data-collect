import logging
import re
import smtplib
import ssl
from email.headerregistry import Address
from email.message import EmailMessage

from .config import Settings, settings, validate_email_settings


logger = logging.getLogger("cmrg.email")


class EmailDeliveryError(RuntimeError):
    pass


def send_email(
    recipient: str,
    subject: str,
    body: str,
    category: str = "system",
    configuration: Settings | None = None,
) -> None:
    config = configuration or settings
    category = category if re.fullmatch(r"[a-z][a-z0-9_]{0,31}", category) else "system"
    try:
        validate_email_settings(config)
    except RuntimeError:
        logger.error("email.delivery.failed category=%s reason=invalid_configuration", category)
        raise

    username = config.resolved_smtp_user
    if config.smtp_auth_required and not (username and config.smtp_password):
        logger.error("email.delivery.failed category=%s reason=authentication_required", category)
        raise RuntimeError("SMTP_USER and SMTP_PASSWORD are required when SMTP_AUTH_REQUIRED is enabled")

    try:
        message = EmailMessage()
        message["From"] = Address(
            display_name=config.resolved_smtp_sender_name,
            addr_spec=config.resolved_smtp_sender_email,
        )
        message["To"] = Address(addr_spec=recipient)
        message["Subject"] = subject
        message.set_content(body)
    except ValueError:
        logger.error("email.delivery.failed category=%s reason=invalid_message", category)
        raise EmailDeliveryError("Email could not be prepared for delivery.") from None

    transport = "ssl" if config.smtp_secure else ("starttls" if config.smtp_starttls else "plain")
    logger.info("email.delivery.started category=%s transport=%s", category, transport)
    try:
        if config.smtp_secure:
            with smtplib.SMTP_SSL(
                config.smtp_host,
                config.smtp_port,
                timeout=15,
                context=ssl.create_default_context(),
            ) as client:
                _send_with_client(client, message, username, config.smtp_password)
        else:
            with smtplib.SMTP(config.smtp_host, config.smtp_port, timeout=15) as client:
                client.ehlo()
                if config.smtp_starttls:
                    client.starttls(context=ssl.create_default_context())
                    client.ehlo()
                _send_with_client(client, message, username, config.smtp_password)
    except (smtplib.SMTPException, OSError):
        logger.error("email.delivery.failed category=%s reason=transport_error", category)
        raise EmailDeliveryError(
            "Email delivery failed. Please retry later or contact a CMRG administrator."
        ) from None
    logger.info("email.delivery.succeeded category=%s", category)


def _send_with_client(
    client: smtplib.SMTP,
    message: EmailMessage,
    username: str,
    password: str,
) -> None:
    if username and password:
        client.login(username, password)
    client.send_message(message)
