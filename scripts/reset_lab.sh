#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

echo "================================================================="
echo " Reset completo del laboratorio OWASP Top 10:2025 (TiendaLab)"
echo "================================================================="

echo "[1/3] Deteniendo contenedores y eliminando volúmenes..."
docker compose --profile comprometido down -v --remove-orphans

echo "[2/3] Reconstruyendo e iniciando servicios base (db, proveedor-legitimo, vulnerable, secure)..."
docker compose up -d --build

echo "[3/3] Esperando a que las aplicaciones web respondan en 127.0.0.1:5001 y 127.0.0.1:5002..."
for port in 5001 5002; do
  for _ in $(seq 1 30); do
    code=$(curl -s -o /dev/null -w "%{http_code}" "http://127.0.0.1:${port}/" || true)
    if [ "$code" = "200" ]; then
      echo "  [OK] http://127.0.0.1:${port}/ -> HTTP 200"
      break
    fi
    sleep 2
  done
done

docker compose ps
echo "Laboratorio reiniciado en estado limpio."
