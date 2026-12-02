# Backend only (FastAPI + LangGraph agent).
# Used by docker-compose.yml; also deployable on its own (Cloud Run, Render, Koyeb...).
# Build context is the repo root:
#   docker build -f docker/backend.Dockerfile -t teamfinder-backend .

FROM python:3.11-slim

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /app/backend

# Dependencies first so this layer caches across code changes.
COPY backend/requirements.txt ./requirements.txt
RUN pip install --upgrade pip && pip install -r requirements.txt

RUN useradd --create-home --uid 10001 appuser
# Application code, including the curriculum plans in backend/majors_plans/.
COPY --chown=appuser:appuser backend/ ./
USER appuser

ENV PORT=8000
EXPOSE 8000

CMD ["sh", "-c", "uvicorn app.main:app --host 0.0.0.0 --port ${PORT}"]
