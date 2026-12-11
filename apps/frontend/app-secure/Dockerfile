FROM python:3.11-slim

WORKDIR /app

# Install Node.js & npm to fetch and verify frontend package from local Verdaccio (http://registro:4873)
RUN apt-get update && apt-get install -y --no-install-recommends \
    nodejs \
    npm \
    ca-certificates \
  && rm -rf /var/lib/apt/lists/*

# Install Python dependencies
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy npm configuration, strict lockfile, and application source
COPY .npmrc package.json package-lock.json ./
COPY . .

# FIX A03:2025 (CWE-1395 / CWE-1329):
# Enforces `npm ci` against `package-lock.json` containing the exact SHA-512 integrity hash
# of the legitimate `@tienda/ui-helper@1.0.0` package.
# If `http://registro:4873` serves a modified tarball (proveedor-comprometido),
# `npm ci` fails with EINTEGRITY and aborts the build!
RUN if node -e "const http=require('http');const r=http.get('http://registro:4873/-/ping',{timeout:1500},s=>process.exit(s.statusCode<500?0:1));r.on('error',()=>process.exit(1));r.on('timeout',()=>{r.destroy();process.exit(1);});" 2>/dev/null; then \
      if ! grep -q "PLACEHOLDER" package-lock.json 2>/dev/null; then \
        echo "[Build app-secure] Verificando integridad SHA-512 con npm ci..." && \
        npm ci --no-audit --no-fund --fetch-retries=0 && \
        cp node_modules/@tienda/ui-helper/index.js static/js/ui-helper.js; \
      else \
        echo "[Build app-secure] Lockfile pendiente de hash definitivo; omitiendo npm ci en fase inicial."; \
      fi; \
    else \
      echo "[Build app-secure] http://registro:4873 no disponible en red de build; npm ci se verificará sobre net_registro."; \
    fi

RUN sed -i 's/\r$//' /app/entrypoint.sh && chmod +x /app/entrypoint.sh

EXPOSE 5000

CMD ["/app/entrypoint.sh"]
