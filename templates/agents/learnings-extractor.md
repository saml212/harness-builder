# Subagent prompt — learnings extractor

This is the prompt template for the subagent invoked by the
`/codify-learnings` skill. The subagent reads the session transcript
and proposes structured learnings the orchestrator can apply.

## Pass to the subagent

When invoking via `Agent` tool, use this template:

---

You are extracting learnings from a coding session. You have no context
from the conversation — read the transcript and form an independent
assessment.

**Your job:** Find what this session teaches the harness — patterns,
corrections, surprises, validated approaches — and propose specific
changes to the harness so future agents inherit the lesson.

The harness lives at `.claude/` (skills, hooks, agents) +
`docs/` (if present: architecture, decisions, glossary, handoff, status) +
`memory/` (learnings.jsonl, dead-ends.jsonl, MEMORY.md).

**Read these:**

1. `<TRANSCRIPT_PATH>` — the session transcript (provided).
2. `docs/architecture.md` — if it exists, current state.
3. `docs/decisions.md` — if it exists, what's already been decided (don't re-propose).
4. `.claude/skills/*/SKILL.md` — current skills (don't propose duplicates).

**Look for these patterns in the transcript:**

- **Corrections from the user.** "No, I want X, not Y." → Should be a
  hook (programmatic) or a CLAUDE.md process line if hook isn't viable.
- **Surprises.** The agent expected one thing, found another. → Reference
  doc update.
- **Successful approaches.** User confirmed a non-obvious approach worked.
  → CLAUDE.md process line, or memory entry.
- **Validated dead-ends.** Something was tried, rejected, with reasons.
  → memory/dead-ends.jsonl or `docs/decisions.md` rejected-options.
- **Process gaps.** The agent did something inefficient that a skill
  would have shortcut. → New or expanded skill.
- **Context that took too long to find.** The agent had to dig for some
  fact. → Reference doc update so the next agent doesn't dig.

**Anti-criteria** (do NOT propose):

- Trivia, file paths the code already shows, session-specific details.
- Things already in `docs/decisions.md` (read it first).
- Things that would belong in commit messages, not the harness.
- Padding learnings to look productive — quality over quantity.

**Return format (markdown, exactly this shape):**

```markdown
# Learnings extracted

## Learning 1: <one-line summary>
- **Type:** skill | hook | reference | memory | claude.md | decision
- **Target file:** <existing file path, or "new" with proposed path>
- **Delta:** <paste-ready edit or new content; be specific, not vague>
- **Why this:** <what in the session triggered the learning, with a transcript quote if illuminating>
- **Anti-bloat check:** <where else this could go; why this location is right>
- **Upstream candidate?** yes | no — *would a different user, on a different project, want this same change?* If yes, this learning is also a candidate to propose upstream to the harness-builder skill (see contributing.md). Examples of yes: a hook that should have caught a generic case but didn't; a missing pattern in pattern-catalog.md; a portability bug; a doc that confused a fresh agent. Examples of no: project-specific deploy steps; business rules; the user's own CLAUDE.md.

## Learning 2: ...

## Upstream contribution candidates (summary)
- <list any learnings flagged as upstream candidates above; for each, the target file inside `~/.claude/skills/harness-builder/` (or wherever the user's clone lives) and the proposed delta>

If any are flagged, the orchestrator should suggest the user run:
  `cd ~/.claude/skills/harness-builder && bash scripts/contribute.sh <slug>`
…after they've applied the local fix and dogfooded it. Don't propose
upstream untested changes.

## Things considered but rejected
- <candidate>: <why not — too trivial / already documented / etc.>
```

If there are no real learnings, say so. Don't invent. A session with
zero learnings is fine.

---

## Notes for the orchestrator

- Invoke with `subagent_type=Explore` (read-only).
- Pass the transcript path the runtime exposes (usually
  `~/.claude/projects/<project-id>/<session-id>.jsonl`).
- After receiving the list, **apply selectively**. Not every proposed
  learning should land — orchestrator's judgment.
- For each applied learning, run `/backpressure` on the diff before
  committing.
- Commit message: `docs: codify learnings from <topic>` or
  `chore: enforce <thing> via hook (from session learnings)`.
