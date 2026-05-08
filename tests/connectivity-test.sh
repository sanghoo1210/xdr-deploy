#!/bin/bash
# ============================================================
# Mini XDR + AI 분석기 — 전체 연결 테스트 스크립트
# Agent VM(192.168.46.132)에서 실행
# ============================================================

PASS=0
FAIL=0

ok()   { echo "  [OK]  $1"; ((PASS++)); }
fail() { echo "  [FAIL] $1"; ((FAIL++)); }
info() { echo ""; echo ">>> $1"; }

# ─────────────────────────────────────────────
# 5a) Agent → Server 로그 전송 확인
# ─────────────────────────────────────────────
info "5a) Agent → XDR Server 로그 전송 확인"

if systemctl is-active --quiet cluade; then
  ok "cluade 서비스 실행 중"
else
  fail "cluade 서비스 미실행"
  echo "      확인: sudo systemctl status cluade"
fi

echo "  [INFO] 최근 로그 (journalctl -u cluade -n 20):"
journalctl -u cluade -n 20 --no-pager 2>/dev/null || echo "      로그 없음 (서비스 미설치)"

# XDR Server 포트 연결 확인
if nc -zw 3 192.168.46.129 5044 2>/dev/null; then
  ok "192.168.46.129:5044 포트 열림"
else
  fail "192.168.46.129:5044 포트 연결 불가"
fi

# ─────────────────────────────────────────────
# 5b) Server → SIEM AI 호출 테스트
# ─────────────────────────────────────────────
info "5b) SIEM AI(/analyze) 호출 테스트"

AI_RESPONSE=$(curl -s -w "\nHTTP_STATUS:%{http_code}" \
  -X POST http://192.168.46.131:5050/analyze \
  -H "Content-Type: application/json" \
  -d '{"log":"Failed password for invalid user root from 10.0.0.5"}' \
  --connect-timeout 10 --max-time 120 2>/dev/null)

HTTP_STATUS=$(echo "$AI_RESPONSE" | grep "HTTP_STATUS:" | cut -d: -f2)
BODY=$(echo "$AI_RESPONSE" | grep -v "HTTP_STATUS:")

if [ "$HTTP_STATUS" = "200" ]; then
  ok "SIEM /analyze 응답 200 OK"
  echo "  응답:"
  echo "$BODY" | python3 -m json.tool 2>/dev/null || echo "$BODY"
else
  fail "SIEM /analyze 실패 (HTTP $HTTP_STATUS)"
  echo "  응답: $BODY"
fi

# ─────────────────────────────────────────────
# 5c) Web UI 접근 확인
# ─────────────────────────────────────────────
info "5c) Web UI (http://192.168.46.130:8080) 접근 확인"

WEB_STATUS=$(curl -s -o /dev/null -w "%{http_code}" \
  http://192.168.46.130:8080 \
  --connect-timeout 10 2>/dev/null)

if [ "$WEB_STATUS" = "200" ] || [ "$WEB_STATUS" = "302" ]; then
  ok "Web UI 접근 가능 (HTTP $WEB_STATUS)"
  echo "  브라우저에서 확인: http://192.168.46.130:8080"
else
  fail "Web UI 접근 불가 (HTTP $WEB_STATUS)"
fi

# ─────────────────────────────────────────────
# 결과 요약
# ─────────────────────────────────────────────
echo ""
echo "============================================"
echo "  테스트 결과: PASS=$PASS  FAIL=$FAIL"
echo "============================================"
[ "$FAIL" -eq 0 ] && echo "  Mini XDR + AI 분석기 정상 작동 중!" \
                  || echo "  일부 항목 실패 — 위 로그를 확인하세요."
