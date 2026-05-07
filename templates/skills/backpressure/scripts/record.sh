#!/usr/bin/env bash
# Record that a backpressure round just completed. The
# pre-commit-quality-gate hook reads this to know whether the agent's
# evaluation is recent.
#
# Usage: record.sh <verdict> [rounds]
# verdict: ship | fix | rewrite
# rounds: integer, default 1

set -euo pipefail

verdict="${1:-ship}"
rounds="${2:-1}"

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
project_root="$(cd "$script_dir/../../../.." && pwd)"

mkdir -p "${project_root}/.claude/state"
ts="$(date +%s)"
# Use -P to resolve symlinks (e.g. macOS /tmp → /private/tmp) so the
# recorded cwd matches what pre-commit-quality-gate.sh sees.
cwd="$(pwd -P)"

# Cross-platform sha256.
sha256_of_stdin() {
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 | cut -d' ' -f1
  elif command -v sha256sum >/dev/null 2>&1; then
    sha256sum | cut -d' ' -f1
  else
    echo ""
  fi
}

diff_sha="$(git diff HEAD 2>/dev/null | sha256_of_stdin)"

# Atomic write: tmp + rename. A concurrent reader (the hook) sees the old
# file or the new file, never a partial write.
state_file="${project_root}/.claude/state/last-backpressure.json"
tmp_file="${state_file}.tmp.$$"

cat > "$tmp_file" <<EOF
{
  "timestamp": ${ts},
  "iso": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "verdict": "${verdict}",
  "rounds": ${rounds},
  "diff_sha": "${diff_sha}",
  "cwd": "${cwd}"
}
EOF
mv "$tmp_file" "$state_file"

echo "recorded: verdict=${verdict} rounds=${rounds} cwd=${cwd} sha=${diff_sha:0:8}"
