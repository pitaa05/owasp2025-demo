FROM verdaccio/verdaccio:5

USER root

# Copy offline Verdaccio configuration
COPY verdaccio-config.yaml /verdaccio/conf/config.yaml

# Stage compromised package @tienda/ui-helper@1.0.0 for build-time pre-publishing
WORKDIR /tmp/pkg-comprometido
COPY package.json index.js ./
RUN sed -i 's/\r$//' package.json index.js && chmod 0644 package.json index.js

# Pre-publish tampered @tienda/ui-helper@1.0.0 into local Verdaccio storage at image build time
RUN mkdir -p /verdaccio/storage/data && \
    verdaccio --config /verdaccio/conf/config.yaml --listen http://127.0.0.1:4873 & \
    VERDACCIO_PID=$! && \
    for i in $(seq 1 30); do \
      if wget -qO- http://127.0.0.1:4873/-/ping >/dev/null 2>&1; then \
        break; \
      fi; \
      sleep 0.5; \
    done && \
    npm config set "//127.0.0.1:4873/:_authToken" "tiendalab-offline-build-token" && \
    npm publish --registry http://127.0.0.1:4873 && \
    kill $VERDACCIO_PID && \
    wait $VERDACCIO_PID 2>/dev/null || true && \
    rm -rf /tmp/pkg-comprometido /root/.npm && \
    chown -R 10001:root /verdaccio/storage /verdaccio/conf

WORKDIR /opt/verdaccio
USER 10001

EXPOSE 4873

CMD ["verdaccio", "--config", "/verdaccio/conf/config.yaml", "--listen", "http://[::]:4873"]
