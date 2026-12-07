#!/bin/bash
# Adapted from Cryptic-Plan/Patbook-Bank_statement_analysis (MIT).
# Ralph, unattended loop: keeps working through ready-for-agent tickets until
# no unblocked tickets remain, a human is required, or max iterations is reached.
#
# Usage:
#   ./ralph/afk.sh <max-iterations>
#   RALPH_MODEL=gpt-5-codex ./ralph/afk.sh <max-iterations>

set -euo pipefail

MODEL="${RALPH_MODEL:-}"

if ! command -v codex >/dev/null 2>&1; then
  echo "ERROR: codex CLI not found. Install: npm i -g @openai/codex" >&2
  exit 1
fi

MODEL_ARGS=()
if [[ -n "$MODEL" ]]; then
  MODEL_ARGS=(--model "$MODEL")
fi

if [[ $# -ne 1 || ! "$1" =~ ^[0-9]+$ ]]; then
  echo "Usage: $0 <max-iterations>" >&2
  exit 1
fi

max="$1"
mkdir -p ralph/logs

for ((i = 1; i <= max; i++)); do
  echo "=== Ralph iteration $i/$max ==="

  current_branch=$(git rev-parse --abbrev-ref HEAD)
  if [[ "$current_branch" != "main" ]]; then
    if ! git switch main 2>/dev/null; then
      echo "ERROR: cannot switch to main (uncommitted changes on '$current_branch'?). Stopping." >&2
      exit 1
    fi
  fi
  if ! git pull --ff-only origin main; then
    echo "ERROR: could not fast-forward main from origin. Stopping." >&2
    exit 1
  fi

  issues=$(./ralph/fetch_issues.sh)
  if [[ -z "$issues" || "$issues" == "NO_ISSUES" ]]; then
    echo "No ready-for-agent unblocked tickets left. Done."
    exit 0
  fi

  commits=$(git log -n 5 --format="%h %s" --date=short)
  prompt=$(cat ralph/prompt.md)

  LOG="ralph/logs/afk-$(date +%Y%m%d-%H%M%S)-$i.log"
  LAST_MESSAGE="$LOG.last-message"
  echo "Log: $LOG"

  if ! codex exec "${MODEL_ARGS[@]+"${MODEL_ARGS[@]}"}" \
    --sandbox workspace-write \
    -c sandbox_workspace_write.network_access=true \
    --output-last-message "$LAST_MESSAGE" \
    "Previous commits:
$commits

Open ready-for-agent tickets:
$issues

$prompt" 2>&1 | tee "$LOG"; then
    echo "Codex failed. See $LOG" >&2
    exit 1
  fi

  result=$(cat "$LAST_MESSAGE")

  if [[ "$result" == *"<promise>NO MORE TASKS</promise>"* ]]; then
    echo "All AFK tasks complete."
    exit 0
  fi

  if [[ "$result" == *"ESCALATE:"* ]]; then
    echo "Agent asked for a human. Stopping." >&2
    exit 2
  fi
done

echo "Reached max iterations ($max). Some tickets may remain."
