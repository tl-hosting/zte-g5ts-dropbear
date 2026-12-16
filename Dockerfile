FROM debian:11-slim@sha256:e5b6442dd2e9684cf5e87d8338b5968f3b348636fc0be6d7850a381e3731a2bd
RUN printf '%s\n' 'deb http://deb.debian.org/debian bullseye main' > /etc/apt/sources.list && apt-get update && apt-get install -y --no-install-recommends \
    make gcc-aarch64-linux-gnu libc6-dev-arm64-cross binutils-aarch64-linux-gnu \
    qemu-user ca-certificates python3 && rm -rf /var/lib/apt/lists/*
WORKDIR /tmp
USER 65534:65534
