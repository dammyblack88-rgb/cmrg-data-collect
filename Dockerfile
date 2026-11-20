FROM node:22-alpine AS frontend-build
WORKDIR /workspace/frontend
COPY fieldops_platform/frontend/package*.json ./
RUN npm ci --no-audit --no-fund
COPY fieldops_platform/frontend/ ./
RUN npm run build

FROM python:3.12-slim
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    ENVIRONMENT=production \
    DATA_DIR=/data
RUN apt-get update \
    && apt-get install -y --no-install-recommends postgresql-client \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /srv
COPY fieldops_platform/backend/requirements.txt ./requirements.txt
RUN pip install --no-cache-dir -r requirements.txt
COPY fieldops_platform/backend/app ./app
COPY fieldops_platform/backend/alembic ./alembic
COPY fieldops_platform/backend/alembic.ini ./alembic.ini
COPY --from=frontend-build /workspace/frontend/dist ./app/static
RUN mkdir -p /data/media /data/backups /data/releases
EXPOSE 8000
CMD ["sh", "-c", "uvicorn app.main:app --host 0.0.0.0 --port ${PORT:-8000} --no-proxy-headers"]
