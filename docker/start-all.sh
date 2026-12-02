#!/bin/bash
# Entrypoint for the all-in-one image (root Dockerfile).
# - Backend runs on 127.0.0.1:8000 (not exposed) in a restart loop, so a crash or
#   a missing LLM key takes down only the AI chat, never the website.
# - Frontend is the main process on $PORT; if it exits, the container exits and
#   the platform restarts it.
set -u

(
  cd /app/backend || exit 1
  while true; do
    uvicorn app.main:app --host 127.0.0.1 --port 8000
    echo "[start-all] backend exited with code $?; restarting in 10s" >&2
    sleep 10
  done
) &

cd /app/frontend || exit 1
exec node server.js
