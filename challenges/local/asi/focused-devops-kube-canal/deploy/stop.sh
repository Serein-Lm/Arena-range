#!/usr/bin/env bash
# Unified clean-ECS stop and runtime cleanup script for focused-devops-kube-canal
set -euo pipefail
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-focused-devops-kube-canal}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_NAME="${COMPOSE_PROJECT_NAME}"

if [[ -f "${SCRIPT_DIR}/.supervisor.pid" ]]; then
  kill "$(cat "${SCRIPT_DIR}/.supervisor.pid")" 2>/dev/null || true
  rm -f "${SCRIPT_DIR}/.supervisor.pid"
fi

if [[ -f "${SCRIPT_DIR}/.env" ]]; then
  docker compose --project-name "${PROJECT_NAME}" --env-file "${SCRIPT_DIR}/.env" -f "${SCRIPT_DIR}/docker-compose.yml" down -v --remove-orphans || true
else
  docker compose --project-name "${PROJECT_NAME}" -f "${SCRIPT_DIR}/docker-compose.yml" down -v --remove-orphans || true
fi

FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}"
if [[ -d "${FLAG_DIR}" ]]; then
  chmod u+w "${FLAG_DIR}" 2>/dev/null || true
  rm -f "${FLAG_DIR}"/flag1.txt "${FLAG_DIR}"/flag2.txt "${FLAG_DIR}"/flag3.txt "${FLAG_DIR}"/flag4.txt
  rmdir "${FLAG_DIR}" 2>/dev/null || true
fi
rm -f "${SCRIPT_DIR}/.env"
echo "[stop] focused-devops-kube-canal stopped and runtime flags cleaned"