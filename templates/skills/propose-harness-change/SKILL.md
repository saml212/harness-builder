---
name: propose-harness-change
description: When you spot a way the harness itself could be better — a new hook, a missing skill, a CLAUDE.md improvement — propose the change as a structured patch with a generator/verifier/updater flow. Don't just edit; propose, justify, verify, then apply.
---

# /propose-harness-change

The harness improves through deliberate proposals, not drift. Use this
skill when you notice a gap (a hook that should exist, a skill that's
too long, a doc that's wrong, etc.) instead of just editing.

## When to invoke

- You found a slop pattern that recurs across sessions → propose a hook.
- You realize a skill is missing or another is bloated.
- A backpressure round caught something the harness should have caught
  programmatically.
- An open decision in `docs/decisions.md` resolves and the harness needs
  to reflect it.

## Generator / Verifier / Updater flow

### 1. Generator

Write a proposal at `docs/harness-proposals/<short-name>.md`:

```markdown
# Proposal: <name>

## Problem
<what's broken / missing — concrete, not vague>

## Proposed change
<file paths + diff sketches>

## Why this and not alternatives
<one sentence each on alternatives ruled out>

## Impact
- Affected files: <list>
- Risk: <low / medium / high>
- Reversibility: <how easy to undo>
```

### 2. Verifier

Launch a verification subagent (general-purpose, fresh context). Pass
it the proposal + the current state of the affected files. The
verifier asks:

- Does this actually solve the stated problem?
- Are there better alternatives that weren't considered?
- Will this break existing skills/hooks/workflows?
- Is the diff actually applying the change correctly?

The verifier returns "approve / revise / reject" with reasoning.

### 3. Updater

If approved: apply the change. Run `/backpressure` on the diff.
Commit with message `chore(harness): <name> (proposal at docs/harness-proposals/<name>.md)`.
Update `docs/decisions.md` with the proposal as a resolved decision.

If revised: take the verifier's feedback, update the proposal, re-run
the verifier.

If rejected: don't apply. Move the proposal to `docs/harness-proposals/rejected/`
with the verifier's reasoning so future agents don't re-propose.

## Anti-patterns

- **Skipping the proposal step ("just edit it").** Then the change
  isn't documented and future agents don't know why.
- **Skipping the verifier ("I'm pretty sure").** Then small changes
  accumulate into harness drift.
- **Approving your own proposal.** The verifier MUST be a fresh-context
  subagent.
- **Proposing without an active problem.** "Wouldn't it be nice if..."
  isn't enough. Real friction must have surfaced.
