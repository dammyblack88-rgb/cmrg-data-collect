# CMRG Low-Maintenance Production Plan

## Planning target

CMRG can target a planning budget of **USD 80-$100/month** for a first managed
VPS-style deployment, excluding staff, field devices, paid data collection
costs and mobile-store fees. This is a budget target, not a provider quote.

The deployment should use:

1. one VPS or managed container host;
2. one API process;
3. one web frontend process;
4. managed or self-hosted PostgreSQL;
5. Caddy or a managed TLS reverse proxy;
6. persistent volume for media;
7. daily database/media backups to an independent location;
8. uptime monitoring and disk/database alerts.

## Capacity assumptions

The target supports daily CMRG operations and 10,000 logical projects after
PostgreSQL/index/load testing. It does not promise unlimited submissions or
unlimited media. Actual concurrency, webSocket count and media volume determine
capacity. One API replica should remain while the current media storage is local
filesystem storage.

Recommended initial resources:

- 2-4 vCPU;
- 4-8 GB RAM;
- 50 GB fast SSD for media and database headroom;
- 100 Mbps or better network;
- daily backups with 30-day retention.

At sustained growth, add object storage, horizontal API processes and a managed
PostgreSQL tier. Do not scale the current local-media volume across replicas.

## Operations

- use staging for every schema or security change;
- deploy through CI and tagged releases;
- automatically collect migrations and application health;
- alert on disk >75%, DB backup >24 hours old, API 5xx or certificate expiry;
- rotate secrets on a documented schedule;
- restore the database and media in a rehearsed isolated environment;
- keep a named CMRG owner for operations and a named finance approver.
