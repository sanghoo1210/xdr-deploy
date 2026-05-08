"""
XDR AI Analysis Service
Flask 기반 AI 분석 엔진 — /analyze 엔드포인트
"""
import os
import requests
from flask import Flask, request, jsonify

app = Flask(__name__)

OLLAMA_HOST = os.environ.get("OLLAMA_HOST", "http://localhost:11434")
OLLAMA_MODEL = os.environ.get("OLLAMA_MODEL", "llama3.1")
FLASK_PORT = int(os.environ.get("FLASK_PORT", "5050"))


@app.route("/health", methods=["GET"])
def health():
    return jsonify({"status": "ok"})


@app.route("/analyze", methods=["POST"])
def analyze():
    data = request.get_json(force=True)
    log_text = data.get("log", "").strip()

    if not log_text:
        return jsonify({"status": "error", "message": "log 필드가 비어 있습니다."}), 400

    prompt = (
        "당신은 보안 분석 전문가입니다. 다음 로그를 분석하고 "
        "위협 여부, 심각도(low/medium/high/critical), 권고 조치를 JSON으로 반환하세요.\n\n"
        f"로그: {log_text}\n\n"
        "응답 형식: {\"threat\": true/false, \"severity\": \"...\", \"reason\": \"...\", \"action\": \"...\"}"
    )

    payload = {
        "model": OLLAMA_MODEL,
        "prompt": prompt,
        "stream": False,
    }

    try:
        resp = requests.post(
            f"{OLLAMA_HOST}/api/generate",
            json=payload,
            timeout=120,
        )
        resp.raise_for_status()
        ai_response = resp.json().get("response", "")
        return jsonify({"status": "ok", "log": log_text, "analysis": ai_response})
    except requests.exceptions.RequestException as e:
        return jsonify({"status": "error", "message": str(e)}), 502


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=FLASK_PORT)
