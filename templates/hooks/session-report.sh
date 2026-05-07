#!/usr/bin/env bash
# SessionStart hook.
# Emits a short orientation to stdout — the runtime injects stdout into
# the model's context window at session start. Keep it tight: a fresh
# agent should be able to start working in <60 seconds of read.
#
# Output:
#   - Pointer to docs/handoff.md as the FIRST read (if it exists).
#   - Recent learnings (last 5 entries from memory/learnings.jsonl).
#   - Recent dead-ends (last 3 entries from memory/dead-ends.jsonl).
#   - Live status of the active plan from docs/status.md (in-progress rows).
#
# Exit codes:
#   0 = always (don't fail SessionStart on this).

set -euo pipefail

cat <<'EOF'
=== session-report ===

Conventions (non-negotiable):
  - Author: human author on every commit. NO AI trailers. No --no-verify. No --amend.
  - Sub-agents: cascade, one at a time, never parallel.
  - Backpressure: after non-trivial changes, invoke /backpressure (subagent
    evaluates as the user) before declaring done.
  - Docs: update existing, do not create new docs unless truly novel.
  - Clean: about AI-slop reduction — simplify, cut code, dedupe.

EOF

# First reads, if a docs/ tree exists.
if [[ -d docs ]]; then
  echo "First reads, in order:"
  for f in docs/handoff.md docs/architecture.md docs/status.md docs/decisions.md; do
    [[ -f "$f" ]] && echo "  - $f"
  done
  echo ""
fi

# Recent learnings.
if [[ -f memory/learnings.jsonl ]]; then
  echo "Recent learnings:"
  tail -5 memory/learnings.jsonl 2>/dev/null | jq -r '"  - " + (.body | gsub("\\n"; " "))' 2>/dev/null || true
  echo ""
fi

# Recent dead-ends.
if [[ -f memory/dead-ends.jsonl ]]; then
  echo "Recent dead-ends (don't retry):"
  tail -3 memory/dead-ends.jsonl 2>/dev/null | jq -r '"  - " + (.body | gsub("\\n"; " "))' 2>/dev/null || true
  echo ""
fi

# Active status (in-progress rows from status.md — table rows only).
if [[ -f docs/status.md ]]; then
  in_progress="$(grep -E '^\| .* 🚧' docs/status.md 2>/dev/null || true)"
  if [[ -n "$in_progress" ]]; then
    echo "In flight right now:"
    echo "$in_progress" | sed 's/^/  /'
    echo ""
  fi
fi

exit 0
