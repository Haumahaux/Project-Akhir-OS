FROM ubuntu:22.04
RUN apt-get update && apt-get install -y --no-install-recommends \
    bash coreutils tar gzip openssh-client openssh-server \
    && rm -rf /var/lib/apt/lists/*
RUN useradd -m -s /bin/bash loguser
WORKDIR /app
COPY scripts/ /app/scripts/
COPY config/ /app/config/
COPY data/sample-logs/ /data/sample-logs/
RUN chmod +x /app/scripts/*.sh 2>/dev/null || true
RUN mkdir -p /data/processed /data/archives \
    && chown -R loguser:loguser /data /app
USER loguser
CMD ["tail", "-f", "/dev/null"]
