# Contributing back

> harness-builder is a *learning artifact*. Every person who uses it knows something the next person should inherit.

If you used this skill on a project and discovered:

- a hook that should have caught something but didn't (false negative),
- a hook that fires on something innocuous (false positive),
- a pattern in `references/pattern-catalog.md` that's missing or stated wrong,
- a CLAUDE.md template line that confused a fresh agent,
- a doc that took too long to grok,
- a portability bug (Linux vs macOS, missing `jq`, etc.),

…the upstream repo wants the fix. The contribution loop is built into the skill.

## The flow (60 seconds)

```bash
# From your local clone (typically ~/.claude/skills/harness-builder/):
cd ~/.claude/skills/harness-builder
bash scripts/contribute.sh <short-slug>
```

`contribute.sh`:

1. Verifies you're in a clone of harness-builder.
2. Verifies `gh` is installed and authenticated.
3. Forks the upstream to your GitHub account (if not already forked).
4. Creates a branch `improvement/<slug>` off `origin/main`.
5. Prints the next-step commands (edit, stage, commit, push, `gh pr create`).

You make the actual change yourself — the script doesn't try to guess what you want to fix. It just takes care of the GitHub ceremony.

## What to contribute

Good contributions:

- **A new pattern** — you spotted a recurring problem your harness should catch but doesn't. Add it to `references/pattern-catalog.md` with the same anatomy as the existing entries (What / Lives at / Install / Cost to skip / Reference impl). Cite the failure mode it prevents and how often you've hit it.
- **A bug fix** — a hook misfires, a script crashes on edge case, a portability gap. Add a regression test to `.github/workflows/ci.yml` if possible.
- **A doc clarification** — you got confused by something in `principles.md` or `harness-types.md`. Fix the wording. PRs that improve docs are first-class.
- **A new template** — e.g. a CLAUDE.md.python flavor with Python-specific defaults, or a hook adapter for a new language.
- **A research-extension implementation** — v1 leaves budget gate, autopilot, calibration, ZCM as 🔜. Working implementations of any of these are very welcome.

Tepid contributions (please don't):

- Style-only churn ("rename this variable for clarity") without substance.
- New features without a stated failure mode they prevent.
- Patterns from a single project that don't generalize.
- Doc rewrites that prefer your voice over the existing one.

## What "generalizable" means

The litmus test: would a *different* user, on a *different* project, want the same fix?

Examples:

- ✅ "The `is_git_commit` helper false-positives on `git-commit-tree`" → generalizable, fixes a portability bug for everyone.
- ✅ "Pattern catalog should include a 'commit-message-format' gate" → generalizable, captures a real pattern.
- ❌ "The CLAUDE.md template should mention my company's deploy process" → project-specific; goes in your project's CLAUDE.md, not the template.
- ❌ "Rename `principles.md` to `philosophy.md`" → preference; the existing wording is established.

If you're not sure: open the PR with the question explicit ("Is this generalizable?"). The maintainer would rather decline a PR than miss a real pattern.

## Provenance is part of the contribution

Every PR should include:

- **What changed** — the obvious one.
- **What motivated it** — the `[LEARN]` block, the bug repro, the doc-confusion you hit. This is the trust signal.
- **How you tested it** — dogfood receipt, regression test, or "ran scaffold + audit on a fresh dir."
- **Compatibility notes** — does this break harnesses scaffolded with the previous version? If yes, what's the migration?

The bundled commit/PR template (printed by `contribute.sh`) covers these.

## Cascade-subagent etiquette

If your contribution touches the agents (`templates/agents/*.md`) or the cascade ordering, please:

1. Read `references/principles.md#4-cascade-subagents-never-parallel` first.
2. State explicitly in the PR: does your change preserve cascade discipline, or does it introduce parallel evaluation? The latter needs a clear justification.
3. Don't optimize the cascade away for performance unless you've measured a real problem. The whole point of the cascade is to catch errors a single subagent would miss.

## License

By contributing, you agree your code is released under the MIT License (see `LICENSE`). No CLA required.

## A note on AI-generated PRs

This project welcomes AI-assisted contributions, with two conditions:

1. **The human is the author.** Conventional Commits author, no `Co-Authored-By: Claude` / `Generated with Claude` trailers, no `--no-verify` to bypass quality gates. (Yes, the project's own hooks block these. Live by the rules.)
2. **You verified the change works.** Don't open a PR you haven't dogfooded. The point of this skill is *not* to ship slop; PRs to it should hold the same bar.

If your AI assistant proposes a [LEARN]-block-derived improvement, run it through the same backpressure cycle the skill teaches: snapshot the diff, fresh-context evaluator subagent, iterate to ship verdict. *Then* open the PR.
