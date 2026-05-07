---
name: clean
description: Aggressive simplification + AI-slop reduction. Cut code, remove dead branches, dedupe docs, refactor for clarity. Run before significant commits and as a periodic hygiene pass.
---

# /clean

Coding agents accumulate slop fast. This skill is the periodic refactor
pass that fights it. It is *not* about adding things; it's about
removing them and tightening what's left.

## When to invoke

- Before a significant commit (especially after a long session).
- When `git diff --stat` shows >300 lines added in a single concept.
- When you notice the agent has created a third helper that does
  something the existing two already do.
- As a weekly hygiene pass.
- Whenever you find yourself writing a comment explaining what the
  code does (the comment is a tell — refactor the code instead).

## What it does

1. **Read all changed files** in the current branch vs main.
2. **Hunt for the slop categories** (see Slop Catalog below). Don't
   just spot-check — go through systematically.
3. **Cut.** Be aggressive. Defaults:
   - Removed dead code.
   - Removed unused imports/exports.
   - Removed defensive handling for cases that can't happen.
   - Removed comments that restate code.
   - Removed half-finished implementations (revert or finish, no third option).
   - Removed duplicated abstractions (pick one, delete the others).
4. **Verify docs are still accurate.** If the cuts changed behavior,
   update the relevant `docs/*.md`. Do NOT create new docs; extend
   existing ones (the doc-bloat-gate hook enforces this).
5. **Run tests/typecheck** in any affected area. If the cuts broke
   something, fix or revert — don't ship broken.
6. **Backpressure-evaluate the cleanup itself.** Cuts can introduce
   bugs as easily as adds. Re-run `/backpressure` on the cleanup diff.

## Slop catalog (what to hunt for)

- **Dead code.** Functions, classes, files no one imports.
- **Premature abstractions.** A wrapper around two callers; an interface
  with one implementor; a "factory" that hardcodes one thing.
- **Defensive shrubbery.** `try/except: pass`, default values for
  internal-only callers, validation of inputs that can't be malformed.
- **Comment slop.** "// returns the user", `// TODO: revisit`,
  "// added for the X flow", commented-out code blocks.
- **Doc dupes.** Same fact stated in three docs. Pick the best location;
  delete from the others; cross-link.
- **Version drift.** Code says X, doc says Y, plan says Z. Reconcile.
- **Half-implementations.** A function that handles two of three
  branches; tests that only cover the happy path; a feature flag that's
  always true.
- **AI fingerprints.** "Co-Authored-By: Claude", "🤖 Generated with",
  excessive emojis, formal language where the codebase is terse.
- **Bloated tests.** A test that asserts trivia (e.g., that a constant
  equals its literal value); duplicate test cases with one-line
  variations; tests that don't fail when the underlying code is broken.

## Procedure

```
# 1. Snapshot what we have:
git diff main --stat | head -50

# 2. Read the bigger files:
for f in $(git diff main --name-only); do echo "=== $f ==="; cat "$f"; done | head -2000

# 3. Cut. (This is the actual work — no script automates it.)

# 4. Verify (adjust per project):
# pytest -q   /  tsc --noEmit  /  go test ./...

# 5. Backpressure on the cleanup:
/backpressure
```

## Anti-patterns

- **Padding the cut with new "improvements."** Clean is *cut only*.
  New features go in their own commit.
- **Cleaning AI fingerprints by adding new fingerprints.** The cleanup
  itself is a coding act; backpressure it.
- **Cutting tests because they fail.** Failing tests are signals; don't
  delete the alarm to silence the fire.
- **Cleaning across multiple concerns in one commit.** One concept per
  commit. If the cleanup is large, split.

## What good looks like

A clean pass:

> 18 files changed, 47 insertions(+), 312 deletions(-)
>
> commit message: "refactor: collapse three credential-fetch wrappers into one"

That's a good clean pass. Negative line count is the sign of victory.
