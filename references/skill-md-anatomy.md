# SKILL.md anatomy

Reverse-engineered from production SKILL.md files across multiple harnesses. This is the implicit template that emerges from real use. Use it when authoring new skills (which is what `/propose-harness-change` should produce).

## The shape

```markdown
---
name: <slug>
description: <1-2 sentences: WHEN to invoke + high-level purpose>
---

# /<slug> — <one-line title>

<1-2 paragraphs: thesis. What differentiates this skill? Why does it exist?>

## When to invoke

- <trigger 1: a user query, hook event, or cascade invocation>
- <trigger 2>
- ...

Do NOT invoke if:
- <anti-trigger 1>
- ...

## What it does

[Core procedure. Numbered steps OR a code block showing typical flow.]

[For complex skills, break into subsections:]
[- "Hard rules" (non-negotiable constraints)]
[- "Anti-patterns" (common footguns)]
[- "Schema additions" (if it touches memory/DB)]

## Procedure

```bash
# Concrete CLI invocations the agent should issue.
bash .claude/skills/<slug>/scripts/<step>.sh
# (etc.)
```

## Anti-patterns

- **<Footgun 1>** — why it's wrong, what to do instead.
- **<Footgun 2>** — ...

## What good looks like

[Concrete example of a typical successful invocation. Show the verdict, the diff, the outcome.]

[Optional sections:]
## Composition
[How this skill plays with others. Cross-links.]

## Bypass / Escape hatches
[Env vars, --flag overrides, marker files.]

## How this connects to <other skill>
[For skills in the codify/backpressure/clean trio especially.]
```

## Frontmatter

YAML, between `---` markers. Two required fields:

- `name` — lowercase, alphanumeric + dashes. Matches the directory name. Becomes the slash-command (`/<name>`).
- `description` — 1-2 sentences. Used by the runtime to surface the skill to the agent. Should answer: *when do I invoke this?* and *what's it for?* Trigger words go here (the agent's matcher reads this string).

CI validates only format (frontmatter exists, parses, has both fields). Conventions emerge by example.

## Length

- Typical: **60–150 lines**.
- Shortest (e.g. `scheduled-notes`): ~30 lines.
- Longest (e.g. `autoresearch`, `onboard`, `experiment`): ~200 lines.

If your SKILL.md hits 250+ lines, split into a `references/` doc that the SKILL.md links to. SKILL.md is read every session; references are loaded on demand.

## Prose style

- **Terse, imperative.** "Run X." "Do not Y." Not "you might want to consider X."
- **Assumes reader is an LLM or experienced researcher.** No tutorials. No pep talks.
- **Code examples are literal** — copy-paste ready.
- **Tables for decision points.** When the procedure branches on input.
- **No sales language.** "Easy", "powerful", "robust" — none of these. The skill earns trust by what it does.
- **Explicit failure modes named.** "If `jq` isn't installed, the hook fails open with a one-time advisory." Not vague handwaving.

## Subdirectory conventions

Most skills are SKILL.md only. When you need more:

| Subdir | Purpose | Example |
|---|---|---|
| `scripts/` | Reusable executables the agent invokes | `backpressure/scripts/{snapshot,record}.sh` |
| `runtime/` | Stateful CLI tools (Python, Go) the agent spawns | `experiment/runtime/submit.py` |
| `prompts/` | System prompts loaded into agent or subagent context | `onboard/prompts/interviewer-tier1.md` |
| `templates/` | User-facing files copied into the target on invocation | `onboard/templates/SOUL.md` |

**Don't put logic in SKILL.md.** Logic goes in `scripts/` or `runtime/`. SKILL.md describes *behavior*; the script *does* it.

**Don't create a `scripts/` subdir for one-off shell snippets.** Inline them in the SKILL.md procedure block. `scripts/` is for things invoked across multiple skill calls or by hooks.

## "When to invoke" section

Mandatory. The hardest part of writing a skill.

Good: specific triggers the agent can pattern-match.
- "Before any `git commit` of a non-trivial change."
- "After writing a new skill, hook, or doc."
- "When `git diff --stat` shows >300 lines added in a single concept."

Bad: vague aspirations.
- "When you want to ensure quality."
- "Before declaring something done."

Equally important: **"Do NOT invoke if..."**. Without anti-triggers, agents over-invoke. Examples from existing skills:

- "Do NOT invoke if the change is <5 lines or markdown-only — too trivial."
- "Do NOT invoke if a backpressure round just completed for this diff."

## "What good looks like"

The most-skipped section. Don't skip it.

A concrete example anchors the abstract description. It shows what success means in practice, including the messy details (multiple rounds, fixes applied, final outcome). This is also what the orchestrator reads when deciding whether the skill produced a good result vs slop.

Example from `clean/SKILL.md`:

```
A clean pass:

> 18 files changed, 47 insertions(+), 312 deletions(-)
> commit message: "refactor: collapse three credential-fetch wrappers into one"

That's a good clean pass. Negative line count is the sign of victory.
```

That single line tells future invokers: aim for negative net lines; collapse abstractions; the win is measurable.

## Bypass / escape hatches

Always document the bypass mechanism. Examples:

- `CLEAN_BYPASS=1 git commit ...` — env var override.
- `echo "<reason>" > .claude/state/bypass-next` — marker file consumed by hook.
- `--no-skills` — skill flag.
- `ROCKIE_DOC_BLOAT_STRICT=1` — strict-mode toggle.

Why document: bypass without docs becomes folklore. Folklore breaks when the harness migrates.

## How this connects to other skills

Skills compose. The composition is part of the skill. Examples:

- `/clean` connects to `/backpressure`: clean is itself a coding act, must be backpressure'd.
- `/codify-learnings` connects to `/backpressure`: applied learnings are diffs that need evaluation.
- `/propose-harness-change` connects to `/backpressure`: the proposal+verifier flow is fresh-context evaluation generalized.

Document the connections. Cross-link. A skill in isolation is hard to use; a skill embedded in a flow is obvious.

## Anti-patterns in SKILL.md authoring

- **Padding.** "This skill is a powerful tool for..." Cut. Get to the procedure.
- **Restating the description in the body.** The frontmatter description is the entry point; the body is *how*, not *what*.
- **Tutorials.** "First, you'll need to set up..." No. The agent reads the procedure once and invokes.
- **Disclaimers.** "Note that this is just a guideline..." No, it's a rule. If it's a guideline, don't write it.
- **Hedging.** "You might consider..." Either prescribe or don't write the section.
- **Imagined edge cases.** Document only failure modes you've actually hit. Speculation rots.
- **Forward-looking TODO sections.** "Future versions will support X." Cut. SKILL.md describes what the skill does *now*. TODOs go in proposals.

## A skeletal good SKILL.md

```markdown
---
name: foo
description: One-sentence trigger + purpose. Use when X. Run before Y.
---

# /foo — bar

One paragraph: what differentiates this skill, why it exists.

## When to invoke

- Trigger 1.
- Trigger 2.

Do NOT invoke if:
- Anti-trigger.

## What it does

1. Reads X.
2. Computes Y.
3. Writes Z.

## Procedure

\`\`\`bash
bash .claude/skills/foo/scripts/run.sh
\`\`\`

## Anti-patterns

- **Footgun 1** — why wrong, what to do instead.

## What good looks like

> [concrete example outcome]

## Bypass

- `FOO_SKIP=1` — skip the check.
```

That's it. ~60 lines, complete. Most skills should aim here.
