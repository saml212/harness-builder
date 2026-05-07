---
name: harness-builder
description: Bootstrap or audit a Claude Code (or Codex) harness that lets one LLM agent work autonomously for hours with high-quality, backpressured output. Distilled from production harnesses for coding, research, and hybrid workflows. Use when starting a new project, when an existing harness lacks enforcement, or when migrating between substrates.
---

# /harness-builder

Goal: produce a harness in which **a fresh LLM agent can land, get oriented in <60s, work for hours unsupervised, capture what it learns, refuse to ship slop, and improve the harness it inherits.** Everything below serves that.

## When to invoke

- Starting a new project that will host autonomous agent work — `/harness-builder` in a fresh repo.
- Auditing an existing harness for gaps — `bash scripts/audit.sh <repo>`.
- Refactoring an over-grown harness — run with `/clean` after.
- Migrating between substrates — manual port via `references/harness-types.md` (substrate=codex auto-gen is v2).

Do NOT invoke if:
- Repo isn't going to host agent work. Use a normal CLAUDE.md + linter; you don't need a harness.
- You want one-off automation. Write a hook directly.
- The harness already exists and works. Run `--audit` first; only scaffold if audit reveals gaps.

## Cross-cutting principles (every harness this skill produces enforces these)

1. **Programmatic > remembered.** If it matters, it's a hook. CLAUDE.md is the *why*; hooks are the *what*. Test: for every rule, ask "what hook makes this non-bypassable?"
2. **Fresh-context evaluation > self-evaluation.** Backpressure invokes a subagent with no orchestrator context to grade the diff. Self-grading drifts on long horizons.
3. **Capture continuously, codify deliberately.** `[LEARN]`/`[DEAD-END]` Stop-hook capture is passive; `/codify-learnings` is active. Two phases.
4. **Cascade subagents, never parallel.** One at a time, each informed by the previous. Parallel subagents compound hallucinations.
5. **Substrate-portable means scripts+schema, not prompts.** Patterns live in shell + Python + SQLite. Only invocation surface (slash vs NL) is substrate-specific.

See `references/principles.md` for the full reasoning.

## Procedure

### 1. Classify (4 questions)

Ask the user (or default if `--quick`):

| Question | Options | Default | Drives |
|---|---|---|---|
| **Type?** | `coding` (you ship code) / `research` (you run experiments) / `hybrid` | `coding` | Which patterns get installed (calibration + budget gate are research-only; complexity gate is coding-only) |
| **Substrate?** | `claude-code` / `codex` / `both` | `claude-code` | Which config file (CLAUDE.md vs AGENTS.md), hook format (settings.json vs hooks.json), invocation syntax (slash vs NL) |
| **Long-running autonomous?** | `yes` (overnight runs, autopilot loops) / `no` (interactive sessions only) | `no` | If yes, install autopilot loop, ZCM (Zero-Cost Monitor), stuck-detector, budget reconcile |
| **Enforcement appetite?** | `blocking` / `advisory` | `blocking` | Hooks fail closed (recommended) or warn-only |

The full question→pattern lookup is in `references/harness-types.md`.

### 2. Emit `HARNESS-PLAN.md` at the target repo root

A persistent record of *what was decided and why*. Use `templates/HARNESS-PLAN.md` as the skeleton. Fill in:
- Classification (the 4 answers)
- Pattern checklist (✅ installing now, 🔜 follow-up via `/propose-harness-change`, ❌ not applicable)
- The 5 cross-cutting principles, each with the file/hook that enforces it in this harness

### 3. Scaffold the minimum-viable harness

Run `bash scripts/scaffold.sh <target-dir> <type> <substrate>`. It copies from `templates/`:

**Always installed (the load-bearing core):**
- `CLAUDE.md` — the process doc
- `.claude/settings.json` — registers hooks
- `.claude/hooks/{enforce-author,pre-commit-quality-gate,codify-learnings,deadend-capture,session-report,codify-prompt}.sh`
- `.claude/hooks/lib/git-helpers.sh` — shared `is_git_commit` / `extract_git_C_path` helpers
- `.claude/skills/backpressure/{SKILL.md,scripts/{snapshot,record}.sh}` — the load-bearing skill
- `.claude/skills/clean/SKILL.md` — slop reduction
- `.claude/skills/codify-learnings/SKILL.md` — session-end loop closer
- `.claude/skills/propose-harness-change/SKILL.md` — generator/verifier/updater for harness self-improvement
- `.claude/agents/user-perspective-evaluator.md` — fresh-context evaluator
- `.claude/agents/learnings-extractor.md` — fresh-context learnings synth
- `memory/MEMORY.md` — the index

**Type=coding adds:**
- `.claude/hooks/complexity-gate.sh` — cognitive-complexity threshold per language (Python ≤8, Go ≤10, TS/JS ≤15)
- `.claude/hooks/doc-bloat-gate.sh` — warns on new docs/*.md creation

**Type=research adds (🔜 in v1; manual install — see pattern-catalog.md):**
- Budget gate + reconcile loop
- Stuck-detector
- Autopilot loop
- Hypothesis-calibration schema

**Substrate=codex translates (🔜 in v1; manual port via `references/harness-types.md`):**
- `CLAUDE.md` → `AGENTS.md`
- `.claude/` → `.codex/`
- `settings.json` → `hooks.json`
- Slash invocations → `$skill` / NL phrases

### 4. Dogfood (mandatory; do not skip)

The new harness is theatre until exercised. Run from the target repo:

```bash
cd <target-dir>
claude   # SessionStart hook fires; the orientation should print
```

Then in the session (or, to test outside Claude Code, pipe JSON-shaped
hook input via stdin per `.claude/settings.json`):

1. Type a turn that includes a `[LEARN]` block. End the turn. Verify `memory/learnings.jsonl` got the entry.
2. Edit any file. Attempt `git commit -m "test"`. The pre-commit hook should BLOCK with "no record of /backpressure on this change."
3. Invoke `/backpressure`. Iterate to ship verdict. `bash .claude/skills/backpressure/scripts/record.sh ship 1`.
4. Re-attempt the commit. Should succeed.
5. If type=coding: write an intentionally over-complex function (4+ levels of nesting). Stage + attempt commit. Complexity gate should block.
6. Try `git commit -m "feat: x\n\nCo-Authored-By: Claude"`. Should block.

If any of these don't behave as described, the scaffold is broken. Fix before declaring done. Record findings in HARNESS-PLAN.md.

### 5. Print follow-ups

After scaffold, surface the 🔜 patterns from HARNESS-PLAN.md with `/propose-harness-change` invocation hints. Don't install them all — the user adds incrementally as needs surface.

## Audit mode

Read-only. Does NOT modify files.

```bash
bash scripts/audit.sh <target-dir>
```

For each pattern in `references/pattern-catalog.md`, check presence (file exists, hook registered in settings.json, schema present in memory/). Emits `HARNESS-AUDIT.md` with ✅ / ⚠️ / ❌ per pattern + remediation hint.

Use audit before scaffolding an existing repo to avoid clobbering. Use audit periodically to catch drift.

## Anti-patterns (warn the user during scaffold)

From real harness evolution:

- **Don't conflate research output with harness components.** Keep `research/`, `experiment-runs/`, generated artifacts OUTSIDE the harness repo. Mixing inflates clones to hundreds of MB.
- **Don't hardcode project names** in hook scripts or skill prompts. Pass via env var or hook input.
- **Don't manually maintain kill-lists.** Either automate (FTS5 dead-ends table) or skip entirely (rely on git history). Manual lists drift from reality.
- **Don't ship multi-tier notifications on day 1.** Tier 1 (unrecoverable halts) only; add tiers after measuring false-positive rates. Multi-tier wakes go from helpful to muted within ~2 weeks.
- **Don't add `[LEARN]` capture without a deliberate codification step.** The JSONL grows; the harness doesn't improve. `/codify-learnings` is the active phase that turns signal into harness deltas.
- **Don't approve your own backpressure.** The verdict has to come from a fresh-context subagent. Self-grading is the entire failure mode this skill exists to prevent.

## Composition (this skill plays well with...)

- `/clean` after scaffold — dedupe with existing repo files.
- `/backpressure` on the scaffold itself — verify the skill produced something quality.
- `/codify-learnings` at session end — feed any harness adjustments back into the catalog.
- `/propose-harness-change` for follow-ups — don't speculate-edit additions; propose, verify, apply.

**Cascade-subagent enforcement is convention, not hook.** If you're tempted to invoke `user-perspective-evaluator` and `learnings-extractor` in parallel — don't. They cascade: backpressure first (returns ship/fix/rewrite), then once committed, codify-learnings (returns proposed deltas). Parallel compounds hallucinations; sequential lets each verdict stand. Reread `references/principles.md` (principle 4) if unsure.

## Contributing back when a learning generalizes

This skill is a *learning artifact*. When `/codify-learnings` (in your scaffolded harness) extracts a learning that would help **other** users of harness-builder — not just your project — propose it upstream:

```bash
cd ~/.claude/skills/harness-builder    # your local clone of this repo
bash scripts/contribute.sh <short-slug>
```

`contribute.sh` forks the repo, creates an `improvement/<slug>` branch off main, and prints the next-step commands (edit, commit, push, `gh pr create`). Your `[LEARN]` block becomes the PR's *Provenance* section — the trust signal future readers use.

Classification cue: *would a different user, on a different project, want the same change?* If yes, it generalizes (good upstream candidate). If it's specific to your stack / business / CLAUDE.md, keep it local.

Full philosophy + what counts as generalizable: `references/contributing.md`.

## Bypass

- `--quick` — skip classification questions; defaults to `coding` / `claude-code` / `no autonomous` / `blocking`.
- `--audit` — read-only; no scaffolding.
- `--force` — overwrite an existing `.claude/` directory.

To skip dogfood: don't. If the new harness doesn't actually run, scaffold is theatre.

## On client-side hook bypassability

These are bash hooks. They stop the common case — an agent forgetting the rule, a hurried commit, a typo. They do NOT stop a determined adversary; `git commit-tree`, `git -c core.hooksPath=/dev/null`, shell aliases, and worktree manipulation all bypass any client-side hook. For defense in depth, mirror the rules in CI (server-side gate). The README has details.

## What this skill explicitly does NOT do

- Does NOT build the autoresearch loop (queue, calibration, autopilot). That's a separate skill — emit as 🔜 in HARNESS-PLAN.md.
- Does NOT manage skills propagation across substrates. That's a separate skill (`align-overlays`).
- Does NOT write SKILL.md files for new skills. Use the SKILL.md anatomy template at `references/skill-md-anatomy.md` and write by hand.

## Reference

- `references/principles.md` — full reasoning on the 5 cross-cutting principles.
- `references/pattern-catalog.md` — the patterns with implementation pointers (all bundled in `templates/`).
- `references/skill-md-anatomy.md` — SKILL.md template (60–150 lines, frontmatter, when-to-invoke, procedure, anti-patterns, escape hatches).
- `references/harness-types.md` — coding vs research vs hybrid; which patterns belong to which.
- `templates/` — copy-ready files. Source of truth for the scaffolded harness.
- `scripts/scaffold.sh` and `scripts/audit.sh` — the actual generators.
