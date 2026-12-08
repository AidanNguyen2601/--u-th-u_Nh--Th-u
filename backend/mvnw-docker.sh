#!/usr/bin/env bash
# Chay Maven qua Docker (may khong can cai Java/Maven).
# Vi du: ./mvnw-docker.sh -q compile    |   ./mvnw-docker.sh -DskipTests package
cd "$(dirname "$0")"
HOSTDIR="$(pwd -W 2>/dev/null || pwd)"
MSYS_NO_PATHCONV=1 docker run --rm -v siam-m2:/root/.m2 -v "$HOSTDIR":/app -w /app maven:3.9-eclipse-temurin-21 mvn -B "$@"
