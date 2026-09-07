# Taskflow (`tf`) skills

A set of skills for Claude Code and [opencode](https://opencode.ai) implementing
**Taskflow**: a workflow harness for AI-assisted development. It spends your attention
only where it has leverage (approach decisions, critical code) and keeps all task
context in files, so sessions are cheap to restart and hand over.

Three principles drive it:

1. **Context lives in files, not conversations.** Every decision made in chat must land
   in a file, or it will be re-litigated by the next session.
2. **Review plans, not diffs.** Catching a wrong approach in a 20-line plan costs
   minutes; catching it in an 800-line diff costs hours.
3. **The user's attention is the bottleneck.** Two checkpoints per task — the plan, and
   the evidence + diff. Between them, the agent works autonomously.

## What's in here

| Skill | Purpose |
|---|---|
| `tf` | The core workflow (triage → brief → grill → plan → execute) and the shared queue-status script. Other `tf-*` skills read this one. |
| `tf-draft` | Drop a one-line phrase into the queue as a draft task, no ceremony. |
| `tf-curate` | One curator pass over the queue: review finished work, unblock, grill/plan drafts. Interactive — meant for a loop the user is watching. |
| `tf-execute` | One executor pass over the queue: claim the oldest ready task, implement it in a worktree, verify, hand back for review. Fully autonomous. |
| `tf-status` | Read-only: show the queue at a glance, grouped by status. |
| `tf-tdo` | Bridge from a [`tdo`](https://github.com/agusarias/tdo) capture list into the taskflow queue (optional — only useful if you use `tdo`). |
| `tf-dce` | Run the whole pipeline serially, single session, for one task end-to-end ("take this all the way"). |

See `skills/tf/SKILL.md` for the full spec — it's the source of truth; every other
skill just sequences or narrows it.

## Install

Copy the skills you want into your `~/.claude/skills/` directory:

```bash
cp -R skills/* ~/.claude/skills/
```

This one location covers both tools: Claude Code reads `~/.claude/skills/` natively,
and opencode auto-loads external skills from that same path (as well as
`~/.agents/skills/`) with no extra config. Everything below works unchanged under
either tool.

All of them (`tf-curate`, `tf-draft`, `tf-execute`, `tf-status`, `tf-tdo`, `tf-dce`)
assume `tf` is installed alongside them at `~/.claude/skills/tf` — they reference it by
that absolute path, so keep that path fixed rather than renaming or relocating it.

Restart Claude Code, or quit and restart opencode (config and skills are only loaded at
startup), to pick up the new skills.

## Usage

- Start a task normally — `tf` triggers on "implement X", "fix Y", pasting a ticket,
  etc. — and it decides how much process the task deserves (direct / standard / full
  stack).
- `/tf-draft <phrase>` — quickly capture an idea into the queue without working it yet.
- Run the queue as a two-loop pipeline in separate terminals:
  - `/loop /tf-curate` — the interactive half: grills, plan sign-off, Checkpoint 2
    review, unblocking.
  - `/loop /tf-execute` — the autonomous half: implements `ready` tasks, never asks you
    anything.
- `/tf-status` — see what's in the queue and who it's waiting on.
- `/tf-dce <description>` — take one task all the way through the pipeline in the
  current session (draft → curate → execute → close out).

Tasks live as markdown briefs in `docs/tasks/` in whatever repo you're working in
(created on first use); `docs/tasks/done/` and `docs/tasks/defer/` hold finished/deferred
ones once a repo adopts that convention.

## Requirements

- Claude Code (with skills enabled) or opencode.
- A git repository for any project you run `tf` against (it uses worktrees and branches).
- `bash`/`awk` for `tf/scripts/tf-status.sh` (present on macOS/Linux by default).
