#!/usr/bin/env bash
# audit.sh — read-only audit of an existing harness against the pattern catalog.
#
# Usage:
#   bash audit.sh [target-dir]   (defaults to .)
#
# Output: HARNESS-AUDIT.md in target-dir, plus a summary on stdout.
#
# Does NOT modify anything except writing HARNESS-AUDIT.md.

set -euo pipefail

target="${1:-.}"
target="$(cd "$target" && pwd -P)"

if [[ ! -d "$target" ]]; then
  echo "error: $target is not a directory" >&2
  exit 1
fi

audit_file="$target/HARNESS-AUDIT.md"

# Helper: check presence + emit a checklist line.
check() {
  local label="$1" file="$2"
  if [[ -e "$target/$file" ]]; then
    echo "- [x] ✅ $label — \`$file\`"
    return 0
  else
    echo "- [ ] ❌ $label — missing \`$file\`"
    return 1
  fi
}

# Helper: check that a hook is registered in settings.json (best effort).
check_hook_registered() {
  local label="$1" hook_name="$2"
  if [[ -f "$target/.claude/settings.json" ]] && grep -q "$hook_name" "$target/.claude/settings.json"; then
    echo "- [x] ✅ $label registered in settings.json"
  else
    echo "- [ ] ⚠️ $label not registered in settings.json"
  fi
}

{
  echo "# Harness audit — $(basename "$target")"
  echo ""
  echo "Generated $(date -u +%Y-%m-%dT%H:%M:%SZ) by \`bash harness-builder/scripts/audit.sh\`."
  echo ""
  echo "## Backbone (every harness needs these)"
  echo ""

  # Backbone checklist.
  pass=0; total=0
  echo "### Hooks"
  for h in enforce-author.sh pre-commit-quality-gate.sh codify-learnings.sh deadend-capture.sh codify-prompt.sh session-report.sh; do
    total=$((total + 1))
    if check "$h" ".claude/hooks/$h"; then pass=$((pass + 1)); fi
  done

  echo ""
  echo "### Skills"
  for s in backpressure clean codify-learnings propose-harness-change; do
    total=$((total + 1))
    if check "/$s" ".claude/skills/$s/SKILL.md"; then pass=$((pass + 1)); fi
  done

  echo ""
  echo "### Agents"
  for a in user-perspective-evaluator.md learnings-extractor.md; do
    total=$((total + 1))
    if check "$a" ".claude/agents/$a"; then pass=$((pass + 1)); fi
  done

  echo ""
  echo "### Backpressure scripts"
  total=$((total + 1))
  if check "snapshot.sh" ".claude/skills/backpressure/scripts/snapshot.sh"; then pass=$((pass + 1)); fi
  total=$((total + 1))
  if check "record.sh" ".claude/skills/backpressure/scripts/record.sh"; then pass=$((pass + 1)); fi

  echo ""
  echo "### Memory"
  total=$((total + 1))
  if check "MEMORY.md" "memory/MEMORY.md"; then pass=$((pass + 1)); fi

  echo ""
  echo "### Hook registration in settings.json"
  if [[ -f "$target/.claude/settings.json" ]]; then
    for h in enforce-author pre-commit-quality-gate codify-learnings deadend-capture session-report; do
      check_hook_registered "$h" "$h"
    done
  else
    echo "- [ ] ❌ \`.claude/settings.json\` missing — no hooks registered"
  fi

  backbone_pass=$pass
  backbone_total=$total

  echo ""
  echo "## Coding-harness extensions"
  echo ""
  cpass=0; ctotal=0
  for h in complexity-gate.sh doc-bloat-gate.sh; do
    ctotal=$((ctotal + 1))
    if check "$h" ".claude/hooks/$h"; then cpass=$((cpass + 1)); fi
  done

  echo ""
  echo "## Research-harness extensions (✅ if installed; ❌ if not — install only if you have a research workload)"
  echo ""
  for h in budget-gate.sh budget-reconcile.sh stuck-detector.sh stage-inject.sh load-relevant-deadends.sh; do
    if [[ -e "$target/.claude/hooks/$h" ]]; then
      echo "- [x] ✅ $h"
    else
      echo "- [ ] (n/a unless research) $h"
    fi
  done
  for s in autopilot queue-refill post-run-review onboard; do
    if [[ -e "$target/.claude/skills/$s/SKILL.md" ]]; then
      echo "- [x] ✅ /$s skill"
    else
      echo "- [ ] (n/a unless research) /$s skill"
    fi
  done

  echo ""
  echo "## State + lifecycle"
  if [[ -d "$target/.claude/state" ]]; then
    echo "- [x] ✅ \`.claude/state/\` exists"
    if [[ -f "$target/.claude/state/last-backpressure.json" ]]; then
      echo "  - last-backpressure recorded: $(cat "$target/.claude/state/last-backpressure.json" | jq -r '.iso // .timestamp' 2>/dev/null || echo unknown)"
    fi
    if [[ -f "$target/.claude/state/bypass-log.jsonl" ]]; then
      bypass_count="$(wc -l < "$target/.claude/state/bypass-log.jsonl" 2>/dev/null || echo 0)"
      echo "  - bypass log: $bypass_count entries (review for patterns)"
    fi
  else
    echo "- [ ] ⚠️ \`.claude/state/\` missing — hooks won't have a place to record"
  fi

  echo ""
  echo "## Memory growth"
  if [[ -f "$target/memory/learnings.jsonl" ]]; then
    echo "- learnings: $(wc -l < "$target/memory/learnings.jsonl") entries"
  else
    echo "- learnings: 0 entries (no [LEARN] blocks captured yet)"
  fi
  if [[ -f "$target/memory/dead-ends.jsonl" ]]; then
    echo "- dead-ends: $(wc -l < "$target/memory/dead-ends.jsonl") entries"
  else
    echo "- dead-ends: 0 entries"
  fi

  echo ""
  echo "## Summary"
  echo ""
  echo "Backbone: $backbone_pass / $backbone_total patterns present."
  if [[ "$backbone_pass" -lt "$backbone_total" ]]; then
    echo ""
    echo "Backbone gaps mean the harness can't fulfill its core promise (autonomy + quality + capture). Install missing items via \`bash harness-builder/scripts/scaffold.sh\` (use --force to overwrite) or \`/propose-harness-change\` for piecemeal additions."
  fi

  if [[ -f "$target/.claude/hooks/complexity-gate.sh" ]]; then
    echo ""
    echo "Coding-harness extensions: $cpass / $ctotal."
  fi

  echo ""
  echo "## Recommendation"
  echo ""
  if [[ "$backbone_pass" -eq "$backbone_total" ]]; then
    echo "Backbone is complete. Consider adding the optional patterns relevant to your workload (see \`references/pattern-catalog.md\` in this skill)."
  elif [[ "$backbone_pass" -gt 8 ]]; then
    echo "Backbone is mostly there but has gaps. Address the ❌ items above. They're cheap to install — see the \`templates/\` directory for canonical implementations."
  else
    echo "Backbone is incomplete. The harness is unlikely to enforce its conventions. Run \`bash harness-builder/scripts/scaffold.sh ... --force\` to scaffold from canonical templates, OR install the missing pieces via \`/propose-harness-change\`."
  fi
} > "$audit_file"

echo "audit written to: $audit_file"
echo ""
tail -30 "$audit_file"
