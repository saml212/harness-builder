---
name: codify-learnings
description: At session boundaries, extract what was learned in the session and apply it back into the harness — skills, hooks, references, CLAUDE.md, memory. Goal: more autonomous, high-quality work, in a proven, verified, backpressured way.
---

# /codify-learnings

The harness improves itself, every session. Without this skill, the
agent does great work in one session and forgets it in the next. This
skill closes the loop — what was learned moves from one-time experience
into permanent harness behavior.

## When to invoke

- At the end of a substantial session (>30 min of real work).
- After resolving a non-trivial bug or refining an approach.
- After a `/backpressure` round caught something the agent missed —
  that's a signal the harness should learn from.
- Before a hand-off (the user closes the laptop / a session ends).

## What it does

1. **Inventory the session.** Read the transcript. What questions did
   the agent ask? What did the user correct? Where did backpressure surface
   issues? What broke that could have been prevented?
2. **Launch a learnings-extraction subagent** (`.claude/agents/learnings-extractor.md`).
   Pass it the transcript path. It returns a structured list of
   candidate learnings.
3. **Classify each candidate** by where it should live:
   - **Skill.** A new skill or change to an existing one (the agent
     should reach for skill X in situation Y).
   - **Hook.** Programmatic enforcement (this should never happen
     again — make it impossible).
   - **Reference doc.** Process knowledge worth keeping (architecture,
     glossary, decisions).
   - **Memory entry.** A specific fact, preference, or rule that doesn't
     fit elsewhere.
   - **CLAUDE.md.** A change to the process the agent follows.
4. **Apply.** Edit the right file(s). Prefer extending existing files
   over creating new ones (doc-bloat-gate hook enforces this).
5. **Verify.** Re-read the changed files; run any tests on hooks/scripts;
   `/backpressure` the changes.
6. **Commit.** A separate commit (Conventional Commit type `docs:` or
   `chore:` depending on what changed) with a concise message.

## What counts as a learning

- A correction the user made that the agent could have anticipated. → Hook
  or skill so future agents anticipate it.
- A surprise the agent encountered that wasn't documented. → Reference
  doc update.
- A pattern that worked well and should be the default. → CLAUDE.md
  process update.
- A piece of context that would have saved time if known earlier. →
  Memory or reference doc.

## What does NOT count

- Trivia ("the file was at path X"). Goes in code, not memory.
- Session-specific details ("today I'm working on Phase 5"). Belongs
  in `docs/handoff.md`, not memory.
- Re-statements of things already documented.

## Procedure

```
# 1. Run the extraction subagent:
#    Use Agent tool with subagent_type=Explore.
#    Prompt: see .claude/agents/learnings-extractor.md

# 2. Apply the structured list. The subagent returns deltas; the
#    orchestrator applies them with Edit/Write tools.

# 3. Stage + commit:
git add docs/ memory/ .claude/
git commit -m "docs: codify learnings from <session topic>"
```

## Output format the extraction subagent returns

```markdown
## Learning 1: <one-line summary>
- **Type:** skill | hook | reference | memory | claude.md
- **Target:** <file path or new file>
- **Delta:** <concrete edit, paste-ready or close>
- **Why:** <what about the session triggered this>

## Learning 2: ...
```

## Anti-patterns

- **Creating a new memory file for every learning.** Most learnings
  belong in existing files. The doc-bloat-gate hook helps prevent this.
- **Codifying every micro-detail.** If it didn't matter today, don't
  enshrine it.
- **Codifying after every turn.** Session-end is the right cadence;
  per-turn is too noisy.
- **Skipping verification.** A misapplied learning is worse than none.

## How this connects to backpressure

Backpressure asks "is this change good?" before commit.
Codify-learnings asks "what does this session teach the harness?"
after a session. Together they make the harness self-improving:
backpressure catches slop in the moment, codify-learnings prevents
the same slop from recurring next time.

## Upstream contribution: when a learning generalizes

This harness was scaffolded by `harness-builder`. If a learning the
extractor proposes would help **other** users of harness-builder (not
just this project) — e.g., a hook that should have caught something
generic, a missing pattern, a portability bug, a doc clarification —
flag it as an upstream candidate.

The classification cue: would a different user, on a different project,
want the same change? If yes:

1. Apply the learning locally first (commit it here, dogfood it).
2. Then walk it upstream:

```bash
cd ~/.claude/skills/harness-builder    # your local clone of the upstream
bash scripts/contribute.sh <short-slug>
```

`contribute.sh` forks the repo, creates a branch, and prints the
next-step commands. Your `[LEARN]` block becomes the PR's *Provenance*
section — what motivated the fix, where you encountered it, how you
verified it. That's the trust signal future readers use.

If a learning is project-specific (your repo's CLAUDE.md, your stack's
deploy process, your business rules), keep it local — don't propose
upstream. The catalog stays valuable by being curated.

Full contribution philosophy: see `references/contributing.md` in the
upstream harness-builder repo.
