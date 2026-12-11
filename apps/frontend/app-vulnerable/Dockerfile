FROM python:3.11-slim

WORKDIR /app

# Install Node.js & npm to fetch frontend package from local Verdaccio (http://registro:4873)
RUN apt-get update && apt-get install -y --no-install-recommends \
    nodejs \
    npm \
    ca-certificates \
  && rm -rf /var/lib/apt/lists/*

# Install Python dependencies
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy npm configuration and application source
COPY .npmrc package.json ./
COPY . .

# VULNERABILITY A03:2025 (CWE-1395 / CWE-1329):
# Uses `npm install` without a strict package-lock.json integrity verification.
# If `http://registro:4873` is reachable during build (e.g. build connected to net_registro),
# it installs @tienda/ui-helper@1.0.0 directly without checking SHA-512 against a lockfile.
# Also runs at container startup via entrypoint.sh over net_registro.
RUN if node -e "const http=require('http');const r=http.get('http://registro:4873/-/ping',{timeout:1500},s=>process.exit(s.statusCode<500?0:1));r.on('error',()=>process.exit(1));r.on('timeout',()=>{r.destroy();process.exit(1);});" 2>/dev/null; then \
      echo "[Build app-vulnerable] Instalando @tienda/ui-helper con npm install (sin verificar integridad)..." && \
      npm install --no-package-lock --no-audit --no-fund && \
      cp node_modules/@tienda/ui-helper/index.js static/js/ui-helper.js; \
    else \
      echo "[Build app-vulnerable] http://registro:4873 no disponible en red de build; se sincronizará al iniciar en net_registro."; \
    fi

RUN sed -i 's/\r$//' /app/entrypoint.sh && chmod +x /app/entrypoint.sh

EXPOSE 5000

CMD ["/app/entrypoint.sh"]
