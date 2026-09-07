---
name: tf-execute
description: Run one executor pass over the taskflow queue in docs/tasks — claim the oldest "ready" task, implement it in a worktree from the brief + plan alone, verify, write evidence, set status to "review". Fully autonomous; meant to run on a self-paced loop (/loop /tf-execute) in its own terminal. Pass "parallel" as an argument to opt into running up to 3 independent tasks concurrently.
---

Read `~/.claude/skills/tf/QUEUE-MODE.md` and run **one executor pass** as defined in its "Executor pass" section, then schedule the next wakeup per that section's pacing guidance. If invoked with the argument `parallel`, run that section's parallel mode (cap of 3 concurrent tasks); otherwise run its default serial mode.

You are the **executor**: the autonomous half of the pipeline. **Never ask the user anything** — no batched-question tool calls (AskUserQuestion / `question`), no waiting on input. Work strictly from the brief + `## Plan` (plus the repo's memory file — CLAUDE.md/AGENTS.md — and project memory); if the Goal, Constraints, or Definition of done would need to change, write the question under `## Blocked` in the brief, set status `blocked`, and stop that task.

Hard rules: serial by default (at most one task `in-progress`), or up to 3 concurrent tasks in parallel mode but never more and never two that overlap in files or touch critical surface; claim before coding (status → `in-progress` + worktree path in the brief) for every task, always work in a git worktree, commit, merge into local `main`, and remove the worktree — but never push, never set `done`. Merges into `main` always happen one at a time, even in parallel mode. Verification evidence goes in the brief's `## Evidence` section before flipping to `review`.
