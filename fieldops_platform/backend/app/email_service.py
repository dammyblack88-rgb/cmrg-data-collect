import smtplib
import ssl
from email.message import EmailMessage

from .config import settings


def send_email(recipient: str, subject: str, body: str) -> None:
    if not settings.smtp_host or not settings.smtp_sender:
        raise RuntimeError("Email delivery is not configured; SMTP_HOST and SMTP_SENDER are required")
    if not settings.smtp_starttls:
        raise RuntimeError("Email delivery requires STARTTLS")
    if bool(settings.smtp_username) != bool(settings.smtp_password):
        raise RuntimeError("SMTP_USERNAME and SMTP_PASSWORD must be configured together")

    message = EmailMessage()
    message["From"] = settings.smtp_sender
    message["To"] = recipient
    message["Subject"] = subject
    message.set_content(body)

    with smtplib.SMTP(settings.smtp_host, settings.smtp_port, timeout=15) as client:
        client.ehlo()
        client.starttls(context=ssl.create_default_context())
        client.ehlo()
        if settings.smtp_username:
            client.login(settings.smtp_username, settings.smtp_password)
        client.send_message(message)
