#!/usr/bin/env bash
# Shared helpers for hooks that gate `git commit`.
# Source this from hooks via:
#   source "$(dirname "${BASH_SOURCE[0]}")/lib/git-helpers.sh"
#
# Functions:
#   is_git_commit <cmd>          → exit 0 if the command is (or contains) a git-commit invocation, 1 otherwise
#   extract_git_C_path <cmd>     → echo the -C <path> argument if present (resolving via rev-parse --show-toplevel), else echo current pwd -P

# Detect git commit even when:
#   - `git -C <path> commit ...` (with config flags)
#   - `cd /repo && git commit -m x` (chained)
#   - `( cd /repo && git commit ) || true` (subshells, error-suppressed)
# False positives: only when a literal command-line ALSO contains a real
# `git commit` invocation, which is precisely when we want to fire.
is_git_commit() {
  local cmd="$1"
  # Split on shell separators (&&, ||, ;, |) — these always force a new command.
  local segments
  segments="$(printf '%s' "$cmd" | sed -E 's/(\&\&|\|\||;|\|)/\n/g')"
  local seg
  while IFS= read -r seg; do
    # Strip leading whitespace and common prefixes ((, $(, `).
    seg="${seg#"${seg%%[![:space:]]*}"}"
    case "$seg" in
      \(*) seg="${seg#\(}"; seg="${seg#"${seg%%[![:space:]]*}"}" ;;
      \$\(*) seg="${seg#\$\(}"; seg="${seg#"${seg%%[![:space:]]*}"}" ;;
      \`*) seg="${seg#\`}"; seg="${seg#"${seg%%[![:space:]]*}"}" ;;
    esac
    # First token must be `git` or end with `/git` (e.g. `/usr/local/bin/git`).
    case "$seg" in
      git|git\ *|*/git|*/git\ *) ;;
      *) continue ;;
    esac
    # Tokenize. Find the first non-flag token after `git`. That's the subcommand.
    local toks
    read -ra toks <<< "$seg"
    local i=1 subcommand=""
    while [[ $i -lt ${#toks[@]} ]]; do
      case "${toks[$i]}" in
        -C|-c) i=$((i + 2)) ;;          # consume flag + value
        --*) i=$((i + 1)) ;;            # other long flags (no value, or =value form)
        -*) i=$((i + 1)) ;;             # other short flags
        *) subcommand="${toks[$i]}"; break ;;
      esac
    done
    [[ "$subcommand" == "commit" ]] && return 0
  done <<< "$segments"
  return 1
}

# Extract the target repo root for a `git commit` invocation.
# - If the command uses `git -C <path>`, resolve to that repo's toplevel.
# - Otherwise, returns the current `pwd -P`.
# - If `-C <path>` is invalid (not a repo, doesn't exist), falls back to pwd.
extract_git_C_path() {
  local cmd="$1"
  local fallback
  fallback="$(pwd -P)"
  # Find first segment that's a git invocation.
  local segments
  segments="$(printf '%s' "$cmd" | sed -E 's/(\&\&|\|\||;|\|)/\n/g')"
  local seg
  while IFS= read -r seg; do
    seg="${seg#"${seg%%[![:space:]]*}"}"
    case "$seg" in
      git|git\ *|*/git|*/git\ *) ;;
      *) continue ;;
    esac
    local toks
    read -ra toks <<< "$seg"
    local i=1
    while [[ $i -lt ${#toks[@]} ]]; do
      if [[ "${toks[$i]}" == "-C" && $((i + 1)) -lt ${#toks[@]} ]]; then
        local raw="${toks[$((i + 1))]}"
        # Strip surrounding quotes if present (already-tokenized input shouldn't have them, but defensive).
        raw="${raw#\"}"; raw="${raw%\"}"
        raw="${raw#\'}"; raw="${raw%\'}"
        local resolved
        if resolved="$(cd "$raw" 2>/dev/null && git rev-parse --show-toplevel 2>/dev/null)"; then
          if [[ -n "$resolved" ]]; then
            echo "$resolved"
            return 0
          fi
        fi
        # -C path is invalid — fall through to fallback.
        break
      fi
      case "${toks[$i]}" in
        -c) i=$((i + 2)) ;;
        --*) i=$((i + 1)) ;;
        -*) i=$((i + 1)) ;;
        *) break ;;
      esac
    done
    break  # only inspect first git invocation
  done <<< "$segments"
  echo "$fallback"
}

# Cross-platform sha256 of stdin.
sha256_of_stdin() {
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 | cut -d' ' -f1
  elif command -v sha256sum >/dev/null 2>&1; then
    sha256sum | cut -d' ' -f1
  else
    # Fallback: empty (signals "no hash available"). Caller should treat as wildcard.
    echo ""
  fi
}
