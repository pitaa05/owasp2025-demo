#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

TARGET="${1:-}"
if [ -z "$TARGET" ] || { [ "$TARGET" != "legitimo" ] && [ "$TARGET" != "comprometido" ]; }; then
  echo "Uso: $0 <legitimo|comprometido>"
  echo "  legitimo     -> Activa proveedor-legitimo bajo el alias 'registro'"
  echo "  comprometido -> Activa proveedor-comprometido bajo el alias 'registro'"
  exit 1
fi

wait_healthy() {
  local container="$1"
  for _ in $(seq 1 25); do
    local status
    status=$(docker inspect -f '{{.State.Health.Status}}' "$container" 2>/dev/null || echo "starting")
    if [ "$status" = "healthy" ]; then
      echo "  [OK] $container está healthy bajo el alias 'registro'"
      return 0
    fi
    sleep 1
  done
  echo "  [ERROR] Timeout esperando healthcheck de $container" >&2
  return 1
}

if [ "$TARGET" = "comprometido" ]; then
  echo "[Swap] Deteniendo proveedor-legitimo..."
  docker compose stop proveedor-legitimo >/dev/null 2>&1 || true
  docker compose rm -f proveedor-legitimo >/dev/null 2>&1 || true

  echo "[Swap] Levantando proveedor-comprometido bajo el alias 'registro'..."
  docker compose --profile comprometido up -d --build proveedor-comprometido
  wait_healthy "lab_proveedor_comprometido"
else
  echo "[Swap] Deteniendo proveedor-comprometido..."
  docker compose --profile comprometido stop proveedor-comprometido >/dev/null 2>&1 || true
  docker compose --profile comprometido rm -f proveedor-comprometido >/dev/null 2>&1 || true

  echo "[Swap] Levantando proveedor-legitimo bajo el alias 'registro'..."
  docker compose up -d --build proveedor-legitimo
  wait_healthy "lab_proveedor_legitimo"
fi
