# Harness types

The first classification question this skill asks. The answer drives which patterns get installed.

## The three types

### Coding harness

**For:** humans + agents *building software*. Commits code. Has tests. Has a deploy target. Examples: any product-team monorepo where an agent helps write features, fix bugs, refactor.

**Optimizes for:** quality of shipped code, speed of correct iteration, durability of conventions.

**Core enforcement:**
- Backpressure on every commit.
- Author enforcement (no AI trailers).
- Cognitive complexity ≤ thresholds (Python 8, Go 10, TS/JS 15).
- Doc-bloat gate (extend existing, don't create new).
- `[LEARN]`/`[DEAD-END]` capture + active codification.

**Doesn't need:**
- Calibration (no hypotheses being tested).
- Budget gate (no GPU spend).
- Stuck-detector / autopilot (sessions are interactive).
- Code pool / experiment queue.

**Reference impl:** the bundled `templates/` in this repo, classified as `coding`.

---

### Research harness (autoresearch)

**For:** agents *running experiments* on a queue. Generates artifacts (plots, briefs, sim inputs). Likely runs overnight, autonomously, with GPU compute. Examples: an autoresearch loop that hypothesizes / mutates an ML experiment / submits a training job / captures the result / feeds calibration / picks next.

**Optimizes for:** sustained autonomy without burning money or looping, cost-effective long-horizon learning, capturing what worked vs what didn't.

**Core enforcement:**
- Everything in coding-harness backbone (1–10) **EXCEPT** complexity gate (research code is throwaway by design — frequent rewrites are the goal, not the failure mode).
- Plus: budget gate + reconcile loop, stuck-detector, ZCM (Zero-Cost Monitor), autopilot loop, hypothesis calibration, dead-end FTS5 registry.
- Optional: stage-gating, C4 failure taxonomy, taste corpus, multi-provider GPU fallback.

**Distinctive primitives:**
- **Frozen-metric / time-budget / mutation-surface** — the three Karpathy primitives. Each experiment freezes a target metric, sets a wall-clock cap, and constrains what the agent is allowed to mutate. Without them, the agent drifts mid-experiment and you can't compare runs.
- **Predicted vs actual delta** logged per experiment for calibration scorecard.
- **Code pool** — top-K best-scoring code by canonical metric, for the agent to pull from and remix.

**Doesn't need:**
- Complexity gate (research code IS throwaway).
- Doc-bloat gate (research notebooks proliferate by design — track via journal, not gate).

**Reference impl:** v1 of this skill emits research patterns as 🔜 — see `references/pattern-catalog.md` for what to build.

---

### Hybrid harness

**For:** projects that *both* ship code and run experiments. Examples: an ML library where you write code AND run benchmarks; a data pipeline where you build infrastructure AND iterate on heuristics.

**Optimizes for:** keeping the two modes from contaminating each other.

**Core enforcement:**
- Coding-harness backbone always.
- Research-harness primitives gated to a subdirectory or sub-repo.
- Strict separation: research output never lands in the main code commits; experiment configs never run on the production pipeline.

**Distinctive concerns:**
- **Mode flag.** Sessions declare which mode they're in (coding vs research). Different gates apply.
- **Cross-pollination guards.** If an experiment finds something worth productionizing, it goes through the coding-harness commit path (with backpressure, complexity gate, etc.) — not direct merge.

**Reference impl:** None battle-tested. Most projects pick one mode and stick to it.

**Recommendation:** if you're choosing between research and hybrid, choose research with a `src/` subdirectory under coding-mode rules. Adding the second mode later is cheap; un-mixing them retroactively is expensive.

---

## Long-running autonomous: the cross-cutting question

This is question 3 of the classifier. It's orthogonal to type but interacts with both.

**Long-running autonomous = yes** means: the agent runs without human oversight for hours or days. Overnight ML training, continuous experiment queue, scheduled scrapers.

**Implications:**

- Stuck-detector becomes mandatory (otherwise the agent loops invisibly).
- Budget gate becomes mandatory (otherwise overnight = $ runaway).
- ZCM becomes high-leverage (otherwise the agent burns tokens polling logs).
- Notification design becomes load-bearing (the agent must wake the human only on real anomalies).
- Session report bootstrap becomes critical (each restart must orient in <60s).

**Long-running autonomous = no** means: sessions are interactive, the human is in the loop, sessions end after minutes-to-hours.

**Implications:**

- Stuck-detector is optional (the human notices loops within minutes).
- Budget gate is optional (cost is bounded by session length).
- ZCM is irrelevant (no overnight runs).
- Standard backpressure cycle is sufficient.

---

## Substrate: Claude Code vs Codex

The fourth classification question. The patterns are substrate-agnostic; the *invocation surface* is substrate-specific.

| Substrate | Config file | Hooks | Skill invocation | Distinctive constraint |
|---|---|---|---|---|
| `claude-code` | `CLAUDE.md` | `.claude/settings.json` (JSON, hooks/ dir of scripts) | `/skillname` (slash command) | Has `PreCompact` hook event. |
| `codex` | `AGENTS.md` | `.codex/hooks.json` (single JSON file) | `$skillname` or NL phrase | No `PreCompact`; use `Stop` as backstop. AGENTS.md must be longer because NL detection needs more scaffolding. |
| `both` | translated by alignment agent | both | both | Maintain a single canonical source; overlay generators sync to each substrate. |
| `agnostic` | none (raw API) | application-level | application-level | You're writing the harness on top of `@anthropic-ai/claude-agent-sdk`. The patterns transfer; you implement the hooks/skills surface yourself. |

For most projects: pick `claude-code` and don't think about it. Pick `codex` if user-facing constraints (Codex-only auth, ChatGPT-Plus billing) demand it. Pick `both` only if you're shipping a product that supports both.

---

## Enforcement appetite

The fifth (implicit) question. Hooks can be configured in two modes:

- **Blocking (recommended).** Hooks fail with exit code 2 on policy violation. The Bash/Write/Edit tool call fails; the agent must address the failure or use the bypass mechanism. This is what makes principle 1 (programmatic > remembered) actually work.

- **Advisory.** Hooks emit warnings to stderr but exit 0. The agent sees the warning and decides. This is what `doc-bloat-gate.sh` does by default.

**Default to blocking.** Advisory has a place — early-stage hooks where you're not sure of the threshold, or hooks that catch a soft pattern (like doc bloat) where the right threshold is judgment. But the load-bearing hooks (backpressure, author, complexity) should block.

A blocking hook the user keeps bypassing is a signal. It means either (a) the rule is wrong (raise the threshold or remove the hook), or (b) the user is taking shortcuts that need to be confronted. The bypass-log JSONL records each override with a reason, which is the audit surface.

---

## Decision flowchart

```
Q: Are you committing source code that will run in production?
   ├─ Yes → coding harness (or hybrid if also running experiments)
   └─ No → are you running experiments / generating artifacts?
            ├─ Yes → research harness
            └─ No → you don't need a harness; use a normal repo + linter

Q: Will sessions exceed 1 hour of autonomous unsupervised work?
   ├─ Yes → install stuck-detector + budget-gate + ZCM mandatory
   └─ No → those are optional

Q: Which agent CLI?
   ├─ Claude Code → CLAUDE.md / settings.json / slash invocation
   ├─ Codex → AGENTS.md / hooks.json / NL invocation (longer doc)
   ├─ Both → maintain canonical, generate overlays
   └─ Custom (raw SDK) → patterns transfer, surface is yours to build

Q: Hook enforcement?
   ├─ Block by default → recommended; bypass via marker file with reason
   └─ Advisory → only for soft patterns where threshold is judgment
```

This skill walks the user through this flowchart in the classification phase, then maps the answers to the pattern checklist.
