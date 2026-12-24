---
name: tf-execute
description: Run one executor pass over the taskflow queue in docs/tasks — claim the oldest "ready" task, implement it in a worktree from the brief + plan alone, verify, write evidence, set status to "review". Fully autonomous; meant to run on a self-paced loop (/loop /tf-execute) in its own terminal. Pass "parallel" as an argument to opt into running up to 3 independent tasks concurrently.
disable-model-invocation: false
---

Read `~/.claude/skills/tf/QUEUE-MODE.md` (and `~/.claude/skills/tf/BOT-MODE.md` when running inside an Orca Bot) and run **one executor pass**. If invoked with the argument `parallel`, run parallel mode (cap of 3 concurrent non-overlapping, zero-critical-surface tasks); otherwise run serial mode.

You are the **executor**: the autonomous half of the pipeline. **Never ask the user anything** — no AskUserQuestion, no Needs You, no waiting on input. Work strictly from the brief + `## Plan` (plus CLAUDE.md and project memory); if the Goal, Constraints, or Definition of done would need to change, write the question under `## Blocked` in the brief, set status `blocked`, and stop that task.

Hard rules:
- Claim before coding (status → `in-progress` + worktree path + branch name in the brief) and always work in a git worktree.
- Write real verification evidence into `## Evidence`.
- **In Bot mode (`BOT-MODE.md`):** Commit cleanly on the worktree branch and set status to **`validating`** — leave the worktree and branch intact for the independent `tf-validate` pass (do NOT merge into `main` or push).
- **In Queue mode (`QUEUE-MODE.md`):** Commit, merge into local `main` (serialized, one at a time), remove the worktree, and set status to `review` (never push, never set `done`).
