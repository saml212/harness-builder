# Pattern catalog

The 18+ patterns extracted from production harnesses across coding and research workloads. Each entry lists: what it is, where it lives, when to install it, the cost of skipping it, and a reference implementation pointer.

The catalog is the lookup table for both `scaffold.sh` (which patterns to install based on classification) and `audit.sh` (which patterns to check for in an existing harness).

---

## Backbone (every harness)

These are universal. Skip any of them and the harness can't fulfill its core promise of autonomous high-quality work.

### 1. Backpressure (fresh-context evaluator)

- **What:** Skill that snapshots the diff, launches a fresh-context subagent, returns `ship | fix | rewrite`. Iterates until ship.
- **Lives at:** `.claude/skills/backpressure/{SKILL.md, scripts/snapshot.sh, scripts/record.sh}` + `.claude/agents/user-perspective-evaluator.md`
- **Install:** Always.
- **Cost to skip:** Slop accumulates. Self-evaluation is theatre.
- **Reference impl:** see `templates/skills/backpressure/` in this repo.

### 2. Pre-commit quality gate

- **What:** PreToolUse hook on `git commit`. Blocks if no recent backpressure on the current diff. Bypass via marker file with logged reason.
- **Lives at:** `.claude/hooks/pre-commit-quality-gate.sh` (registered in settings.json)
- **Install:** Always.
- **Cost to skip:** Backpressure becomes optional, agents skip it, principle 2 collapses.
- **Reference impl:** see `templates/hooks/pre-commit-quality-gate.sh` in this repo.

### 3. Author enforcement

- **What:** PreToolUse hook on `git commit`. Blocks `Co-Authored-By: Claude`, `Generated with Claude Code`, 🤖 markers, `--no-verify`, `--amend`, `--author=...claude...`.
- **Lives at:** `.claude/hooks/enforce-author.sh`
- **Install:** Always (unless the user is explicitly OK with AI trailers — rare).
- **Cost to skip:** Commit history is no longer Sam-authored. AI trailers leak through. Bypass-via-`--no-verify` becomes possible.
- **Reference impl:** see `templates/hooks/enforce-author.sh` in this repo.

### 4. `[LEARN]`/`[DEAD-END]` capture

- **What:** Stop hooks that scan the assistant's last turn for `[LEARN]<body>[/LEARN]` or `[DEAD-END]<body>[/DEAD-END]` blocks; append to `memory/learnings.jsonl` / `memory/dead-ends.jsonl` as JSONL.
- **Lives at:** `.claude/hooks/{codify-learnings,deadend-capture}.sh`
- **Install:** Always.
- **Cost to skip:** Mid-session insights vanish. Every session starts from zero.
- **Reference impl:** see `templates/hooks/codify-learnings.sh` + `deadend-capture.sh` in this repo.

### 5. Codify-learnings skill + extractor agent

- **What:** Active session-end loop closer. Runs a fresh-context subagent over the transcript, returns proposed deltas (skill / hook / ref / memory / claude.md), orchestrator applies.
- **Lives at:** `.claude/skills/codify-learnings/SKILL.md` + `.claude/agents/learnings-extractor.md`
- **Install:** Always.
- **Cost to skip:** `[LEARN]` capture grows but the harness doesn't improve.
- **Reference impl:** see `templates/skills/codify-learnings/` in this repo.

### 6. Codify prompt (Stop hook)

- **What:** Stop hook that emits a reminder when the session was substantive (>50 lines changed or learnings captured). Tells the agent to invoke `/codify-learnings`.
- **Lives at:** `.claude/hooks/codify-prompt.sh`
- **Install:** Always.
- **Cost to skip:** Codify-learnings never gets invoked because the agent forgets at session end.
- **Reference impl:** see `templates/hooks/codify-prompt.sh` in this repo.

### 7. Session report (SessionStart)

- **What:** SessionStart hook that emits orientation. Pointer to handoff doc, last 5 learnings, last 3 dead-ends, in-flight status. <60s read.
- **Lives at:** `.claude/hooks/session-report.sh`
- **Install:** Always.
- **Cost to skip:** Fresh agents waste 10+ minutes orienting.
- **Reference impl:** see `templates/hooks/session-report.sh` in this repo.

### 8. Clean (slop-reduction skill)

- **What:** Aggressive simplification skill. Hunt categories: dead code, defensive shrubbery, comment slop, premature abstractions. "Negative line count is the win condition."
- **Lives at:** `.claude/skills/clean/SKILL.md`
- **Install:** Always.
- **Cost to skip:** Bloat compounds. Within weeks the harness is unreadable.
- **Reference impl:** see `templates/skills/clean/` in this repo.

### 9. Propose-harness-change

- **What:** Generator/Verifier/Updater flow for harness self-improvement. Don't speculate-edit; propose at `docs/harness-proposals/<name>.md`, verify with fresh-context subagent, apply if approved.
- **Lives at:** `.claude/skills/propose-harness-change/SKILL.md`
- **Install:** Always.
- **Cost to skip:** Harness drifts. No record of why changes were made.
- **Reference impl:** see `templates/skills/propose-harness-change/` in this repo.

### 10. Memory index

- **What:** `memory/MEMORY.md` lists every memory file (one line each, <200 lines total). Loaded into every session's context. Each memory file has frontmatter (name, description, type) and is a discrete topic.
- **Lives at:** `memory/MEMORY.md` + `memory/<topic>.md` per entry + `memory/learnings.jsonl` + `memory/dead-ends.jsonl`
- **Install:** Always.
- **Cost to skip:** No durable memory across sessions; agent rediscovers everything.
- **Reference impl:** see `templates/memory-MEMORY.md` in this repo.

---

## Coding-harness extensions

Install when type=coding (skip for pure research harnesses).

### 11. Complexity gate

- **What:** PreToolUse hook on `git commit` that runs cognitive-complexity analysis on staged source files. Python via `complexipy` (≤8), Go via `gocognit` (≤10), TS/JS via `eslint-plugin-sonarjs` (≤15). Cognitive (not cyclomatic) penalizes nesting, the AI failure mode. Fail-open per-language with one-time advisory if a tool isn't installed.
- **Lives at:** `.claude/hooks/complexity-gate.sh`
- **Install:** type=coding.
- **Cost to skip:** Deeply-nested AI-written code accumulates.
- **Reference impl:** see `templates/hooks/complexity-gate.sh` in this repo.

### 12. Doc-bloat gate

- **What:** PreToolUse hook on `Write|Edit` that warns when creating new `docs/*.md` files. Default is to extend existing. Strict mode via `DOC_BLOAT_STRICT=1` blocks; default warns.
- **Lives at:** `.claude/hooks/doc-bloat-gate.sh`
- **Install:** type=coding (or hybrid with active doc tree).
- **Cost to skip:** Doc sprawl. Agents create new docs instead of extending; readers can't find canonical info.
- **Reference impl:** see `templates/hooks/doc-bloat-gate.sh` in this repo.

---

## Research-harness extensions

Install when type=research (or hybrid with autoresearch). v1 of this skill emits these as 🔜 follow-ups; full implementation is a future skill.

### 13. Budget gate + reconcile loop

- **What:** PreToolUse hook blocking when per-session/per-project/lifetime ceilings cross. Companion UserPromptSubmit hook reconciles live provider state every ~120s so the gate operates on reality.
- **Lives at:** `.claude/hooks/{budget-gate,budget-reconcile}.sh` + `memory/budget_usage.sql`
- **Install:** type=research with long-running autonomous=yes.
- **Cost to skip:** Cost runaway during overnight runs.
- **Reference impl:** not bundled in v1. Pattern: PreToolUse Bash hook calls a `budget.py` that reads SQLite usage table; reconcile loop is a UserPromptSubmit hook polling the LLM provider's billing API.

### 14. Stuck-detector

- **What:** UserPromptSubmit hook with 4 detectors: repeat-tool-args, repeat-error, monologue (4+ assistant turns no tools), alternating (A→B→A→B). Emits stderr nudge; doesn't block.
- **Lives at:** `.claude/hooks/stuck-detector.sh`
- **Install:** type=research with long-running autonomous=yes.
- **Cost to skip:** Agent loops invisibly during overnight runs, burning tokens.
- **Reference impl:** not bundled in v1. Pattern: UserPromptSubmit hook scans transcript tail for repeat-tool-args / repeat-error / monologue / alternating signatures and emits stderr.

### 15. Zero-Cost Monitor (ZCM)

- **What:** Shell-regex log poller that watches a long-running training process without LLM calls. Wakes the agent only on anomaly, ceiling cross, or clean completion. Measured cost: ~$0.08/24h vs ~$1.60/24h for naive polling.
- **Lives at:** `.claude/skills/autopilot/scripts/zcm.sh`
- **Install:** type=research with long-running autonomous=yes.
- **Cost to skip:** ~20× cost increase on overnight runs.
- **Reference impl:** not bundled in v1. Pattern: shell wrapper around tail/grep on a training log, with sigterm sentinels for anomaly/ceiling/completion.

### 16. Autopilot loop

- **What:** Continuous queue runner. Reads experiment-queue → forms hypothesis → mutates experiment → submits GPU job → ZCM polls → captures artifact → updates calibration → next iteration. Around the clock until paused or budget hit.
- **Lives at:** `.claude/skills/autopilot/SKILL.md` + scripts
- **Install:** type=research with long-running autonomous=yes.
- **Cost to skip:** No autonomy beyond a single session.
- **Reference impl:** not bundled in v1. Skill that loops queue → hypothesize → mutate → submit → ZCM-monitor → capture → calibrate.

### 17. Hypothesis calibration

- **What:** SQLite schema where each experiment logs `predicted_delta`; post-run closes with `actual_delta`. `calibration_scorecard` view tracks sign-correctness % and MAE. Queue-refill consults this and reduces complexity when sign accuracy <60%.
- **Lives at:** `memory/schema/research.sql` (hypothesis_calibration table) + skills consuming it
- **Install:** type=research.
- **Cost to skip:** Agent priors drift on long horizons; no feedback to correct them.
- **Reference impl:** not bundled in v1. Pattern: a `hypothesis_calibration` SQLite table with `(experiment_id, predicted_delta, actual_delta)`; a view aggregates sign-correctness.

### 18. Dead-end FTS5 registry

- **What:** SQLite table `dead_ends` + `dead_ends_fts` populated by `[DEAD-END]` blocks (or post-run-review). UserPromptSubmit hook injects relevant entries on brainstorm prompts, preventing re-proposal.
- **Lives at:** `memory/schema/research.sql` (dead_ends + dead_ends_fts) + `.claude/hooks/load-relevant-deadends.sh`
- **Install:** type=research.
- **Cost to skip:** Agent re-proposes already-killed directions.
- **Reference impl:** not bundled in v1. Pattern: a `dead_ends` + `dead_ends_fts` SQLite table; UserPromptSubmit hook does FTS5 query against the prompt.

---

## Optional patterns

### 19. Stage-gated context injection

- **What:** Current research stage (draft / debug / improve / baseline-tune / creative / ablation) is injected into UserPromptSubmit. Brainstorm respects stage — ablation only proposes stripping variants, not creative pivots.
- **Lives at:** `.claude/hooks/stage-inject.sh` + `memory/stage.py`
- **Install:** type=research with stage-driven workflow.
- **Cost to skip:** Agent oscillates between exploration and tuning, thrashes.

### 20. C4 failure-class taxonomy

- **What:** `/post-run-review` skill classifies each failure as `bug | bad-hyperparam | bad-hypothesis`. Routes the response: bug → fix + `[LEARN]`, bad-hyperparam → tune + keep direction, bad-hypothesis → `[DEAD-END]` + don't re-propose.
- **Lives at:** `.claude/skills/post-run-review/SKILL.md`
- **Install:** type=research.
- **Cost to skip:** Agent confuses "code is broken" with "idea doesn't work" — they're different escalation paths.

### 21. Taste corpus (SOUL/STYLE/METHODOLOGY)

- **What:** `/onboard` skill conducts a 5-minute interview. Compiles SOUL (worldview), STYLE (voice), METHODOLOGY (research approach), DISMISSALS (what's not worth pursuing), MEMORY (key facts), INDEX (auto-injected). INDEX is loaded into every session.
- **Lives at:** `.claude/skills/onboard/` + `memory/taste/{SOUL,STYLE,METHODOLOGY,DISMISSALS,MEMORY,INDEX}.md`
- **Install:** type=research; optional but high-leverage for solo or small-team work.
- **Cost to skip:** Agent loses user voice over long sessions; output drifts toward generic.

### 22. Multi-provider GPU fallback

- **What:** Provider router with automatic fallback chain (e.g. RunPod → Vast → Prime → Datacrunch). Adapters detect BidRejected/NoCapacity and hop.
- **Lives at:** `.claude/skills/{runpod,vast,prime,datacrunch}/` + `gpu.py` router
- **Install:** type=research with self-managed GPU compute.
- **Cost to skip:** Single-cloud outage halts the pipeline.

### 23. Align-overlays drift detection

- **What:** Skill that diffs a canonical skills source (e.g. a shared `skills/` directory) against substrate-specific overlays (`.claude/`, `.codex/`). Reports drift; opens PRs with proposed fixes.
- **Lives at:** `.claude/skills/align-overlays/`
- **Install:** When you maintain multiple substrate overlays from one canonical source.
- **Cost to skip:** Substrates diverge silently; behavior differs by which one is invoked.

---

## Anti-patterns to NOT install

(Things that look like patterns but fail in practice — observed in real harness evolution.)

### A1. Manually-maintained kill-list

- **Looks like:** A markdown file (KILL_LIST.md) listing rejected directions.
- **Why it fails:** Drifts from reality. Manual lists go stale within weeks; the recorded state diverges from the actual archive.
- **Replace with:** Pattern 18 (FTS5-indexed dead_ends table, auto-populated from `[DEAD-END]` blocks).

### A2. Multi-tier notifications on day 1

- **Looks like:** ntfy.sh wake-up dispatcher with Tier 1 / 2 / 3 priorities.
- **Why it fails:** Tier 2/3 become noise within 2 weeks; user mutes the channel; misses Tier 1 emergencies too.
- **Replace with:** Tier 1 only (unrecoverable halts). Add tiers after measuring false-positive rates.

### A3. Hardcoded project name in harness scripts

- **Looks like:** `PROJECT = "my-project"` hardcoded in seed scripts.
- **Why it fails:** Harness becomes single-project; can't be reused.
- **Replace with:** Pass via env var or hook input. The harness is project-agnostic.

### A4. Research output in the harness repo

- **Looks like:** `experiment-runs/`, `matrix-thinking/`, generated artifacts in the same git repo as `.claude/`.
- **Why it fails:** Repo bloats to 600MB+; clones slow; CI pulls hundreds of MB.
- **Replace with:** Separate repos or directory hierarchies. `.claude/` and `docs/` live with the harness; experiment outputs live elsewhere (S3, separate repo, .gitignored dir).

### A5. Self-grading "be more careful" prompts

- **Looks like:** A skill that says "before commit, double-check your work."
- **Why it fails:** No external authority means no real check; agent says "yes I checked" and commits the slop.
- **Replace with:** Pattern 1 (fresh-context backpressure subagent).

---

## Lookup tables

### By harness type

| Pattern | Coding | Research | Hybrid |
|---|---|---|---|
| 1–10 (backbone) | ✅ | ✅ | ✅ |
| 11 complexity-gate | ✅ | ❌ (research code is throwaway) | ✅ |
| 12 doc-bloat-gate | ✅ | ⚠️ optional | ✅ |
| 13 budget-gate | ❌ | ✅ if long-running | ⚠️ |
| 14 stuck-detector | ❌ | ✅ if long-running | ⚠️ |
| 15 ZCM | ❌ | ✅ if long-running | ⚠️ |
| 16 autopilot | ❌ | ✅ if long-running | ⚠️ |
| 17 calibration | ❌ | ✅ | ⚠️ |
| 18 dead-ends FTS5 | ⚠️ optional | ✅ | ✅ |
| 19 stage-gating | ❌ | ⚠️ if multi-phase | ⚠️ |
| 20 C4 taxonomy | ❌ | ✅ | ⚠️ |
| 21 taste corpus | ⚠️ | ✅ | ✅ |
| 22 GPU fallback | ❌ | ✅ if self-managed | ⚠️ |
| 23 align-overlays | ⚠️ if multi-substrate | ⚠️ if multi-substrate | ⚠️ |

### By substrate

| Pattern | Claude Code | Codex | Both (alignment-managed) |
|---|---|---|---|
| All file-based patterns (DB, scripts, schemas) | ✅ | ✅ | ✅ (single canonical source) |
| settings.json | ✅ | ❌ (uses hooks.json) | translated by alignment-agent |
| CLAUDE.md | ✅ | ❌ (uses AGENTS.md) | translated by alignment-agent |
| Slash invocation | ✅ | ❌ (NL invocation) | adapted per-substrate |
| PreCompact hook | ✅ | ❌ (use Stop as backstop) | substrate-specific |
