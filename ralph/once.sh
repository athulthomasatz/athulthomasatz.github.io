#!/bin/bash
# Adapted from Cryptic-Plan/Patbook-Bank_statement_analysis (MIT).
# Ralph, single iteration: pick one ready ticket, implement it, and stop.
# Run this watched before using afk.sh unattended.
#
# Usage:
#   ./ralph/once.sh
#   RALPH_MODEL=gpt-5-codex ./ralph/once.sh

set -euo pipefail

MODEL="${RALPH_MODEL:-}"

if ! command -v codex >/dev/null 2>&1; then
  echo "ERROR: codex CLI not found. Install: npm i -g @openai/codex" >&2
  exit 1
fi

if [[ "$(git rev-parse --abbrev-ref HEAD)" != "main" ]]; then
  echo "ERROR: run this from main (currently on '$(git rev-parse --abbrev-ref HEAD)')." >&2
  exit 1
fi
if ! git pull --ff-only origin main; then
  echo "ERROR: could not fast-forward main from origin. Resolve and retry." >&2
  exit 1
fi

MODEL_ARGS=()
if [[ -n "$MODEL" ]]; then
  MODEL_ARGS=(--model "$MODEL")
fi

echo "=============================================="
echo " Ralph (once)"
echo " Model  : ${MODEL:-<codex default>}"
echo " Branch : $(git rev-parse --abbrev-ref HEAD)"
echo " Time   : $(date '+%Y-%m-%d %H:%M:%S')"
echo "=============================================="

issues=$(./ralph/fetch_issues.sh)
commits=$(git log -n 5 --format="%h %s" --date=short)
prompt=$(cat ralph/prompt.md)

mkdir -p ralph/logs
LOG="ralph/logs/once-$(date +%Y%m%d-%H%M%S).log"
echo "Log    : $LOG"
echo

codex exec "${MODEL_ARGS[@]+"${MODEL_ARGS[@]}"}" \
  --sandbox workspace-write \
  -c sandbox_workspace_write.network_access=true \
  "Previous commits:
$commits

Open ready-for-agent tickets:
$issues

$prompt" 2>&1 | tee "$LOG"

git switch main 2>/dev/null || echo "WARNING: could not switch back to main (uncommitted changes on the work branch?)"

echo
echo "=============================================="
echo " Finished. Model used: ${MODEL:-<codex default>}"
echo " Review any PR or escalation before continuing"
echo "=============================================="
