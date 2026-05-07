---
name: backpressure
description: After any non-trivial change, evaluate the change *as the user* via a fresh-context subagent, then iterate to fix gaps. Invoke before commits, after substantial writes, and whenever you're tempted to declare done. The single most important skill in the harness.
---

# /backpressure

The single highest-leverage primitive in the harness. Use after
any non-trivial change. Don't skip on the small ones — even a hook or a
skill needs this evaluation, because slop accumulates faster than memory
of what you were doing five minutes ago.

## When to invoke

- Before any `git commit` of a non-trivial change.
- After writing a new skill, hook, or doc.
- After a refactor of more than ~30 lines.
- When you're about to declare "done" on anything.
- When you find yourself thinking "this is probably fine."

## What it does

1. **Snapshot the change.** Compute a `git diff` of unstaged + staged,
   plus a list of files touched in this session.
2. **Launch a fresh-context subagent** (the `user-perspective-evaluator`
   in `.claude/agents/`) with no context from the orchestrator's working
   memory. Pass it: the diff, the user's high-level goal (from the
   active plan), the affected file paths, and any relevant per-repo
   doc (CLAUDE.md, README) for that area.
3. **Ask the subagent to evaluate as the user would.** Specifically:
   - Does this accomplish the high-level goal? Or is it slop that
     happens to compile?
   - Does it fit with the rest of the codebase?
   - Are the tests testing what *matters*, or just what's easy?
   - If it's a hook/skill/doc: would the user actually use this,
     or is it boilerplate that will get ignored?
   - Is there dead code, unused imports, unused exports, dangling
     comments, half-finished implementations?
   - Could this be ~30% smaller without losing function?
4. **Receive the subagent's report** — a structured assessment with
   "ship as-is" / "ship after fixes" / "rewrite". For "rewrite" or
   "fix" verdicts, the report enumerates concrete deltas.
5. **Iterate.** Apply the fixes. Re-run backpressure if the changes
   were substantive.
6. **Record.** Write `<project-root>/.claude/state/last-backpressure.json`
   with `{timestamp, diff_sha, verdict, rounds, cwd}`. The pre-commit-quality-gate
   hook reads this to ensure backpressure was recent AND the recorded cwd
   matches the cwd of the pending commit.

## Procedure

```
bash .claude/skills/backpressure/scripts/snapshot.sh
# → produces .claude/state/backpressure-snapshot-<ts>.md with diff + context

# Then launch the subagent (Agent tool, subagent_type=Explore is fine for
# read-only evaluation; use general-purpose if it needs to actually try
# to use the change).
# Prompt template at .claude/agents/user-perspective-evaluator.md

# After the subagent returns:
bash .claude/skills/backpressure/scripts/record.sh <verdict> <rounds>
# → updates .claude/state/last-backpressure.json
```

## Anti-patterns

- **Skipping because "it's just a small change"** — small changes are
  where slop hides best.
- **Self-evaluating in the same context** — defeats the purpose. Use a
  fresh subagent, no shortcuts.
- **Treating the verdict as advisory** — if the subagent says "rewrite",
  rewrite. The whole point is to give yourself an external check.
- **Running once, ignoring the next change** — backpressure is per-change,
  not per-session.

## What good looks like

A typical backpressure round:

> User-perspective subagent reads diff. Verdict: "ship after fixes."
> Notes:
>  1. The new hook handles the happy path but doesn't fail loudly when
>     `jq` isn't installed.
>  2. The skill's "When to invoke" list is missing the "after refactors"
>     case the user explicitly mentioned.
>  3. Hardcoded path will break on any other machine; use `$HOME` or
>     relative.
>
> Orchestrator applies fixes (1)(2)(3), re-runs backpressure: "ship
> as-is, 0 deltas." Commits.

That's the loop. It's slow on the first try, fast on subsequent ones,
and produces work that survives the user's review.
