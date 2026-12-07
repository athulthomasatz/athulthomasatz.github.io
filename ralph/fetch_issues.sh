#!/bin/bash
# Adapted from Cryptic-Plan/Patbook-Bank_statement_analysis (MIT).
# Fetch open, unblocked executable tickets as a single text blob.
# Parent specs are excluded: executable tickets contain a "What to build" section.
# Prints NO_ISSUES (and exits 0) when there is nothing to work on.

set -euo pipefail

list=$(gh issue list --state open --label ready-for-agent \
  --json number,title,body --jq '.[] | select(.body | contains("## What to build")) | [.number, .title] | @tsv')

if [[ -z "$list" ]]; then
  echo "NO_ISSUES"
  exit 0
fi

out=""
while IFS=$'\t' read -r number title; do
  # Native GitHub issue dependencies: open blockers only. 0 => startable.
  blockers=$(gh api "repos/{owner}/{repo}/issues/$number" \
    --jq '.issue_dependencies_summary.blocked_by // 0')
  if [[ "$blockers" -gt 0 ]]; then
    echo "Skipping #$number ($title) — blocked by $blockers open issue(s)" >&2
    continue
  fi
  body=$(gh issue view "$number" --json body --jq .body)
  out+="--- Issue #$number: $title
$body

"
done <<< "$list"

if [[ -z "$out" ]]; then
  echo "NO_ISSUES"
else
  printf '%s' "$out"
fi
