# The 5 cross-cutting principles

Every harness this skill produces enforces these. Skip one and you've built a different thing — usually a less-autonomous one.

## 1. Programmatic > remembered

**Rule:** If it matters, it's a hook. CLAUDE.md is the *why*; hooks are the *what*.

**Why:** Conventions in prose decay. Agents forget mid-session, especially after compaction. A hook fails the operation; the agent literally cannot proceed without conforming. The CLAUDE.md sentence becomes the explanation when the hook fires, not the enforcement itself.

**Test:** For every rule in your CLAUDE.md, ask "what hook makes this non-bypassable?" If there isn't one, the rule will erode. Examples that should be hooks (not prose):

- "No AI trailers in commits" → `enforce-author.sh`
- "Run backpressure before commit" → `pre-commit-quality-gate.sh`
- "Don't write deeply nested code" → `complexity-gate.sh`
- "Update existing docs, don't create new ones" → `doc-bloat-gate.sh`
- "Never `--no-verify`" → block the flag in `enforce-author.sh`

**What stays in CLAUDE.md:** the rationale, the process narrative, the orientation pointer to docs/handoff.md. Not enforcement.

**Counter-example (bad):** A 200-line CLAUDE.md listing 14 rules, none enforced. The agent reads it once at session start, then drifts. Three sessions later the agent commits with `--no-verify` because it "forgot." The rule was real; the enforcement wasn't.

---

## 2. Fresh-context evaluation > self-evaluation

**Rule:** Backpressure invokes a subagent with no orchestrator context to grade the diff.

**Why:** An agent grading its own work has a vested interest. It has framing, it remembers why it made the choices, it conflates intent with quality. A fresh-context subagent reads the diff cold, with only the user's high-level direction, and judges as the user would. It catches: half-finished branches, defensive shrubbery, comments that restate code, abstractions over two callers, "looks done" code that doesn't actually do the thing.

**How:** The `user-perspective-evaluator` agent prompt (in `templates/agents/user-perspective-evaluator.md`) is loaded fresh into a subagent invocation. The subagent reads a snapshot file (the diff + plan goal + relevant docs) and returns a structured `ship | fix | rewrite` verdict. The orchestrator iterates until ship.

**Test:** When the subagent says "rewrite," do you accept it without arguing? If you find yourself wanting to override the verdict, you've already lost the value — the whole point is external authority.

**What this isn't:** It's not asking the agent to "be more careful." It's not a longer prompt with more rules. It's a separate evaluator with no skin in the game.

**Counter-example (bad):** A skill that says "before commit, double-check your work." The agent reads it, says "yes, I checked," and commits the slop. No external authority means no real check.

---

## 3. Capture continuously, codify deliberately

**Rule:** `[LEARN]` and `[DEAD-END]` blocks emitted inline → Stop hook captures to JSONL → `/codify-learnings` deliberately processes.

**Why:** Two failure modes are common: (a) the agent learns something mid-session and never writes it down, signal lost; (b) the agent writes everything down constantly, signal-to-noise collapses.

The split solves both. **Capture** is automatic, passive, append-only — the agent emits `[LEARN]<body>[/LEARN]` mid-output, the Stop hook scans the transcript, appends to `memory/learnings.jsonl`. Zero overhead, zero discipline required. **Codification** is deliberate, manual, structured — at session end, `/codify-learnings` launches a fresh-context extractor subagent that classifies each captured learning (skill / hook / reference / memory / claude.md) and proposes specific deltas. The orchestrator applies them.

The two phases must stay separate. Capturing into structured memory directly is too high-friction; codifying every raw `[LEARN]` is too noisy.

**Test:** After a substantive session, can you point to a specific harness change (a hook delta, a skill update, a doc edit) traceable to a `[LEARN]` block from earlier? If not, the loop is open.

**What this isn't:** A todo list. A second-brain. A journal. It's a self-improvement loop for the harness — what the agent learns becomes how future agents behave.

---

## 4. Cascade subagents, never parallel

**Rule:** Subagents run one at a time, each informed by the previous.

**Why:** Parallel subagents compound hallucinations. Each one starts with no context from the others, so when their findings conflict you have N versions of "confident wrong." Sequential subagents pass real findings forward — investigation 2 builds on investigation 1's verified facts, investigation 3 on 2's, etc. The chain catches errors that any single subagent would miss.

**Practical pattern:**

```
Subagent A: investigate harness X. Returns findings F_A.
Orchestrator: synthesize F_A into next prompt.
Subagent B: investigate harness Y, given F_A. Returns F_B (deltas, contrasts).
Orchestrator: synthesize F_A + F_B.
Subagent C: investigate harness Z, given F_A + F_B. Returns F_C.
...
```

Not:

```
Subagents A, B, C in parallel: each investigates a harness. Returns 3 reports.
Orchestrator: tries to reconcile 3 separate views without shared ground truth.
```

**Test:** When you delegate, can you point to which prior agent's findings shaped this agent's prompt? If not, you're in parallel mode.

**Exception:** If the work is genuinely independent — no information flows from one to the other — parallel is fine for performance. But this is rarer than it looks. Most "independent" tasks share assumptions worth verifying once before fanning out.

---

## 5. Substrate-portable means DB+scripts, not prompts

**Rule:** Patterns that should survive substrate switches (Claude Code → Codex, or to a custom agent CLI built on the Anthropic SDK) live in shell + Python + SQLite. Only invocation surface (slash command vs natural language) is substrate-specific.

**Why:** Two parallel autoresearch harnesses (one on Claude Code, one on Codex) demonstrated this empirically. They were built with parallel files, parallel structure. Of ~15 distinct patterns, all 15 transferred — because the load-bearing logic lived in scripts and SQLite schemas. Only the prompt files (CLAUDE.md vs AGENTS.md) and hook registration format (settings.json vs hooks.json) needed porting, and those are thin surfaces.

**Three layers:**

1. **Portable** (substrate-agnostic): shell + Python + SQLite schema, `[LEARN]`/`[DEAD-END]` block syntax, the load-bearing logic.
2. **Substrate-specific** (must be ported): hook events (`PreToolUse` vs equivalents, `PreCompact` may be missing on some substrates), hook registration format, skill invocation syntax.
3. **Translated** (kept in sync between substrates): CLAUDE.md ↔ AGENTS.md, with an `intentional-divergences` doc capturing where they differ on purpose.

**Test:** If a future substrate (say, raw Anthropic API + custom agent loop) needed your harness's behavior, what would you have to rewrite vs reuse? If the answer is "rewrite >50%," you've baked patterns into prompts that should have lived in scripts.

**Counter-example (bad):** A harness where the experiment-queue logic lives entirely in CLAUDE.md prose ("when you finish an experiment, write the result to STATE.md, then look in QUEUE.md for the next item, then..."). Ports nothing; every substrate change is a rewrite.

---

## How these compose

The 5 principles aren't independent. They reinforce:

- Principle 1 (programmatic) makes principle 2 (fresh-context evaluation) non-bypassable — the pre-commit hook fails if backpressure didn't run.
- Principle 3 (capture/codify) feeds principle 1 — codified learnings become new hooks.
- Principle 4 (cascade) makes principle 2 (fresh-context) safer — sequential evaluators catch what one misses.
- Principle 5 (substrate-portable) lets principles 1–4 outlive the current agent CLI — your harness keeps working when the underlying tooling ships a v2.

Together they describe a harness that:

- Lets the agent work for hours unsupervised (autonomy from principle 1's enforcement).
- Refuses to ship slop (quality from principle 2's external grading).
- Improves itself (codification from principle 3).
- Catches cascading errors (multi-step verification from principle 4).
- Survives substrate transitions (durability from principle 5).

That's the spec. Anything else is decoration.
