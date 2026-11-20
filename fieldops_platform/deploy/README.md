# Ubuntu deployment

Point the intended DNS name at the Hostinger VPS and allow inbound TCP ports
22, 80, and 443 in both the Hostinger firewall and Ubuntu UFW. From a trusted
computer, run this single command to clone the repository, install Docker,
generate the PostgreSQL password, build the services, run migrations, and
start the HTTPS site:

```sh
git clone --branch master https://github.com/dammyblack88-rgb/cmrg-data-collect.git /opt/cmrg-data-collect && cd /opt/cmrg-data-collect && sudo env PUBLIC_HOSTNAME=field.cmrgltd.com bash ./fieldops_platform/deploy/install_ubuntu.sh
```

Replace `field.cmrgltd.com` with the DNS name configured for the server. The
installer creates a mode-0600 `fieldops_platform/.env` with a random database
password; backend JWT, session, and backup secrets are generated into the
persistent `/data` volume. Do not copy either file into source control.

Caddy obtains and renews HTTPS certificates automatically. Docker Compose keeps
PostgreSQL private to its internal network and persists media, backups, and
runtime secrets in the `cmrg_data` volume. The first owner signup is
first-come-first-served: restrict access at the DNS/Zero Trust edge until the
designated owner has registered and verified the account. The installer uses
SSH port 22; adjust its UFW rules before running if this VPS uses a different
SSH port.

Useful operations, run on the VPS:

```sh
cd /opt/cmrg-data-collect/fieldops_platform
sudo docker compose --env-file .env ps
sudo docker compose --env-file .env logs -f api
sudo ./deploy/migrate_cmrg.sh
```

For migration or recovery, use `deploy/migrate_cmrg.sh` and
`deploy/restore_cmrg.sh` only with a verified backup and the same persistent
secret volume. Back up respondent media and `/data/.secrets.json` through
CMRG-approved encrypted storage; losing the secret file can make encrypted
backups unrecoverable.
