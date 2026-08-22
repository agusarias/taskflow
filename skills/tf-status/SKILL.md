---
name: tf-status
description: Show the taskflow queue at a glance — every task in docs/tasks grouped by status (blocked, review, in-progress, ready, agreed, draft), with done/deferred counts. Use when the user asks "/tf-status", "what's in the queue", "task status", "what's pending", "what's in flight", or otherwise wants the state of taskflow work without starting or advancing a task. Read-only; it never edits a brief or moves a task forward.
---

# Taskflow: queue status

Run the script, show the user its output, add a short read of what it means. Nothing else — this skill does not triage, plan, execute, or change any status.

## Steps

1. **Run it**, from the repo the user is working in:

   ```bash
   ~/.claude/skills/tf/scripts/tf-status.sh
   ```

   Flags, when the request calls for them: `--all` (also list `done/` and `defer/`, not just their counts), `--json` (machine-readable), `-q <dir>` (queue somewhere other than `<git root>/docs/tasks`).

2. **Show the real output.** Paste it, don't retype or summarize it away — the grouping and counts *are* the answer. Never answer this from memory or from earlier in the conversation; statuses move between sessions.

3. **Add two or three lines of read**, and only what the output supports:
   - What is waiting on the **user**: `review` items (a Checkpoint 2 is due) and `blocked` items (the executor has a question). These come first — they're the ones nothing else can move past.
   - What is waiting on an **executor**: `ready` items, and whether something is already `in-progress` (the serial rule means one in flight blocks the rest).
   - What is waiting on the **curator**: `draft` and `agreed` items.
   - Anything odd: an `unknown` status is a malformed brief header; an `in-progress` task whose worktree path no longer exists is a stale claim worth flagging.

4. **Offer the obvious next step** in one line — `/tf-curate` when the user's own queue is what's backed up, `/tf-execute` when `ready` work is waiting — but don't start it. Wait for them to ask.

If the user asks about one specific task, then open that brief and report its Goal, Plan state, and Decisions; the script only carries header fields.

Exit code 2 means the repo has no `docs/tasks/` — say the queue doesn't exist here rather than inventing one, and mention `/tf-draft` as the way to start one.

Background: `~/.claude/skills/tf/SKILL.md`'s "Queue status" section and `~/.claude/skills/tf/QUEUE-MODE.md` define the statuses and who owns each one. Read them only if the user's question goes past what the listing shows.
