#!/bin/bash
# ============================================================
# Agent VM (192.168.46.132) — Cluade Agent 설정 스크립트
# 실행 방법: sudo bash setup-agent.sh
# ============================================================
set -euo pipefail

CONF_DIR="/opt/cluade/conf"
AGENT_YAML="$CONF_DIR/agent.yaml"

echo "[1/3] 설정 디렉터리 생성..."
mkdir -p "$CONF_DIR"

echo "[2/3] agent.yaml 생성..."
# 실행 시점에 새로운 토큰을 생성
AGENT_TOKEN=$(openssl rand -hex 32)

cat > "$AGENT_YAML" << EOF
server:
  host: 192.168.46.129
  port: 5044

auth:
  token: "${AGENT_TOKEN}"

logs:
  collect:
    - /var/log/syslog
    - /var/log/auth.log
EOF

echo "  -> 저장: $AGENT_YAML"
echo "  -> auth.token: $AGENT_TOKEN"

echo "[3/3] cluade 서비스 재시작..."
if systemctl is-enabled cluade &>/dev/null; then
  systemctl restart cluade
  sleep 2
  systemctl status cluade --no-pager | head -15
else
  echo "  [경고] cluade 서비스가 등록되지 않았습니다."
  echo "  서비스를 먼저 설치한 후 재실행하세요."
fi

echo ""
echo "=== Agent 설정 완료 ==="
echo "  설정 파일: $AGENT_YAML"
echo "  XDR Server: 192.168.46.129:5044"
