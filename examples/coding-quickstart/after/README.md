# after/

The result of running:

```bash
bash ~/.claude/skills/harness-builder/scripts/scaffold.sh "$(pwd)" coding
```

In a real run, this directory contains all the scaffold output:

- `app.py` (carried over from `../before/`)
- `CLAUDE.md` — the process doc
- `HARNESS-PLAN.md` — what was decided + dogfood checklist
- `.claude/settings.json` — hooks registered
- `.claude/hooks/` — 8 hook scripts + lib/git-helpers.sh
- `.claude/skills/` — 4 bootstrap skills
- `.claude/agents/` — 2 fresh-context subagent prompts
- `memory/MEMORY.md` — the index

Rather than checking those files into the example repo (where they'd duplicate the templates above and rot), this README points at the scaffold command.

To produce the literal `after/` state on your machine:

```bash
cp -r examples/coding-quickstart/before/. /tmp/quickstart/
cd /tmp/quickstart && git init -q
git -c user.email=test@example.com -c user.name=Dev add app.py
git -c user.email=test@example.com -c user.name=Dev commit -q -m "init"
bash ~/.claude/skills/harness-builder/scripts/scaffold.sh "$(pwd)" coding
diff -r examples/coding-quickstart/before/ /tmp/quickstart/
```

You'll see ~30 new files added and `app.py` unchanged.
