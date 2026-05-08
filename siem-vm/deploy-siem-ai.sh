#!/bin/bash
# ============================================================
# SIEM VM (192.168.46.131) — AI 분석 엔진 배포 스크립트
# 실행 방법: sudo bash deploy-siem-ai.sh
# ============================================================
set -euo pipefail

OLLAMA_CONTAINER="ollama"
OLLAMA_IMAGE="ollama/ollama:latest"
OLLAMA_PORT=11434
AI_WORKDIR="/home/siem/xdr-ai"
AI_SERVICE="xdr-ai"
AI_PORT=5050

# ─────────────────────────────────────────────
# 3a) Ollama 컨테이너 배포
# ─────────────────────────────────────────────
echo "[1/7] Ollama 컨테이너 정리..."
docker stop "$OLLAMA_CONTAINER" 2>/dev/null || true
docker rm   "$OLLAMA_CONTAINER" 2>/dev/null || true

echo "[2/7] Ollama 컨테이너 실행..."
docker run -d \
  --name "$OLLAMA_CONTAINER" \
  --restart unless-stopped \
  -p "${OLLAMA_PORT}:11434" \
  -v ollama_data:/root/.ollama \
  "$OLLAMA_IMAGE"

echo "  -> Ollama 기동 대기 (15초)..."
sleep 15

echo "[3/7] llama3.1 모델 pull..."
docker exec "$OLLAMA_CONTAINER" ollama pull llama3.1 || \
  echo "  [경고] 모델 pull 실패 — 나중에 수동으로: docker exec ollama ollama pull llama3.1"

# ─────────────────────────────────────────────
# 3b) Flask AI 서비스 배포
# ─────────────────────────────────────────────
echo "[4/7] Python 가상환경 생성 및 의존성 설치..."
cd "$AI_WORKDIR"
python3 -m venv venv
source venv/bin/activate
pip install --upgrade pip -q
pip install -r requirements.txt -q
deactivate

echo "[5/7] app.py 검증 — /analyze 엔드포인트 확인..."
if ! grep -q "/analyze" "$AI_WORKDIR/app.py"; then
  echo "  [경고] app.py에 /analyze 엔드포인트가 없습니다. 기본 구현을 추가합니다."
  cat >> "$AI_WORKDIR/app.py" << 'PYEOF'

# /analyze endpoint (자동 추가)
@app.route('/analyze', methods=['POST'])
def analyze():
    import requests, json
    data = request.get_json(force=True)
    log_text = data.get('log', '')
    payload = {
        "model": "llama3.1",
        "prompt": f"보안 로그를 분석하고 위협 여부를 판단하세요:\n{log_text}",
        "stream": False
    }
    try:
        resp = requests.post('http://localhost:11434/api/generate', json=payload, timeout=60)
        result = resp.json().get('response', '')
        return jsonify({"status": "ok", "analysis": result})
    except Exception as e:
        return jsonify({"status": "error", "message": str(e)}), 500
PYEOF
fi

echo "[6/7] systemd 서비스 등록 (${AI_SERVICE})..."
VENV_PYTHON="$AI_WORKDIR/venv/bin/python"
cat > /etc/systemd/system/${AI_SERVICE}.service << EOF
[Unit]
Description=XDR AI Analysis Service (Flask)
After=network.target docker.service
Requires=docker.service

[Service]
Type=simple
User=siem
WorkingDirectory=${AI_WORKDIR}
ExecStart=${VENV_PYTHON} app.py
Restart=always
RestartSec=5
Environment="FLASK_ENV=production"
Environment="OLLAMA_HOST=http://localhost:${OLLAMA_PORT}"

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable "$AI_SERVICE"
systemctl restart "$AI_SERVICE"

echo "[7/7] 서비스 상태 확인..."
sleep 3
systemctl status "$AI_SERVICE" --no-pager | head -15
docker ps --filter "name=$OLLAMA_CONTAINER" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

echo ""
echo "=== SIEM AI 분석 엔진 배포 완료 ==="
echo "  Ollama  : http://192.168.46.131:${OLLAMA_PORT}"
echo "  Flask   : http://192.168.46.131:${AI_PORT}"
echo "  테스트  : curl -X POST http://192.168.46.131:${AI_PORT}/analyze \\"
echo "             -H 'Content-Type: application/json' \\"
echo "             -d '{\"log\":\"test\"}'"
