# syntax=docker/dockerfile:1
# MornaDB's ClickBench entry in a container, for validating on your own
# machine. Linux x86-64 (linux/amd64) only; the binary needs AVX2.
# Build from the repository root (docker/compose.yml does this):
#   docker build --platform linux/amd64 -f docker/Dockerfile -t mornadb-clickbench:local .
# To use a local copy of the release binary instead of downloading it (its
# digest must still match VERSION):
#   docker build ... --build-context local-binary=/path/to/folder/with/morna-db .

# Empty unless --build-context local-binary=<folder> replaces it.
FROM scratch AS local-binary

# Ubuntu 24.04, as on the AWS c6a.4xlarge runs.
FROM ubuntu:24.04
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# ClickBench's shared driver at the commit the published run used.
ARG CLICKBENCH_COMMIT=155be680914213acc9b2d3d5f4d1998736533d22
ARG CLICKBENCH_DRIVER_SHA256=9ed67bc33f06423dad24f3db6874e2d3067de75095d4f79b08c0194928876c43
ARG CLICKBENCH_DOWNLOAD_SHA256=174f90a624eafce0142beb6a008f0a58fe44d8123efca408d5a00092807a98f0

ENV DEBIAN_FRONTEND=noninteractive
# Package versions are not pinned: Ubuntu's archive keeps only current ones.
# hadolint ignore=DL3008
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      bash ca-certificates coreutils curl file jq postgresql-client procps \
      python3 sudo util-linux wget \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /opt/clickbench/lib
RUN base="https://raw.githubusercontent.com/ClickHouse/ClickBench/${CLICKBENCH_COMMIT}/lib" \
 && curl -fsSL --retry 3 -o benchmark-common.sh "$base/benchmark-common.sh" \
 && curl -fsSL --retry 3 -o download-hits-parquet-single "$base/download-hits-parquet-single" \
 && printf '%s  %s\n' "$CLICKBENCH_DRIVER_SHA256" benchmark-common.sh \
      "$CLICKBENCH_DOWNLOAD_SHA256" download-hits-parquet-single | sha256sum -c --strict \
 && chmod +x benchmark-common.sh download-hits-parquet-single

# The release binary named in VERSION, refused unless its SHA-256 matches
# both VERSION and bin/SHA256SUMS and it is a Linux x86-64 executable.
COPY VERSION bin/SHA256SUMS /opt/mornadb/
COPY --from=local-binary / /tmp/local-binary/
RUN set -eu; \
    . /opt/mornadb/VERSION; \
    listed=$(awk '$2 == "morna-db" {print $1}' /opt/mornadb/SHA256SUMS); \
    [ "$listed" = "$MORNA_DB_SHA256" ] || { echo "VERSION and bin/SHA256SUMS name different digests" >&2; exit 1; }; \
    if [ -f /tmp/local-binary/morna-db ]; then \
      echo "using the local binary from the local-binary build context"; \
      cp /tmp/local-binary/morna-db /opt/mornadb/morna-db; \
    else \
      echo "downloading $MORNA_DB_URL"; \
      curl -fsSL --retry 3 -o /opt/mornadb/morna-db "$MORNA_DB_URL"; \
    fi; \
    rm -rf /tmp/local-binary; \
    echo "$MORNA_DB_SHA256  /opt/mornadb/morna-db" | sha256sum -c --strict \
      || { echo "morna-db digest does not match VERSION; refusing to build" >&2; exit 1; }; \
    file -b /opt/mornadb/morna-db | grep -q '^ELF 64-bit LSB .*x86-64' \
      || { echo "morna-db is not a Linux x86-64 executable" >&2; exit 1; }; \
    chmod 0755 /opt/mornadb/morna-db

# The ClickBench entry, unchanged, and the entry point.
COPY benchmarks/clickbench/clickbench-submission/mornadb/ /opt/clickbench/mornadb/
COPY docker/entrypoint.sh /usr/local/bin/mornadb-clickbench
RUN chmod 0755 /usr/local/bin/mornadb-clickbench

LABEL org.opencontainers.image.title="MornaDB ClickBench entry" \
      org.opencontainers.image.source="https://github.com/MornaDB/mornadb-public" \
      org.opencontainers.image.licenses="Apache-2.0 AND LicenseRef-MornaDB-Binary"

VOLUME ["/bench", "/results"]
WORKDIR /bench
ENTRYPOINT ["/usr/local/bin/mornadb-clickbench"]
CMD ["full"]
