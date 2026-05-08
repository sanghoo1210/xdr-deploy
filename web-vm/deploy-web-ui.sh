#!/bin/bash
# ============================================================
# Web VM (192.168.46.130) — Dashboard UI 배포 스크립트
# 실행 방법: sudo bash deploy-web-ui.sh
# ============================================================
set -euo pipefail

CONTAINER_NAME="cluade-web"
IMAGE="example/cluade-web:latest"
HOST_PORT=8080
SERVER_HOST="192.168.46.129"
SERVER_PORT=5044

echo "[1/3] 기존 컨테이너 정리..."
docker stop "$CONTAINER_NAME" 2>/dev/null || true
docker rm   "$CONTAINER_NAME" 2>/dev/null || true

echo "[2/3] Dashboard UI 컨테이너 실행..."
docker run -d \
  --name "$CONTAINER_NAME" \
  --restart unless-stopped \
  -p "${HOST_PORT}:8080" \
  -e "SERVER_HOST=${SERVER_HOST}" \
  -e "SERVER_PORT=${SERVER_PORT}" \
  "$IMAGE"

echo "[3/3] 컨테이너 상태 확인..."
sleep 2
docker ps --filter "name=$CONTAINER_NAME" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

echo ""
echo "=== Dashboard UI 배포 완료 ==="
echo "  URL        : http://192.168.46.130:${HOST_PORT}"
echo "  SERVER_HOST: ${SERVER_HOST}"
echo "  SERVER_PORT: ${SERVER_PORT}"
