# Build from the final upstream security release; do not use an unofficial image mirror.
FROM golang:1.24.8-bookworm AS builder
RUN git clone --filter=blob:none --no-checkout https://github.com/minio/minio.git /src && \
    cd /src && git checkout 9e49d5e7a648f00e26f2246f4dc28e6b07f8c84a && \
    CGO_ENABLED=0 go build -trimpath -o /out/minio .
FROM debian:bookworm-slim
COPY --from=builder /out/minio /usr/local/bin/minio
COPY --from=builder /src/LICENSE /usr/share/doc/minio/LICENSE
LABEL org.opencontainers.image.source="https://github.com/minio/minio" org.opencontainers.image.revision="9e49d5e7a648f00e26f2246f4dc28e6b07f8c84a"
ENTRYPOINT ["/usr/local/bin/minio"]
