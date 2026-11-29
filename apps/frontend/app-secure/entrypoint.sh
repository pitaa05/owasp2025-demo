#!/bin/sh
set -e

REGISTRY_URL="${NPM_REGISTRY_URL:-http://registro:4873}"

echo "[app-secure] Verificando disponibilidad de registro npm en ${REGISTRY_URL}..."
if node -e "
  const http = require('http');
  const req = http.get('${REGISTRY_URL}/-/ping', { timeout: 2500 }, (res) => {
    process.exit(res.statusCode >= 200 && res.statusCode < 500 ? 0 : 1);
  });
  req.on('error', () => process.exit(1));
  req.on('timeout', () => { req.destroy(); process.exit(1); });
" 2>/dev/null; then
  if grep -q "PLACEHOLDER" package-lock.json 2>/dev/null; then
    echo "[app-secure] package-lock.json aún tiene hash placeholder; usando fallback seguro en static/js/ui-helper.js hasta que se fije el hash SHA-512."
  else
    echo "[app-secure] Ejecutando npm ci con validación estricta de integridad SHA-512 (package-lock.json)..."
    rm -rf node_modules /root/.npm
    npm ci --no-audit --no-fund --fetch-retries=0 --registry="${REGISTRY_URL}"
    if [ -f "node_modules/@tienda/ui-helper/index.js" ]; then
      cp "node_modules/@tienda/ui-helper/index.js" "static/js/ui-helper.js"
      echo "[app-secure] Dependencia @tienda/ui-helper verificada (SHA-512 OK) y copiada a static/js/ui-helper.js."
    fi
  fi
else
  echo "[app-secure] Registro no alcanzable en este momento; usando static/js/ui-helper.js existente."
fi

exec python app.py
