#!/usr/bin/env bash
# PreToolUse hook (matcher: Bash). Cognitive-complexity gate on staged
# source files at commit time. Coding-harness only.
#
# Cognitive (not cyclomatic) penalizes nesting — the failure mode coding
# agents most commonly fall into. SonarSource pioneered the metric.
#
# Coverage:
#   *.py       → complexipy   (threshold 8)
#   *.go       → gocognit     (threshold 10)  [skips _test.go]
#   *.ts/.tsx/.js/.jsx → eslint-plugin-sonarjs cognitive-complexity (15)
#                        [skips .test.* and .spec.*]
#
# Missing tool → one-time advisory + skip that language (fail-open per language).
#
# Bypass: shared marker file with pre-commit-quality-gate.
#   echo "<reason>" > <project-root>/.claude/state/bypass-next
#
# Exit codes:
#   0 = allow
#   2 = block

set -uo pipefail
trap 'exit 0' ERR

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
project_root="$(cd "$script_dir/../.." && pwd -P)"
# shellcheck source=lib/git-helpers.sh
[[ -f "$script_dir/lib/git-helpers.sh" ]] && source "$script_dir/lib/git-helpers.sh" || exit 0

input="$(cat)"

if ! command -v jq >/dev/null 2>&1; then
  exit 0
fi

cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null || echo "")"
[[ -z "$cmd" ]] && exit 0
is_git_commit "$cmd" || exit 0

if [[ -f "${project_root}/.claude/state/bypass-next" ]]; then
  exit 0  # pre-commit-quality-gate consumes the marker
fi

target_cwd="$(extract_git_C_path "$cmd")"

notice() {
  local key="$1" body="$2"
  local notice_file="${project_root}/.claude/state/complexity-notice-${key}"
  if [[ ! -f "$notice_file" ]]; then
    mkdir -p "${project_root}/.claude/state"
    touch "$notice_file"
    echo "$body" >&2
  fi
}

staged_py="$(cd "$target_cwd" 2>/dev/null && git diff --cached --name-only --diff-filter=ACMR 2>/dev/null \
  | grep -E '\.py$' | grep -vE '(^|/)tests?(/|$)' | grep -vE '_test\.py$' || true)"
staged_go="$(cd "$target_cwd" 2>/dev/null && git diff --cached --name-only --diff-filter=ACMR 2>/dev/null \
  | grep -E '\.go$' | grep -vE '_test\.go$' || true)"
staged_ts="$(cd "$target_cwd" 2>/dev/null && git diff --cached --name-only --diff-filter=ACMR 2>/dev/null \
  | grep -E '\.(ts|tsx|js|jsx)$' | grep -vE '\.(test|spec)\.' | grep -vE '(^|/)tests?(/|$)' || true)"

if [[ -z "$staged_py$staged_go$staged_ts" ]]; then
  exit 0
fi

violations=""

# -------- Python: complexipy --------
if [[ -n "$staged_py" ]]; then
  py_runner=""
  if [[ -f "${target_cwd}/pyproject.toml" ]] && command -v uv >/dev/null 2>&1; then
    if (cd "$target_cwd" && uv run --quiet complexipy --version >/dev/null 2>&1); then
      py_runner="uv_complexipy"
    fi
  fi
  if [[ -z "$py_runner" ]] && command -v complexipy >/dev/null 2>&1; then
    py_runner="complexipy"
  fi

  if [[ -z "$py_runner" ]]; then
    notice "complexipy" "advisory: complexipy not installed; Python complexity check skipped. Install: cd ${target_cwd} && uv add --dev complexipy (or: pipx install complexipy). Tune off: touch .claude/state/complexity-notice-complexipy."
  else
    if [[ "$py_runner" == "uv_complexipy" ]]; then
      py_out="$(cd "$target_cwd" && echo "$staged_py" | xargs uv run --quiet complexipy -c -ll 8 -o text 2>&1 || true)"
    else
      py_out="$(cd "$target_cwd" && echo "$staged_py" | xargs complexipy -c -ll 8 -o text 2>&1 || true)"
    fi
    py_violations="$(printf '%s\n' "$py_out" | grep -iE 'function .* has a complexity of [0-9]+|exceeds the maximum' || true)"
    if [[ -n "$py_violations" ]]; then
      violations+="### Python (complexipy, threshold 8)\n${py_violations}\n\n"
    fi
  fi
fi

# -------- Go: gocognit --------
if [[ -n "$staged_go" ]]; then
  if ! command -v gocognit >/dev/null 2>&1; then
    notice "gocognit" "advisory: gocognit not installed; Go complexity check skipped. Install: go install github.com/uudashr/gocognit/cmd/gocognit@latest. Tune off: touch .claude/state/complexity-notice-gocognit."
  else
    go_violations=""
    while IFS= read -r f; do
      [[ -z "$f" ]] && continue
      out="$(cd "$target_cwd" && gocognit -over 10 "$f" 2>&1 || true)"
      [[ -n "$out" ]] && go_violations+="${out}\n"
    done <<< "$staged_go"
    if [[ -n "$go_violations" ]]; then
      violations+="### Go (gocognit, threshold 10)\n${go_violations}\n"
    fi
  fi
fi

# -------- TypeScript/JavaScript: eslint + sonarjs --------
if [[ -n "$staged_ts" ]]; then
  if ! (cd "$target_cwd" && npx --no-install eslint --version >/dev/null 2>&1); then
    notice "eslint" "advisory: eslint not installed locally; TS/JS complexity check skipped. Install: cd ${target_cwd} && pnpm add -D eslint eslint-plugin-sonarjs (or npm/yarn). Tune off: touch .claude/state/complexity-notice-eslint."
  elif ! (cd "$target_cwd" && [[ -d node_modules/eslint-plugin-sonarjs ]] || npx --no-install eslint --print-config /dev/null 2>/dev/null | grep -q sonarjs); then
    notice "sonarjs" "advisory: eslint-plugin-sonarjs not installed; TS/JS complexity check skipped. Install: cd ${target_cwd} && pnpm add -D eslint-plugin-sonarjs. Tune off: touch .claude/state/complexity-notice-sonarjs."
  else
    ts_files_args=()
    while IFS= read -r f; do
      [[ -z "$f" ]] && continue
      ts_files_args+=("$f")
    done <<< "$staged_ts"
    ts_out="$(cd "$target_cwd" && npx --no-install eslint \
      --no-eslintrc \
      --plugin sonarjs \
      --rule 'sonarjs/cognitive-complexity: [error, 15]' \
      --format=stylish \
      "${ts_files_args[@]}" 2>&1 || true)"
    ts_violations="$(printf '%s\n' "$ts_out" | grep -iE 'cognitive-complexity|sonarjs' || true)"
    if [[ -n "$ts_violations" ]]; then
      violations+="### TS/JS (eslint-plugin-sonarjs, threshold 15)\n${ts_violations}\n"
    fi
  fi
fi

if [[ -n "$violations" ]]; then
  cat >&2 <<EOF
BLOCKED: complexity-gate caught high-cognitive-complexity code in staged files.

Cognitive complexity penalizes nested control flow — the failure mode AI
coding agents most commonly fall into. Refactor toward smaller, flatter,
single-purpose functions before committing.

$(printf '%b' "$violations")

If a violation is genuinely fine (e.g., a state machine that has to be a
switch with all cases), bypass with:
  echo "<reason>" > ${project_root}/.claude/state/bypass-next
and re-issue. The bypass covers backpressure + complexity for one commit.
EOF
  exit 2
fi

exit 0
