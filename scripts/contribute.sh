#!/usr/bin/env bash
# contribute.sh — fork the upstream harness-builder, branch, and open a PR
# with an improvement you discovered while using the skill.
#
# Why: this skill is a learning artifact. If you found a better hook, a
# new pattern, a clearer doc, or a bug — the next person to clone deserves
# the fix. This script makes opening a PR a 60-second ceremony, not a yak
# shave.
#
# Usage:
#   bash contribute.sh                          # interactive walkthrough
#   bash contribute.sh <slug>                   # branch slug (becomes branch + PR title)
#   bash contribute.sh <slug> --proposal <file> # apply a proposal markdown file
#
# Requires: gh CLI (https://cli.github.com), authenticated.

set -euo pipefail

slug="${1:-}"
proposal_file=""
for ((i=1; i<=$#; i++)); do
  if [[ "${!i}" == "--proposal" ]]; then
    next=$((i + 1))
    proposal_file="${!next:-}"
  fi
done

# 1. Verify cwd is a clone of harness-builder.
if [[ ! -f SKILL.md ]] || ! grep -q '^name: harness-builder' SKILL.md 2>/dev/null; then
  cat >&2 <<EOF
error: this doesn't look like a clone of harness-builder.

  cd to your local clone (typically ~/.claude/skills/harness-builder/) and re-run.

  If you don't have a clone yet:
    git clone https://github.com/saml212/harness-builder ~/.claude/skills/harness-builder
EOF
  exit 1
fi

# 2. Verify git + gh.
if ! command -v git >/dev/null 2>&1; then
  echo "error: git not installed." >&2
  exit 1
fi
if ! command -v gh >/dev/null 2>&1; then
  echo "error: gh CLI required (https://cli.github.com/)." >&2
  exit 1
fi
if ! gh auth status >/dev/null 2>&1; then
  echo "error: gh not authenticated. run 'gh auth login' first." >&2
  exit 1
fi

# 3. Determine upstream + me.
upstream_url="$(git remote get-url upstream 2>/dev/null || git remote get-url origin)"
upstream_owner_repo="$(echo "$upstream_url" | sed -E 's#.*github.com[/:]([^/]+/[^/.]+)(\.git)?$#\1#')"
upstream_owner="${upstream_owner_repo%/*}"
upstream_repo="${upstream_owner_repo##*/}"
me="$(gh api user -q .login)"

echo "upstream:  $upstream_owner/$upstream_repo"
echo "you:       $me"
echo ""

# 4. Fork to your account if you don't already own upstream.
if [[ "$upstream_owner" != "$me" ]]; then
  if ! gh repo view "$me/$upstream_repo" >/dev/null 2>&1; then
    echo "creating fork at $me/$upstream_repo..."
    gh repo fork --remote=true --remote-name=fork || true
  else
    echo "fork already exists at $me/$upstream_repo."
    if ! git remote get-url fork >/dev/null 2>&1; then
      git remote add fork "git@github.com:$me/$upstream_repo.git"
    fi
  fi
  push_remote="fork"
else
  push_remote="origin"
fi

# 5. Pick a branch slug.
if [[ -z "$slug" ]]; then
  echo ""
  read -rp "Branch slug (kebab-case, describes the improvement): " slug
fi
if [[ -z "$slug" ]]; then
  echo "error: branch slug required." >&2
  exit 1
fi
slug="${slug//[^a-zA-Z0-9-]/-}"
branch="improvement/$slug"

# 6. Make sure we're up-to-date with upstream main.
git fetch origin main >/dev/null 2>&1 || true

if git show-ref --verify --quiet "refs/heads/$branch"; then
  git checkout "$branch"
  echo "switched to existing branch: $branch"
else
  git checkout -b "$branch" origin/main 2>/dev/null || git checkout -b "$branch"
  echo "created branch: $branch"
fi

# 7. If a proposal file was supplied, copy it into a docs slot for review.
if [[ -n "$proposal_file" && -f "$proposal_file" ]]; then
  mkdir -p docs/proposals
  cp "$proposal_file" "docs/proposals/$slug.md"
  echo ""
  echo "proposal copied to docs/proposals/$slug.md"
  echo "review and edit it, plus the actual code change(s), then continue."
fi

# 8. Print the next-step commands.
cat <<EOF

────────────────────────────────────────────────────────────────────
Next steps:

  1. Make your change. Edit the file(s) under templates/, references/,
     scripts/, etc. Real bugs and pattern additions are most welcome.

  2. Stage + commit:
       git add <files>
       git commit -m "<conventional message>"

  3. Push to your fork:
       git push -u $push_remote $branch

  4. Open the PR. Either:
       gh pr create --base main --head $me:$branch \\
         --title "<short title (matches commit type if possible)>" \\
         --body-file <(cat <<'BODY'
## What

<one paragraph: what changed and why>

## Provenance

I discovered this while using harness-builder on a project. The
[LEARN] block / observation that motivated this:

> <paste the body, or describe>

## Tested

<how you verified it works in your project; cite the dogfood receipt if any>

## Compatibility

<does this break existing harnesses scaffolded with the previous version?
 if yes, describe the migration>
BODY
)

     ...or run \`gh pr create -w\` to open the PR form in the browser.

  5. Once merged, you can pull the upstream change into your clone:
       git checkout main && git pull origin main

────────────────────────────────────────────────────────────────────

That's the loop. Future users of harness-builder will inherit your fix.
Thank you.
EOF
