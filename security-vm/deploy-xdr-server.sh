#!/bin/bash
# ============================================================
# Security VM (192.168.46.129) — XDR Server 배포 스크립트
# 실행 방법: sudo bash deploy-xdr-server.sh
# ============================================================
set -euo pipefail

CONF_DIR="/opt/cluade/server/conf"
CERTS_DIR="/opt/cluade/certs"
CONTAINER_NAME="cluade-server"
IMAGE="example/cluade-server:latest"
HOST_PORT=5044

echo "[1/6] 디렉터리 생성..."
mkdir -p "$CONF_DIR" "$CERTS_DIR"

echo "[2/6] TLS 인증서 생성 (self-signed)..."
openssl req -x509 -newkey rsa:4096 -nodes \
  -keyout "$CERTS_DIR/server.key" \
  -out "$CERTS_DIR/server.crt" \
  -days 365 \
  -subj "/CN=xdr-server/O=XDR/C=KR" \
  -addext "subjectAltName=IP:192.168.46.129"

chmod 600 "$CERTS_DIR/server.key"
chmod 644 "$CERTS_DIR/server.crt"
echo "  -> 인증서 저장: $CERTS_DIR/"

echo "[3/6] auth.token_secret 생성..."
TOKEN_SECRET=$(openssl rand -hex 32)
echo "  -> token_secret: $TOKEN_SECRET"

echo "[4/6] server.yaml 생성..."
cat > "$CONF_DIR/server.yaml" << EOF
server:
  host: 0.0.0.0
  port: 5044

tls:
  enabled: true
  cert_file: /etc/cluade/certs/server.crt
  key_file:  /etc/cluade/certs/server.key

auth:
  token_secret: "${TOKEN_SECRET}"

routing:
  destinations:
    - name: web-dashboard
      host: 192.168.46.130
      port: 8080
    - name: siem-ai
      host: 192.168.46.131
      port: 5050
EOF
echo "  -> 설정 저장: $CONF_DIR/server.yaml"

echo "[5/6] 기존 컨테이너 정리 후 실행..."
docker stop "$CONTAINER_NAME" 2>/dev/null || true
docker rm   "$CONTAINER_NAME" 2>/dev/null || true

docker run -d \
  --name "$CONTAINER_NAME" \
  --restart unless-stopped \
  -p "${HOST_PORT}:5044" \
  -v "${CONF_DIR}:/etc/cluade/conf:ro" \
  -v "${CERTS_DIR}:/etc/cluade/certs:ro" \
  "$IMAGE"

echo "[6/6] 컨테이너 상태 확인..."
sleep 2
docker ps --filter "name=$CONTAINER_NAME" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

echo ""
echo "=== XDR Server 배포 완료 ==="
echo "  포트   : ${HOST_PORT}"
echo "  설정   : ${CONF_DIR}/server.yaml"
echo "  인증서 : ${CERTS_DIR}/"
