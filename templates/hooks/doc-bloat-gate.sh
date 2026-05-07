#!/usr/bin/env bash
# PreToolUse hook (matchers: Write|Edit). Anti-bloat protection on docs/.
# When the agent tries to create a NEW file in docs/ (Write tool, file
# doesn't exist yet), warn loudly that the default is to update an
# existing doc, not add a new one. Soft-block: emit guidance to stderr,
# allow the create only if the agent confirms by re-issuing.
#
# Strict-block via DOC_BLOAT_STRICT=1.
#
# Exit codes:
#   0 = allow
#   2 = block (strict mode)

set -uo pipefail
trap 'exit 0' ERR

if ! command -v jq >/dev/null 2>&1; then
  exit 0
fi

input="$(cat)"
tool="$(printf '%s' "$input" | jq -r '.tool_name // empty' 2>/dev/null || echo "")"
file_path="$(printf '%s' "$input" | jq -r '.tool_input.file_path // empty' 2>/dev/null || echo "")"

case "$tool" in
  Write|Edit) ;;
  *) exit 0 ;;
esac

case "$file_path" in
  */docs/*.md|docs/*.md) ;;
  *) exit 0 ;;
esac

if [[ -f "$file_path" ]]; then
  exit 0
fi

echo "advisory: creating a new doc in docs/. default is to UPDATE an existing doc — see:" >&2
ls docs/*.md 2>/dev/null | sed 's/^/  - /' >&2
echo "if a new doc is genuinely needed, re-issue the Write and it will go through. otherwise prefer extending an existing doc." >&2

if [[ "${DOC_BLOAT_STRICT:-0}" == "1" ]]; then
  exit 2
fi

exit 0
