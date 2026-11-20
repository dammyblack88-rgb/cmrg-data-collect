# SMTP and Country Access Operations

## Zoho outgoing email

Configure these values in the API's secret environment, not in frontend code:

```env
SMTP_HOST=smtppro.zoho.com
SMTP_PORT=465
SMTP_SECURE=true
SMTP_AUTH_REQUIRED=true
SMTP_USER=<full CMRG Zoho email address>
SMTP_PASSWORD=<Zoho app-specific password>
SMTP_FROM_NAME=CMRG Data Collect
SMTP_FROM_EMAIL=<verified CMRG sender address>
```

`SMTP_USER` and `SMTP_PASSWORD` are required together when authentication is
enabled. Port 465 uses implicit TLS. The application also supports STARTTLS for
the isolated Mailpit test relay. Existing `SMTP_USERNAME`, `SMTP_SENDER`, and
`SMTP_STARTTLS` configurations remain accepted for compatibility.

Verification, password reset, administrator approval, and assignment-change
messages all use the same configured sender. Recipient domains are not
restricted, so enumerators may use Gmail, Yahoo, or other personal accounts.
Logs record only notification category, transport, and failure type; they do
not include credentials, recipients, subjects, message bodies, or link tokens.

Automated tests mock SMTP and do not send real messages. The isolated Mailpit
overlay is the safe staging sink; it was not started for this change. Real Zoho
delivery remains unverified until CMRG supplies the app-specific password and a
verified sender address.

## Country-based application access

Each workspace starts with the policy **disabled**, mode **allow**, and
`NG` (Nigeria) selected. An administrator may save an allow-list or deny-list
and enable enforcement from Admin settings. Enabling requires a trusted proxy,
a valid country header on the current request, and a policy that continues to
allow the administrator's verified current country.

Configure `TRUSTED_PROXY_IPS` with the exact immediate proxy address or
dedicated proxy-only CIDR. `COUNTRY_CODE_HEADER` defaults to `CF-IPCountry`.
The trusted proxy must overwrite that header from its verified geolocation
source; the backend ignores the header when the immediate peer is not trusted.
Never trust a country header supplied directly by a browser or mobile client.
Do not use unrestricted proxy ranges such as `0.0.0.0/0` or `::/0`.

IP location is an imperfect signal because of VPNs, travel, and mobile
networks. Administrators can grant a verified account a temporary exception
for up to 30 days, with a reason; the exception is logged, expires
automatically, and can be revoked. Confirm the user's identity and legitimate
access need before granting one.

For emergency recovery, an authorized host operator may set
`COUNTRY_ACCESS_EMERGENCY_BYPASS=true` in the protected API environment and
restart the API. This bypasses only the country check; normal authentication
and authorization remain active. Use an administrator account to correct the
policy, then set the variable back to `false` and restart. Bypass use is
recorded in the audit log. Store the change under the normal change-control
process; do not enable it as a deployment default.

The additive migration `0019_country_access_policy` has not been applied to any
existing database. Country restrictions remain disabled unless an authorized
administrator enables them. Interview-level GPS/geofence verification remains
separate and unchanged.
