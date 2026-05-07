# Worked example: coding harness, 90 seconds

What this shows: a fresh project with one over-nested Python function. We scaffold an `harness-builder`, attempt a commit, watch the harness block it, run backpressure, watch it allow the commit.

## Setup (do this yourself to follow along)

```bash
# Fresh repo, one ugly function.
mkdir -p /tmp/quickstart && cd /tmp/quickstart
git init -q
cat > app.py <<'EOF'
def process(records):
    out = []
    for r in records:
        if r["status"] == "active":
            for field in r["fields"]:
                if field["type"] == "score":
                    if field["value"] > 0:
                        if field["value"] < 100:
                            out.append({
                                "id": r["id"],
                                "score": field["value"]
                            })
    return out
EOF
git add app.py && git -c user.email=test@example.com -c user.name=Dev commit -q -m "init"

# Scaffold the harness.
bash ~/.claude/skills/harness-builder/scripts/scaffold.sh "$(pwd)" coding
```

The scaffold prints:

```
scaffolded:
  /tmp/quickstart/CLAUDE.md
  /tmp/quickstart/HARNESS-PLAN.md
  /tmp/quickstart/.claude/settings.json
  /tmp/quickstart/.claude/hooks/  (8 hooks + lib/)
  /tmp/quickstart/.claude/skills/ (4 skills)
  /tmp/quickstart/.claude/agents/ (2 agents)
  /tmp/quickstart/memory/MEMORY.md

Next steps:
  1. Read /tmp/quickstart/HARNESS-PLAN.md — review the classification and pattern checklist.
  2. Run the dogfood checklist (in HARNESS-PLAN.md). Do NOT skip.
```

## Run the dogfood

Inside Claude Code (or by piping JSON manually as below), the hooks now enforce the rules.

### 1. SessionStart orientation prints

```bash
bash .claude/hooks/session-report.sh
```

```
=== session-report ===

Conventions (non-negotiable):
  - Author: human author on every commit. NO AI trailers. No --no-verify. No --amend.
  - Sub-agents: cascade, one at a time, never parallel.
  - Backpressure: after non-trivial changes, invoke /backpressure (subagent
    evaluates as the user) before declaring done.
  ...
```

### 2. AI trailer blocked

```bash
echo '{"tool_input":{"command":"git commit -m \"feat: x\\n\\nCo-Authored-By: Claude\""}}' \
  | bash .claude/hooks/enforce-author.sh
echo "exit=$?"
```

```
blocked: commit message contains an AI trailer. no AI trailers, ever. author is the human, period.
exit=2
```

### 3. Bypass-flag blocked

```bash
echo '{"tool_input":{"command":"git commit -m feat --no-verify"}}' \
  | bash .claude/hooks/enforce-author.sh
echo "exit=$?"
```

```
blocked: --no-verify is not allowed. fix the underlying hook failure instead.
exit=2
```

### 4. Backpressure-less commit blocked

Make a change to the over-nested file:

```bash
sed -i.bak 's/active/ACTIVE/' app.py && rm app.py.bak
git add app.py
echo '{"tool_input":{"command":"git commit -m feat"}}' \
  | bash .claude/hooks/pre-commit-quality-gate.sh
echo "exit=$?"
```

```
BLOCKED: no record of /backpressure on this change (target: /tmp/quickstart).

Before committing, you MUST invoke the backpressure skill:
  1. cd /tmp/quickstart && bash <skill>/.claude/skills/backpressure/scripts/snapshot.sh
  2. Launch the user-perspective-evaluator subagent (Agent tool, subagent_type=Explore)
  3. Iterate until the verdict is "ship".
  4. cd /tmp/quickstart && bash <skill>/.claude/skills/backpressure/scripts/record.sh ship <rounds>
  5. Re-attempt the commit.
exit=2
```

### 5. Run backpressure, then commit allowed

```bash
bash .claude/skills/backpressure/scripts/snapshot.sh
# → writes a snapshot file with diff + plan goal

# (in real Claude Code: Agent tool with subagent_type=Explore using
# .claude/agents/user-perspective-evaluator.md as the prompt)

# Suppose the verdict comes back as "fix" — apply fixes, re-snapshot.
# Eventually verdict=ship:
bash .claude/skills/backpressure/scripts/record.sh ship 1

echo '{"tool_input":{"command":"git commit -m feat"}}' \
  | bash .claude/hooks/pre-commit-quality-gate.sh
echo "exit=$?"
```

```
recorded: verdict=ship rounds=1 cwd=/tmp/quickstart sha=abc12345
exit=0
```

### 6. [LEARN] block captured

In a real Claude session, emit `[LEARN]<body>[/LEARN]` mid-output. The Stop hook captures it:

```
$ cat memory/learnings.jsonl
{"timestamp":"2026-05-06T22:02:31Z","body":"backpressure works on tiny changes too — slop hides in 5-line diffs as much as 500-line ones"}
```

## What just happened

The harness enforced **5 things** without any skill the agent had to remember:

1. **No AI trailers** in commit messages (rule encoded in `enforce-author.sh`).
2. **No bypass flags** (same hook).
3. **Backpressure required** before non-trivial commits (rule encoded in `pre-commit-quality-gate.sh`).
4. **Diff-aware verification** — backpressure verdict is tied to a specific diff hash; if you change the code after recording "ship," the next commit re-blocks.
5. **Mid-session insights captured** automatically.

If you'd written a CLAUDE.md sentence saying "please don't put AI trailers in commits," the agent would have ignored it on turn 12. The hook makes it impossible to forget.

## Compare before/after

```
diff -r before/ after/
```

In `before/`: just an `app.py`. In `after/`: the same `app.py` plus 30 files of harness machinery, all working, all enforcing the principles in `references/principles.md` of the parent skill.

That's it. Drop the harness in *first* on any new project. Layer your favorite agent-orchestration patterns on top.
