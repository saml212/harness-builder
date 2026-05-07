#!/usr/bin/env bash
# Stop hook. Companion to codify-learnings.sh + deadend-capture.sh.
#
# After a session ends, if the session was substantive, prompt the
# agent to invoke /codify-learnings as the next deliberate step. This
# closes the self-improvement loop without depending on the agent
# remembering.
#
# "Substantive" heuristic: the session changed >50 lines, OR captured
# at least one [LEARN] or [DEAD-END] block.
#
# Exit codes:
#   0 = always

set -uo pipefail
trap 'exit 0' ERR

diff_lines="$(git diff HEAD --shortstat 2>/dev/null | grep -oE '[0-9]+ insertions|[0-9]+ deletions' | grep -oE '[0-9]+' | awk '{s+=$1} END {print s+0}' || echo 0)"

learn_recent=0
deadend_recent=0
if [[ -f memory/learnings.jsonl ]]; then
  recent="$(find memory/learnings.jsonl -mmin -30 2>/dev/null || true)"
  if [[ -n "$recent" ]]; then
    learn_recent="$(wc -l < memory/learnings.jsonl 2>/dev/null || echo 0)"
  fi
fi
if [[ -f memory/dead-ends.jsonl ]]; then
  recent="$(find memory/dead-ends.jsonl -mmin -30 2>/dev/null || true)"
  if [[ -n "$recent" ]]; then
    deadend_recent="$(wc -l < memory/dead-ends.jsonl 2>/dev/null || echo 0)"
  fi
fi

substantive=0
if [[ "${diff_lines:-0}" -gt 50 ]]; then substantive=1; fi
if [[ "${learn_recent:-0}" -gt 0 || "${deadend_recent:-0}" -gt 0 ]]; then substantive=1; fi

if [[ "$substantive" -eq 1 ]]; then
  cat <<EOF
Stop-time reminder: this session was substantive (>50 lines changed
and/or learnings captured). Before the conversation ends, invoke:

  /codify-learnings

This launches the learnings-extractor subagent which scans the
transcript and proposes concrete deltas to apply back into the harness
(skills, hooks, refs, memory). Without it, what you learned in this
session decays.

If the session truly had nothing worth codifying, say so explicitly
so the user knows it was considered.
EOF
fi

exit 0
