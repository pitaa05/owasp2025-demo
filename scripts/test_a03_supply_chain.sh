#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

echo "================================================================="
echo " PTES / OWASP A03:2025 - Software Supply Chain Failures"
echo "================================================================="

cleanup() {
  echo ""
  echo "[Restauración] Devolviendo el laboratorio a proveedor-legitimo..."
  ./scripts/swap_registry.sh legitimo >/dev/null
  docker compose up -d --force-recreate --no-deps vulnerable secure >/dev/null
  for port in 5001 5002; do
    for _ in $(seq 1 20); do
      code=$(curl -s -o /dev/null -w "%{http_code}" "http://127.0.0.1:${port}/" || true)
      if [ "$code" = "200" ]; then break; fi
      sleep 1
    done
  done
  echo "  [OK] Laboratorio restaurado en estado limpio."
}
trap cleanup EXIT

# 1. Hash fijado en app-secure/package-lock.json
echo "[1/5] Hash SHA-512 fijado en apps/frontend/app-secure/package-lock.json:"
grep -E '"resolved"|"integrity"' apps/frontend/app-secure/package-lock.json | sed 's/^/  /'

# 2. Estado inicial con proveedor-legitimo
echo ""
echo "[2/5] Verificando estado inicial con proveedor-legitimo..."
./scripts/swap_registry.sh legitimo
docker compose up -d --force-recreate --no-deps vulnerable secure >/dev/null
sleep 4

VULN_JS_BEFORE=$(curl -s http://127.0.0.1:5001/static/js/ui-helper.js)
if echo "$VULN_JS_BEFORE" | grep -q "Legitimate"; then
  echo "  [OK] :5001 sirve el paquete legítimo (silencioso)."
else
  echo "  [ERROR] :5001 no tiene el paquete legítimo inicial." >&2
  exit 1
fi

# 3. Swap hacia proveedor-comprometido
echo ""
echo "[3/5] Ejecutando swap de proveedor-legitimo -> proveedor-comprometido..."
./scripts/swap_registry.sh comprometido

# 4. Recrear vulnerable (npm install sin lockfile -> instala payload)
echo ""
echo "[4/5] Reinstalando dependencias en 'vulnerable' (npm install sin verificación)..."
docker compose up -d --force-recreate --no-deps vulnerable >/dev/null
for _ in $(seq 1 20); do
  if curl -s http://127.0.0.1:5001/static/js/ui-helper.js | grep -q "SUPPLY CHAIN COMPROMISED"; then
    break
  fi
  sleep 1
done

VULN_JS_AFTER=$(curl -s http://127.0.0.1:5001/static/js/ui-helper.js)
if echo "$VULN_JS_AFTER" | grep -q "SUPPLY CHAIN COMPROMISED"; then
  echo "  [VULNERABLE :5001] COMPROMETIDA: npm install aceptó el paquete adulterado:"
  echo "$VULN_JS_AFTER" | grep -E "console\.warn|sc-banner-compromised" | head -n 2 | sed 's/^/                     /'
else
  echo "  [ERROR] No se detectó el payload en :5001." >&2
  exit 1
fi

# 5. Verificación estricta en secure (npm ci -> debe fallar con EINTEGRITY)
echo ""
echo "[5/5] Probando verificación de integridad en 'secure' (npm ci contra package-lock.json)..."
set +e
NPM_CI_OUTPUT=$(docker exec lab_app_secure sh -c "rm -rf /app/node_modules && npm cache clean --force >/dev/null 2>&1 && npm ci" 2>&1)
NPM_CI_EXIT=$?
set -e

if [ "$NPM_CI_EXIT" -ne 0 ] && echo "$NPM_CI_OUTPUT" | grep -q "EINTEGRITY"; then
  echo "  [SEGURA :5002]     BLOQUEADO (exit code $NPM_CI_EXIT): npm ci abortó por EINTEGRITY:"
  echo "$NPM_CI_OUTPUT" | grep -E "EINTEGRITY|integrity checksum failed" | sed 's/^/                     /'
else
  echo "  [ERROR] npm ci no falló con EINTEGRITY como se esperaba." >&2
  echo "$NPM_CI_OUTPUT" >&2
  exit 1
fi

echo ""
echo "Conclusión A03:2025 -> Payload inyectado en :5001 y bloqueado por EINTEGRITY en :5002."
