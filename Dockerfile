# All-in-one image: Next.js frontend + FastAPI/LangGraph backend in one container,
# serving a single public port. The browser only talks to the frontend; Next
# proxies /backend/* to the backend on 127.0.0.1:8000 inside the container.
#
#   docker build -t teamfinder \
#     --build-arg NEXT_PUBLIC_SUPABASE_URL=... \
#     --build-arg NEXT_PUBLIC_SUPABASE_ANON_KEY=... \
#     --build-arg NEXT_PUBLIC_APP_URL=https://your-domain .
#   docker run -p 7860:7860 --env-file .env teamfinder
#
# Runtime secrets (DATABASE_URL, SUPABASE_JWT_SECRET, SUPABASE_SERVICE_ROLE_KEY,
# LLM keys) come from the environment, never from build args.
# For separate containers use docker-compose.yml (docker/frontend|backend.Dockerfile).

# ---------- frontend build ----------
FROM node:22-bookworm-slim AS frontend-build
WORKDIR /src
COPY frontend/package.json frontend/package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY frontend/ ./

# Public values only: they end up in the browser bundle.
ARG NEXT_PUBLIC_SUPABASE_URL
ARG NEXT_PUBLIC_SUPABASE_ANON_KEY
ARG NEXT_PUBLIC_APP_URL
ENV NEXT_PUBLIC_SUPABASE_URL=$NEXT_PUBLIC_SUPABASE_URL \
    NEXT_PUBLIC_SUPABASE_ANON_KEY=$NEXT_PUBLIC_SUPABASE_ANON_KEY \
    NEXT_PUBLIC_APP_URL=$NEXT_PUBLIC_APP_URL \
    NEXT_PUBLIC_BACKEND_URL=/backend \
    BACKEND_INTERNAL_URL=http://127.0.0.1:8000 \
    NEXT_OUTPUT_STANDALONE=1 \
    NEXT_TELEMETRY_DISABLED=1
RUN npm run build

# ---------- runtime ----------
# Debian bookworm ships Python 3.11, matching the backend's target version.
FROM node:22-bookworm-slim
RUN apt-get update \
    && apt-get install -y --no-install-recommends python3 python3-venv ca-certificates \
    && rm -rf /var/lib/apt/lists/*

ENV PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1 PIP_NO_CACHE_DIR=1 \
    VIRTUAL_ENV=/opt/venv PATH=/opt/venv/bin:$PATH
RUN python3 -m venv /opt/venv
COPY backend/requirements.txt /tmp/requirements.txt
RUN pip install --upgrade pip && pip install -r /tmp/requirements.txt

WORKDIR /app
# UID 1000 is the existing "node" user (also what Hugging Face Spaces expects).
COPY --chown=node:node backend/ ./backend/
COPY --from=frontend-build --chown=node:node /src/.next/standalone ./frontend/
COPY --from=frontend-build --chown=node:node /src/.next/static ./frontend/.next/static
COPY --from=frontend-build --chown=node:node /src/public ./frontend/public
COPY --chown=node:node docker/start-all.sh ./start-all.sh
RUN chmod +x ./start-all.sh
USER node

ENV NODE_ENV=production NEXT_TELEMETRY_DISABLED=1 PORT=7860 HOSTNAME=0.0.0.0
EXPOSE 7860
CMD ["./start-all.sh"]
