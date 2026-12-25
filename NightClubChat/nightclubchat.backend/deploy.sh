#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

PROVIDER="${LLM_PROVIDER:-openai}"
MODEL="${LLM_MODEL:-gpt-6-luna}"
REASONING_EFFORT="${LLM_REASONING_EFFORT-none}"
MAX_TOKENS="${LLM_MAX_TOKENS:-100}"
HEDGE_MS="${LLM_HEDGE_MS:-0}"
SET_APP_KEY=false
SKIP_TESTS=false

for arg in "$@"; do
  case "$arg" in
    --set-app-key) SET_APP_KEY=true ;;
    --skip-tests) SKIP_TESTS=true ;;
    *)
      echo "usage: [LLM_PROVIDER=openai|groq|cerebras|workers-ai] [LLM_MODEL=...] [LLM_REASONING_EFFORT=...] [LLM_MAX_TOKENS=...] [LLM_HEDGE_MS=...] ./deploy.sh [--set-app-key] [--skip-tests]" >&2
      exit 2
      ;;
  esac
done

export WRANGLER_HIDE_BANNER=true

npm ci --silent
if ! $SKIP_TESTS; then
  npm run --silent type-check >/dev/null
  npm test --silent
fi

npx wrangler deploy \
  --var "LLM_PROVIDER:${PROVIDER}" \
  --var "LLM_MODEL:${MODEL}" \
  --var "LLM_REASONING_EFFORT:${REASONING_EFFORT}" \
  --var "LLM_MAX_TOKENS:${MAX_TOKENS}" \
  --var "LLM_HEDGE_MS:${HEDGE_MS}"

if $SET_APP_KEY; then
  [ -f .dev.vars ] || { echo ".dev.vars not found" >&2; exit 1; }
  sed -n 's/^APP_KEY="\{0,1\}\([^"]*\)"\{0,1\}$/\1/p' .dev.vars | head -n1 | tr -d '\n' | npx wrangler secret put APP_KEY
fi

case "$PROVIDER" in
  openai) KEY_NAME=OPENAI_API_KEY ;;
  groq) KEY_NAME=GROQ_API_KEY ;;
  cerebras) KEY_NAME=CEREBRAS_API_KEY ;;
  *) KEY_NAME="" ;;
esac

secrets="$(npx wrangler secret list 2>/dev/null || true)"
for name in APP_KEY $KEY_NAME; do
  if ! grep -q "\"${name}\"" <<<"$secrets"; then
    echo "WARNING: secret ${name} is not set on the Worker (see README.md)" >&2
  fi
done

echo "Deployed: provider=${PROVIDER} model=${MODEL} reasoning_effort=${REASONING_EFFORT:-<unset>} max_tokens=${MAX_TOKENS} hedge_ms=${HEDGE_MS}"
