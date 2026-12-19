#!/bin/sh
set -eu

: "${MAILPIT_SMTP_TLS_CERT_PEM:?Set the staging Mailpit TLS certificate}"
: "${MAILPIT_SMTP_TLS_KEY_PEM:?Set the staging Mailpit TLS private key}"

umask 077
printf '%s\n' "$MAILPIT_SMTP_TLS_CERT_PEM" > /tmp/mailpit-server.crt
printf '%s\n' "$MAILPIT_SMTP_TLS_KEY_PEM" > /tmp/mailpit-server.key
unset MAILPIT_SMTP_TLS_CERT_PEM MAILPIT_SMTP_TLS_KEY_PEM

exec /mailpit \
  --smtp-tls-cert /tmp/mailpit-server.crt \
  --smtp-tls-key /tmp/mailpit-server.key \
  --smtp-require-starttls
