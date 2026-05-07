#!/usr/bin/env bash
# Stop hook. Companion to codify-learnings.sh.
# Scans the recent transcript for [DEAD-END] blocks and appends to
# `memory/dead-ends.jsonl` (resolved relative to the project root).
#
# Format:
#   [DEAD-END]
#   <freeform — what direction was tried, what failed, why future agents shouldn't retry>
#   [/DEAD-END]
#
# Exit codes:
#   0 = always

set -uo pipefail
trap 'exit 0' ERR

if ! command -v jq >/dev/null 2>&1; then
  exit 0
fi

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
project_root="$(cd "$script_dir/../.." && pwd -P)"

input="$(cat)"
transcript_path="$(printf '%s' "$input" | jq -r '.transcript_path // empty' 2>/dev/null || echo "")"

if [[ -z "$transcript_path" || ! -f "$transcript_path" ]]; then
  exit 0
fi

transcript_size="$(wc -c < "$transcript_path" 2>/dev/null || echo 0)"
if (( transcript_size > 10485760 )); then
  trimmed="$(mktemp)"
  tail -c 10485760 "$transcript_path" > "$trimmed" 2>/dev/null || { rm -f "$trimmed"; exit 0; }
  transcript_path="$trimmed"
  trap 'rm -f "$trimmed"; exit 0' EXIT
fi

last_assistant_text="$(
  jq -rR 'fromjson? | select(.role == "assistant") | .content[]? | select(.type == "text") | .text' "$transcript_path" 2>/dev/null \
    | tail -200 || true
)"

if [[ -z "$last_assistant_text" ]]; then
  exit 0
fi

mkdir -p "$project_root/memory"
out_file="$project_root/memory/dead-ends.jsonl"
ts="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

in_block=0
body=""
while IFS= read -r line; do
  case "$line" in
    "[DEAD-END]"*) in_block=1; body="" ;;
    "[/DEAD-END]"*)
      if (( in_block == 1 )); then
        encoded_body="$(printf '%s' "$body" | jq -Rs . 2>/dev/null || echo '""')"
        printf '{"timestamp":"%s","body":%s}\n' "$ts" "$encoded_body" >> "$out_file"
      fi
      in_block=0
      body=""
      ;;
    *)
      if (( in_block == 1 )); then
        if [[ -z "$body" ]]; then
          body="$line"
        else
          body="$body"$'\n'"$line"
        fi
      fi
      ;;
  esac
done <<< "$last_assistant_text"

exit 0
