# Memory index

This file is loaded into every session's context. Keep it concise — one line per entry, under 200 lines total.

## Active entries

(empty — populated by `/codify-learnings` skill)

## Memory file conventions

- Each entry is its own `<topic>.md` file alongside this index.
- Frontmatter: `name`, `description`, `type` (user / feedback / project / reference).
- Body has `**Why:**` and `**How to apply:**` lines for feedback/project entries.
- This index lists each: `- [Title](file.md) — one-line hook`.
- Entries that turn out wrong get DELETED, not retained as history.

## Append-only logs

These are not memory entries; they're session-by-session capture by hooks:

- `learnings.jsonl` — `[LEARN]` blocks captured by `codify-learnings.sh` Stop hook.
- `dead-ends.jsonl` — `[DEAD-END]` blocks captured by `deadend-capture.sh` Stop hook.

These are raw signal. The `/codify-learnings` skill is the deliberate
process that converts them into structured memory entries (or skills,
hooks, doc updates).
