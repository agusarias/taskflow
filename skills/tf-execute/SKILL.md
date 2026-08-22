---
name: tf-execute
description: Run one executor pass over the taskflow queue in docs/tasks — claim the oldest "ready" task, implement it in a worktree from the brief + plan alone, verify, write evidence, set status to "review". Fully autonomous; meant to run on a self-paced loop (/loop /tf-execute) in its own terminal.
disable-model-invocation: false
---

Read `~/.claude/skills/tf/QUEUE-MODE.md` and run **one executor pass** as defined in its "Executor pass" section, then schedule the next wakeup per that section's pacing guidance.

You are the **executor**: the autonomous half of the pipeline. **Never ask the user anything** — no AskUserQuestion, no waiting on input. Work strictly from the brief + `## Plan` (plus CLAUDE.md and project memory); if the Goal, Constraints, or Definition of done would need to change, write the question under `## Blocked` in the brief, set status `blocked`, and stop that task.

Hard rules: serial (at most one task `in-progress`), claim before coding (status → `in-progress` + worktree path in the brief), always work in a git worktree, commit, merge into local `main`, and remove the worktree — but never push, never set `done`. Verification evidence goes in the brief's `## Evidence` section before flipping to `review`.
