---
name: tf-dce
description: Run the whole taskflow pipeline serially in one session for a single new task — draft the brief, curate it (triage, grill, plan, Checkpoint 1), execute it in a worktree, then present Checkpoint 2 and close it out to done. Use when the user hands you a new task description and wants it taken end-to-end now ("take this all the way", "/tf-dce <description>", "draft, plan and build X"). Do NOT use for working an existing queue (that's /tf-curate + /tf-execute on loops) or for capture-only (/tf-draft).
---

# Taskflow: draft → curate → execute, serially

Read `~/.claude/skills/tf/SKILL.md` first — it is the source of truth for every step referenced below. This skill only sequences it: **one** new task, **one** session, playing both the curator and executor roles in turn, ending at status `done`.

The task description is in the invocation arguments. If none was given, ask for it before doing anything else.

```
draft  →  curate  →  execute  →  curate (CP2)  →  done
          [CP1 ✋]               [CP2 ✋]
```

## Phase 1 — Draft

Run `~/.claude/skills/tf-draft/SKILL.md` on the description: real `date +%Y-%m-%d`, slugified filename in the queue location (`docs/tasks/` unless the repo says otherwise), the description **verbatim** as the Goal, `Status: draft`. Nothing more — no triage, no inferred scope.

Yes, this writes a file you are about to read back in the same session. That is the point: the brief, not this conversation, is what survives. Do not shortcut it.

## Phase 2 — Curate (up to `ready`)

Now you are the curator. Run Step 0 (environment check) and Step 1 (triage) from `tf/SKILL.md`, state the triage decision in one sentence, then take the brief through the route it earned:

- **Full stack:** flesh out the brief (Step 2) → grill (Step 3) → fold answers in, status `agreed` (Step 4) → plan → **Checkpoint 1** (Step 5).
- **Standard path:** flesh out the brief → plan → **Checkpoint 1**.
- **Direct path:** a 2–3 line mini-plan confirmed via your harness's batched-question tool (AskUserQuestion in Claude Code, `question` in opencode). Never skip even this confirm; never quick-confirm anything touching critical surface.

Save the approved plan into the brief's `## Plan` section and set status `ready`. Do not begin implementation before the user has approved the approach — Checkpoint 1 is not optional here just because the executor is the same session.

## Phase 3 — Execute (`ready` → `review`)

Switch to the executor role and run Step 6 as `tf-execute` defines it: claim the task first (status `in-progress` + worktree path in `**Worktree:**`), implement from the brief + `## Plan`, verify per the brief's Verification section and repo norms, write real output into `## Evidence`, commit, merge into local `main`, remove the worktree, record the merge commit hash, status `review`.

Differences from queue mode, because there is no second session:

- **Worktree is a judgment call, not a rule.** Queue mode forces one only because the main checkout belongs to the curator. Here, apply Step 0's test (dirty tree / parallel work in flight / risky enough that discarding cheaply matters). If you skip the worktree, write `none` in the brief and commit on a task branch off `main` instead.
- **Blocked is a conversation, not a state.** The user is present: if the Goal, Constraints, or Definition of done need to change, stop and ask them directly. Still record it as a scope event in the Decisions log with their sign-off — flipping to `blocked` and waiting is pointless when the human is one turn away.
- **Leave other people's tasks alone.** If another task in the queue is `in-progress`, a queue executor may be live in another terminal. Don't touch it, and don't let the serial rule stop you from finishing *this* task.
- **Never push to a remote.** Merging into local `main` is yours; pushing stays the user's call.

If context has degraded by the time you get here, restart over repair: the brief + plan are complete by construction, so a fresh session can pick up from `ready`/`in-progress` — say so rather than steering a confused context with corrections.

## Phase 4 — Curate again: Checkpoint 2 → done

Back to the curator, for the post-merge audit. Present **Checkpoint 2** in Step 6's order: evidence first (real output from `## Evidence`, never "tests pass"), then the diff guide tiered by risk — critical-surface files called out by name as read-every-line, standard files as review-the-shape, low-risk covered by the evidence. The worktree is gone, so read the diff from the recorded merge commit (`git show <hash>`).

- **Approved** → Step 7 close-out: tick every Definition-of-done item honestly in the brief, add anything non-obvious the task taught to the repo's memory file (CLAUDE.md/AGENTS.md), status `done`, move the file to `done/` if the repo uses that convention, remind about pushing `main`.
- **Rejected** → the change is already on local `main`. Decide with the user: fix forward, or `git revert` the merge commit. Fold the feedback into the brief (Decisions + Plan), clear `**Worktree:**` to `none`, status back to `ready`, and loop through Phase 3 again from a fresh worktree off current `main`.

## Rules

- **Both checkpoints are real stops.** One session doing every role is exactly the situation where they get quietly skipped. Approach approval before code; evidence before diff.
- **Every state transition hits the file.** Status field, Decisions log, Plan, Evidence — if a decision exists only in this conversation, the phase is not finished.
- **No wakeups, no loop.** This is a single serial run; never schedule a recurring wakeup or background loop here. Long-running or parallel work belongs in queue mode.
- **Triage still governs.** A config-change task gets the direct path and finishes in minutes. Running the full stack on something trivial is the anti-pattern the harness exists to prevent — downgrade and say so.
- **One task only.** Do not opportunistically pick up other `draft` or `ready` items you notice in the queue; mention them and move on.
