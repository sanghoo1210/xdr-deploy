# Mini XDR + AI 분석기

4개 VM에 걸쳐 구성된 Mini XDR(Extended Detection and Response) 시스템 + Ollama 기반 AI 보안 로그 분석기 배포 자동화 스크립트입니다.

## 아키텍처

```
┌─────────────────────────────────────────────────────────────┐
│                      192.168.46.0/24                        │
│                                                             │
│  ┌──────────────┐     HTTPS/5044     ┌──────────────────┐  │
│  │  Agent VM    │ ──────────────────▶│  Security VM     │  │
│  │ .132         │                   │  .129            │  │
│  │ agent.yaml   │                   │  cluade-server   │  │
│  └──────────────┘                   │  (TLS, :5044)    │  │
│                                     └────────┬─────────┘  │
│                                              │ routing     │
│                                    ┌─────────▼──────────┐  │
│  ┌──────────────┐                  │  SIEM VM  .131     │  │
│  │  Web VM      │                  │  ollama   (:11434) │  │
│  │ .130         │                  │  xdr-ai   (:5050)  │  │
│  │ cluade-web   │                  │  llama3.1 model    │  │
│  │ (:8080)      │                  └────────────────────┘  │
│  └──────────────┘                                          │
└─────────────────────────────────────────────────────────────┘
```

## VM 구성

| VM | IP | 계정 | 역할 |
|---|---|---|---|
| Agent VM | 192.168.46.132 | psh_agent | 로그 수집 에이전트 |
| Security VM | 192.168.46.129 | psh_security | XDR Server (TLS) |
| Web VM | 192.168.46.130 | psh_web | Dashboard UI |
| SIEM VM | 192.168.46.131 | psh_siem | Ollama + Flask AI |

## 디렉터리 구조

```
mini-xdr-ai/
├── security-vm/
│   └── deploy-xdr-server.sh   # XDR Server 배포 (TLS 인증서 + server.yaml 자동 생성)
├── web-vm/
│   └── deploy-web-ui.sh       # Dashboard UI 컨테이너 배포
├── siem-vm/
│   ├── deploy-siem-ai.sh      # Ollama + Flask AI 서비스 배포
│   ├── app.py                 # Flask /analyze 엔드포인트
│   └── requirements.txt
├── agent-vm/
│   ├── setup-agent.sh         # agent.yaml 생성 + 서비스 재시작
│   └── agent.yaml             # XDR Agent 설정 참조본
└── tests/
    └── connectivity-test.sh   # 전체 연결 검증 스크립트
```

## 배포 방법

### 사전 조건
- 각 VM에 Docker 설치 필요 (`sudo apt install docker.io`)
- SSH 접근 가능

### 1. Security VM (192.168.46.129)

```bash
scp security-vm/deploy-xdr-server.sh psh_security@192.168.46.129:~
ssh psh_security@192.168.46.129 "sudo bash deploy-xdr-server.sh"
```

자동으로 수행되는 작업:
- TLS self-signed 인증서 생성 (`/opt/cluade/certs/`)
- `openssl rand -hex 32` 로 `auth.token_secret` 생성
- `server.yaml` 작성 (routing: Web VM + SIEM VM)
- `example/cluade-server:latest` 컨테이너 실행 (포트 5044)

### 2. Web VM (192.168.46.130)

```bash
scp web-vm/deploy-web-ui.sh psh_web@192.168.46.130:~
ssh psh_web@192.168.46.130 "sudo bash deploy-web-ui.sh"
```

- `SERVER_HOST=192.168.46.129`, `SERVER_PORT=5044` 환경변수 설정
- `example/cluade-web:latest` 컨테이너 실행 (포트 8080)

### 3. SIEM VM (192.168.46.131)

```bash
scp siem-vm/* psh_siem@192.168.46.131:~/xdr-ai/
ssh psh_siem@192.168.46.131 "sudo bash ~/xdr-ai/deploy-siem-ai.sh"
```

- `ollama/ollama:latest` 컨테이너 실행 (포트 11434)
- `llama3.1` 모델 자동 pull (약 4.9GB)
- Flask AI 서비스 가상환경 설치
- `xdr-ai` systemd 서비스 등록 (포트 5050)

### 4. Agent VM (192.168.46.132)

```bash
sudo bash agent-vm/setup-agent.sh
```

- `/opt/cluade/conf/agent.yaml` 생성
- `cluade` 서비스 재시작

## 연결 테스트

```bash
bash tests/connectivity-test.sh
```

### 수동 테스트

```bash
# XDR Server 상태 확인
curl -sk https://192.168.46.129:5044/health

# AI 분석 호출
curl -X POST http://192.168.46.131:5050/analyze \
  -H "Content-Type: application/json" \
  -d '{"log":"Failed password for invalid user root from 10.0.0.5"}'

# Web Dashboard
open http://192.168.46.130:8080
```

## AI 분석 결과 예시

```json
{
  "status": "ok",
  "log": "Failed password for invalid user root from 10.0.0.5",
  "analysis": {
    "threat": true,
    "severity": "high",
    "reason": "Invalid login attempt with a known user (root)",
    "action": "Block IP address 10.0.0.5 temporarily"
  }
}
```

## 서비스 포트 요약

| 서비스 | 포트 | 프로토콜 |
|---|---|---|
| XDR Server | 5044 | HTTPS (TLS) |
| Web Dashboard | 8080 | HTTP |
| Ollama API | 11434 | HTTP |
| Flask AI (/analyze) | 5050 | HTTP |
