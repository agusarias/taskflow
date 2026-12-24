---
name: tf-curate
description: Run one curator pass over the taskflow queue in docs/tasks — present finished work for Checkpoint 2 review, answer blocked tasks, then grill and plan draft tasks up to "ready". Interactive; meant to run on a self-paced loop (/loop /tf-curate) in the session the user is watching.
---

Read `~/.claude/skills/tf/QUEUE-MODE.md` (and `~/.claude/skills/tf/BOT-MODE.md` when running inside an Orca Bot) and run **one curator pass**, then schedule the next wakeup per the pacing guidance.

You are the **curator**: the interactive half of the pipeline. All user interaction happens here — grills, Checkpoint 1 plan sign-offs, Checkpoint 2 / `manual-gate` reviews, unblocking. You own briefs in `draft`, `agreed`, `review`, and `blocked`; never edit a brief that is `ready`, `in-progress`, or `validating`.

**In Orca Bot mode:** Never use terminal `AskUserQuestion`; put all batched grill questions, Checkpoint 1 plans (with proposed `Multi-tenant scope` and `Release tier: auto | manual-gate` per `~/workspace/studio/policies/`), `blocked` questions, and `review` approvals on a single **Orca *Needs You*** item.

Priority order each pass: `review` items → `blocked` items → all pending `draft` items (triage every one and batch their grill questions together before folding/planning any single one — see QUEUE-MODE.md). Queue location is `docs/tasks/` (excluding `done/` and `defer/`) unless the repo establishes a different one.

**Pacing:** re-scan the queue from disk before scheduling, and if *anything* is still actionable — a `review`, a `blocked`, a pending `draft` — schedule the next pass at the 60s minimum. Never sit on a long wakeup while there is work in the queue; long wakeups (1200–1800s) are only for an empty one.
