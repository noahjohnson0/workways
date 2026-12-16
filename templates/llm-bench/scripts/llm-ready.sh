#!/usr/bin/env bash
# Wait until an OpenAI-compatible LLM server really serves chats, then print one reply's timings and reasoning flag.
# /v1/models or /health answering is not enough: mlx-vlm answers both while still loading and 503s chat requests.
# Usage: llm-ready.sh <base url, e.g. http://127.0.0.1:8104> [model name or path] [timeout s]
set -euo pipefail
url=${1:?base url}; model=${2:-x}; timeout=${3:-1800}
body() { printf '{"model":"%s","messages":[{"role":"user","content":"%s"}],"max_tokens":%d}' "$model" "$1" "$2"; }
t0=$(date +%s)
until curl -sf "$url/v1/chat/completions" -H 'Content-Type: application/json' -d "$(body hi 1)" >/dev/null 2>&1; do
  (( $(date +%s) - t0 > timeout )) && { echo "not ready after ${timeout}s" >&2; exit 1; }
  sleep 1
done
echo "ready after $(( $(date +%s) - t0 ))s"
# verification: one short reply; show whether the server reports timings and whether the model reasoned
curl -s "$url/v1/chat/completions" -H 'Content-Type: application/json' -d "$(body 'Is 391 prime? Answer briefly.' 400)" |
  python3 -c '
import json, sys
r = json.load(sys.stdin); m = r["choices"][0]["message"]
reasoning = m.get("reasoning_content") or m.get("reasoning") or ""
print("server timings:", "yes" if r.get("timings") else "NONE (measure on the client)")
print("reasoning chars:", len(reasoning), "| content:", (m.get("content") or "")[:80].replace("\n", " "))
print("usage:", r.get("usage"))'
