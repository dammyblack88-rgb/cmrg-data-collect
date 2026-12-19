import {
  defineRailway,
  github,
  postgres,
  preserve,
  project,
  service,
  volume,
} from "railway/iac";

export default defineRailway((context) => {
  const production = context.environment === "production";
  const staging = context.environment === "staging";
  const sourceBranch = staging ? "copilot/railway-staging-prep" : "master";
  if (!production && !staging) {
    throw new Error(`Unsupported Railway environment: ${context.environment}`);
  }
  if (production && context.command === "apply") {
    throw new Error("Production provisioning is blocked pending separate CMRG approval");
  }

  const database = postgres("postgres", { region: "europe-west4" });
  const apiData = volume("api-data", {
    region: "europe-west4",
    sizeMB: production ? 50_000 : 500,
  });

  const mailpit = staging
    ? service("mailpit", {
        source: github("dammyblack88-rgb/cmrg-data-collect", {
          branch: sourceBranch,
          rootDirectory: "/fieldops_platform",
        }),
        build: {
          builder: "DOCKERFILE",
          dockerfilePath: "deploy/mailpit.Dockerfile",
        },
        replicas: { "europe-west4": 1 },
        env: {
          MP_SMTP_BIND_ADDR: "0.0.0.0:1025",
          MP_UI_BIND_ADDR: "0.0.0.0:8025",
          MP_SMTP_REQUIRE_STARTTLS: "true",
          MP_MAX_MESSAGES: "200",
          MP_MAX_MESSAGE_SIZE: "10",
          MP_DISABLE_VERSION_CHECK: "true",
          MAILPIT_SMTP_TLS_CERT_PEM: preserve(),
          MAILPIT_SMTP_TLS_KEY_PEM: preserve(),
        },
      })
    : undefined;

  const api = service("api", {
    source: github("dammyblack88-rgb/cmrg-data-collect", {
      branch: sourceBranch,
      rootDirectory: "/fieldops_platform/backend",
    }),
    preDeploy: "alembic upgrade head",
    healthcheck: "/api/health",
    healthcheckTimeout: 120,
    replicas: { "europe-west4": 1 },
    volumeMounts: {
      "/data": apiData,
    },
    start: staging
      ? `sh -c 'umask 077; printf "%s\\n" "$MAILPIT_SMTP_TLS_CERT_PEM" > /tmp/mailpit-ca.crt; export SSL_CERT_FILE=/tmp/mailpit-ca.crt; exec uvicorn app.main:app --host 0.0.0.0 --port 8000 --no-proxy-headers --no-server-header --no-date-header'`
      : undefined,
    env: {
      ENVIRONMENT: "production",
      DEBUG: "false",
      PORT: "8000",
      DATABASE_URL: database.env.DATABASE_URL,
      MIGRATION_DATABASE_URL: database.env.DATABASE_URL,
      DATA_DIR: "/data",
      UPLOAD_DIR: "/data/media",
      BACKUP_DIR: "/data/backups",
      DATABASE_POOL_SIZE: "5",
      DATABASE_MAX_OVERFLOW: "5",
      DATABASE_POOL_TIMEOUT_SECONDS: "30",
      ALLOW_PUBLIC_WORKSPACE_REGISTRATION: "false",
      COUNTRY_CODE_HEADER: "CF-IPCountry",
      COUNTRY_ACCESS_EMERGENCY_BYPASS: "false",
      SECRET_KEY: preserve(),
      SESSION_SECRET: preserve(),
      BACKUP_ENCRYPTION_KEY: preserve(),
      OWNER_EMAIL: preserve(),
      PUBLIC_APP_URL: preserve(),
      REGISTRATION_ADMIN_EMAIL: preserve(),
      CORS_ORIGINS: preserve(),
      ...(staging && mailpit
        ? {
            SMTP_HOST: mailpit.env.RAILWAY_PRIVATE_DOMAIN,
            SMTP_PORT: "1025",
            SMTP_SECURE: "false",
            SMTP_USER: "",
            SMTP_PASSWORD: "",
            SMTP_FROM_NAME: "CMRG Data Collect Staging",
            SMTP_FROM_EMAIL: "no-reply@staging.example.invalid",
            SMTP_AUTH_REQUIRED: "false",
            SMTP_STARTTLS: "true",
            MAILPIT_SMTP_TLS_CERT_PEM: mailpit.env.MAILPIT_SMTP_TLS_CERT_PEM,
          }
        : {
            SMTP_HOST: preserve(),
            SMTP_PORT: preserve(),
            SMTP_SECURE: preserve(),
            SMTP_USER: preserve(),
            SMTP_PASSWORD: preserve(),
            SMTP_FROM_NAME: preserve(),
            SMTP_FROM_EMAIL: preserve(),
            SMTP_AUTH_REQUIRED: preserve(),
            SMTP_STARTTLS: preserve(),
          }),
      BOOTSTRAP_ADMIN_TOKEN: preserve(),
    },
  });

  const web = service("web", {
    source: github("dammyblack88-rgb/cmrg-data-collect", {
      branch: sourceBranch,
      rootDirectory: "/fieldops_platform/frontend",
    }),
    healthcheck: "/",
    healthcheckTimeout: 60,
    replicas: { "europe-west4": production ? 2 : 1 },
    env: {
      API_HOST: api.env.RAILWAY_PRIVATE_DOMAIN,
    },
  });

  return project("CMRG Data Collect", {
    resources: [database, apiData, ...(mailpit ? [mailpit] : []), api, web],
  });
});
