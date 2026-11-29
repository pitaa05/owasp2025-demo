#!/bin/sh
set -e

REGISTRY_URL="${NPM_REGISTRY_URL:-http://registro:4873}"

echo "[app-vulnerable] Verificando disponibilidad de registro npm en ${REGISTRY_URL}..."
if node -e "
  const http = require('http');
  const req = http.get('${REGISTRY_URL}/-/ping', { timeout: 2500 }, (res) => {
    process.exit(res.statusCode >= 200 && res.statusCode < 500 ? 0 : 1);
  });
  req.on('error', () => process.exit(1));
  req.on('timeout', () => { req.destroy(); process.exit(1); });
" 2>/dev/null; then
  echo "[app-vulnerable] Registro detectado en red net_registro. Ejecutando npm install sin verificación estricta de lockfile..."
  rm -rf node_modules /root/.npm
  npm install --no-package-lock --no-audit --no-fund --registry="${REGISTRY_URL}" || true
  if [ -f "node_modules/@tienda/ui-helper/index.js" ]; then
    cp "node_modules/@tienda/ui-helper/index.js" "static/js/ui-helper.js"
    echo "[app-vulnerable] Dependencia @tienda/ui-helper copiada a static/js/ui-helper.js."
  fi
else
  echo "[app-vulnerable] Registro no alcanzable en este momento; usando static/js/ui-helper.js existente."
fi

exec python app.py
