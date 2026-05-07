#!/usr/bin/env bash
# Snapshot the current change set into a single markdown file the
# user-perspective-evaluator subagent can consume in one read.
#
# Output: <project-root>/.claude/state/backpressure-snapshot-<unix>.md
# Prints the path on stdout.

set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
project_root="$(cd "$script_dir/../../../.." && pwd)"

ts="$(date +%s)"
out="${project_root}/.claude/state/backpressure-snapshot-${ts}.md"
mkdir -p "${project_root}/.claude/state"

# Self-prune: keep only the 5 most recent snapshots.
ls -1t "${project_root}/.claude/state/"backpressure-snapshot-*.md 2>/dev/null \
  | tail -n +6 \
  | xargs -I {} rm -f {} 2>/dev/null || true

cwd="$(pwd)"
repo_label="$(basename "$cwd")"

{
  echo "# Backpressure snapshot — $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo ""
  echo "**Cwd at snapshot time:** \`${cwd}\` (repo: \`${repo_label}\`)"
  echo ""
  echo "## Active plan goal"
  plan_file="$(find "${project_root}/plans" -maxdepth 1 -name '*.md' -type f 2>/dev/null | head -1)"
  if [[ -n "$plan_file" && -f "$plan_file" ]]; then
    head -40 "$plan_file"
  fi
  echo ""
  echo "## Files touched (git status — staged + unstaged)"
  echo ''
  echo '```'
  git status --short 2>/dev/null || echo "(not a git repo)"
  echo '```'
  echo ""
  echo "## Diff (staged only — what's about to be committed)"
  echo ''
  echo '```diff'
  git diff --cached 2>/dev/null | head -2000 || true
  echo '```'
  echo ""
  echo "## Diff (unstaged — for awareness)"
  echo ''
  echo '```diff'
  git diff 2>/dev/null | head -2000 || true
  echo '```'
} > "$out"

echo "$out"
