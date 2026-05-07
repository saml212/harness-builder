#!/usr/bin/env bash
# PreToolUse hook (matcher: Bash). STRICT BY DEFAULT.
#
# Blocks `git commit` unless backpressure was run on the current diff.
# Without this, the backpressure skill becomes optional, and agents skip it.
#
# Bypass: create `.claude/state/bypass-next` (relative to project root)
# with a one-line reason. The file is consumed (deleted) by this hook,
# logged to .claude/state/bypass-log.jsonl, and the commit allowed.
#
# Trivial-commit allowance: if the diff is <5 lines OR is markdown-only
# in docs/, the hook allows without backpressure.
#
# Exit codes:
#   0 = allow
#   2 = block (with stderr message)

set -uo pipefail
trap 'exit 0' ERR

if ! command -v jq >/dev/null 2>&1; then
  exit 0
fi

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
project_root="$(cd "$script_dir/../.." && pwd -P)"
# shellcheck source=lib/git-helpers.sh
[[ -f "$script_dir/lib/git-helpers.sh" ]] && source "$script_dir/lib/git-helpers.sh" || exit 0

input="$(cat)"
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null || echo "")"

[[ -z "$cmd" ]] && exit 0
is_git_commit "$cmd" || exit 0

# Resolve the target repo (handles `git -C <path> commit`).
target_cwd="$(extract_git_C_path "$cmd")"

# Bypass via marker file (set out-of-band before the commit).
bypass_file="${project_root}/.claude/state/bypass-next"
if [[ -f "$bypass_file" ]]; then
  reason="$(head -c 240 "$bypass_file" | tr '\n' ' ')"
  ts="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  printf '{"timestamp":"%s","reason":"%s","cwd":"%s"}\n' "$ts" "$reason" "$target_cwd" \
    >> "${project_root}/.claude/state/bypass-log.jsonl"
  rm -f "$bypass_file"
  echo "advisory: backpressure bypass consumed (reason: $reason). don't make this a habit." >&2
  exit 0
fi

# Compute the diff for the target cwd.
diff_lines="$(cd "$target_cwd" 2>/dev/null && git diff HEAD --shortstat 2>/dev/null | grep -oE '[0-9]+ insertions|[0-9]+ deletions' | grep -oE '[0-9]+' | awk '{s+=$1} END {print s+0}' || echo 0)"

# Trivial-commit allowance: <5 lines.
if [[ "${diff_lines:-0}" -lt 5 ]]; then
  exit 0
fi

# Markdown-only in docs/ → allow.
non_md_docs="$(cd "$target_cwd" 2>/dev/null && git diff HEAD --name-only 2>/dev/null | grep -vE '^docs/.*\.md$' | grep -vE '^$' || true)"
if [[ -z "$non_md_docs" ]]; then
  exit 0
fi

# Check backpressure state.
state_file="${project_root}/.claude/state/last-backpressure.json"
if [[ ! -f "$state_file" ]]; then
  cat >&2 <<EOF
BLOCKED: no record of /backpressure on this change (target: ${target_cwd}).

Before committing, you MUST invoke the backpressure skill:
  1. cd ${target_cwd} && bash ${project_root}/.claude/skills/backpressure/scripts/snapshot.sh
  2. Launch the user-perspective-evaluator subagent (Agent tool,
     subagent_type=Explore) — see .claude/agents/user-perspective-evaluator.md
  3. Iterate until the verdict is "ship".
  4. cd ${target_cwd} && bash ${project_root}/.claude/skills/backpressure/scripts/record.sh ship <rounds>
  5. Re-attempt the commit.

If this commit is genuinely too trivial for backpressure (rare),
echo "<reason>" > ${project_root}/.claude/state/bypass-next
and re-issue. The bypass is logged.
EOF
  exit 2
fi

last_ts="$(jq -r '.timestamp // 0' "$state_file" 2>/dev/null || echo 0)"
last_sha="$(jq -r '.diff_sha // empty' "$state_file" 2>/dev/null || echo "")"
last_cwd="$(jq -r '.cwd // empty' "$state_file" 2>/dev/null || echo "")"
verdict="$(jq -r '.verdict // empty' "$state_file" 2>/dev/null || echo "")"
now_ts="$(date +%s)"
age=$((now_ts - last_ts))
current_sha="$(cd "$target_cwd" 2>/dev/null && git diff HEAD 2>/dev/null | sha256_of_stdin)"

if [[ "$verdict" != "ship" ]]; then
  echo "BLOCKED: last backpressure verdict is '$verdict', not 'ship'. iterate to ship before committing, or set bypass-next with a reason." >&2
  exit 2
fi

last_cwd_norm="$(printf '%s' "$last_cwd" | tr '[:upper:]' '[:lower:]')"
target_cwd_norm="$(printf '%s' "$target_cwd" | tr '[:upper:]' '[:lower:]')"
if [[ -n "$last_cwd" && "$last_cwd_norm" != "$target_cwd_norm" ]]; then
  echo "BLOCKED: last backpressure was for cwd='${last_cwd}'; this commit targets '${target_cwd}'. re-record from the right cwd." >&2
  exit 2
fi

# If we have no sha (sha256_of_stdin returned empty), skip the diff-sha check.
if [[ -n "$current_sha" && "$last_sha" != "$current_sha" ]]; then
  echo "BLOCKED: backpressure was run on a different diff (diff has changed since last eval). re-run from cwd ${target_cwd}, or bypass with reason." >&2
  exit 2
fi

if (( age > 1800 )); then
  echo "BLOCKED: last backpressure was $((age / 60))m ago. re-run on current diff, or bypass with reason." >&2
  exit 2
fi

exit 0
