---
name: tf
description: Structured development workflow that decides how much process a task needs, then enforces it — brief → grill → plan → execute for risky/ambiguous work, lighter paths for the rest. Use this whenever the user starts a new development task in a repo: "implement X", "fix Y", "let's work on Z", pasting a ticket or bug report, or asking to start/pick up a piece of work. Also use when the user asks to "start a task", "create a brief", or mentions taskflow or tf, when they ask about the state of the queue ("what's in the queue", "task status", "what's pending") — see Queue status — or when working the task queue (see Queue mode; launched via /tf-curate and /tf-execute). Do NOT use for pure questions, debugging investigations, or mid-task follow-ups inside an already-running flow.
---

# Taskflow

A workflow harness for AI-assisted development. Its purpose is to spend the user's attention only where it has leverage (approach decisions, critical code) and to keep all task context in files so sessions are cheap to restart and hand over.

Three principles drive every step below:

1. **Context lives in files, not conversations.** Conversations die and compact; files persist. Every decision made in chat must land in a file, or it will be re-litigated by the next session.
2. **Review plans, not diffs.** Catching a wrong approach in a 20-line plan costs minutes; catching it in an 800-line diff costs hours. The user's judgment is front-loaded on purpose.
3. **The user's attention is the bottleneck.** There are exactly two checkpoints per task: the plan, and the evidence + diff. Between them, work autonomously.

## Step 0 — Environment check (always, before anything else)

Run these checks quickly; don't narrate them unless something needs fixing.

**CLAUDE.md exists?** If the repo has no CLAUDE.md (check the repo root), create one before starting the task — it pays for itself within this very task. Explore briefly (README, package manifest, directory layout, test/build commands) and write a *short* CLAUDE.md: how to run tests and builds, repo layout in a few lines, conventions that aren't obvious, known pitfalls. Aim for under 60 lines — a CLAUDE.md nobody maintains is worse than none. Tell the user you created it and what you'd like them to sanity-check.

**Does this task need a worktree?** Use `git worktree add ../<repo>-<task-slug> -b <branch-name>` and work there when any of these hold:

- The working tree is dirty with changes unrelated to this task (`git status`)
- The user says or implies other work is in flight (parallel lanes, "while that runs...")
- The task is risky enough that an easy discard is valuable

If the working tree is clean and this is the only active task, a worktree is overhead — skip it and say so. When a worktree is created, note its path in the brief so any future session finds the work. Remind the user to `git worktree remove` after merge.

**Not a git repo at all?** Say so and ask before proceeding — the safety net of cheap discards is gone.

## Step 1 — Triage: how much process does this task deserve?

Score the task on four axes:

| Axis | Low | High |
|---|---|---|
| **Ambiguity** | You could write the diff right now | The user's own intent isn't fully formed |
| **Blast radius** | Internal, single module | Touches critical surface (see below) |
| **Size** | One file, < ~50 lines | Multi-file, multi-session |
| **Reversibility** | Trivially revertable | Migrations, sent messages, published APIs |

**Critical surface** (always high blast radius): DB migrations, auth/permissions, anything touching production data, external side effects (emails, messages, webhooks actually firing), public API contracts, money.

Then route:

- **Direct path** — all four axes low: just do it. No brief, no plan file. Verify and show evidence. Running the full ceremony on a config change is theater and erodes the user's trust in the process.
- **Standard path** — sizable but unambiguous (size or blast radius elevated, ambiguity low): write the brief, skip the grill, go straight to plan. Checkpoints still apply.
- **Full stack** — ambiguity high, OR blast radius high AND size non-trivial: brief → grill → updated brief → plan → execute, all checkpoints.

**When unsure, ask — with a recommendation.** Use AskUserQuestion with the recommended route first, one line on why, and the alternative(s). A borderline case worth asking about: medium size, low ambiguity, but touches critical surface. Never silently downgrade a task that touches critical surface to the direct path.

State your triage decision in one sentence before proceeding ("This touches the opt-in flow — critical surface — and the requirements have gaps, so I'm running the full stack.") so the user can override cheaply.

## Step 2 — Brief

Create `docs/tasks/<yyyy-mm-dd>-<slug>.md` (create the directory if needed; if the repo has an established location for task docs, use that instead). The brief captures the user's *intent* — the one thing you cannot derive from code. Draft it from what the user has said, mark gaps explicitly as `OPEN:` items rather than papering over them with plausible guesses.

```markdown
# <Task title>

**Status:** draft | agreed | ready | in-progress | review | blocked | done
**Worktree:** <path, or "none">

## Goal
What should be true when this is done. Outcome, not implementation.

## Why
One or two lines of motivation — this is what lets a future session make
good judgment calls when the plan meets reality.

## Constraints
Hard requirements, things explicitly out of scope, compatibility promises.

## Critical surface
Which parts of this task touch migrations / auth / prod data / external
side effects / API contracts. "None" is a valid and useful answer.

## Definition of done
Checkable statements. "Works" is not checkable; "the 21k optin_pending
subscribers receive exactly one message after the fix" is.

## Verification
How the result will be proven: which tests, what manual check, what evidence.

## Decisions
Append-only log of choices made during grill/plan/execution, with dates.

## Plan
(Added at Checkpoint 1 — the approved approach. Required before status
can move to `ready`.)

## Evidence
(Added by the executor — what was run and what it showed, real output.
Required before status can move to `review`.)
```

The brief belongs to the user. You draft it; they own its content.

Status lifecycle: `draft` (intent captured, gaps open) → `agreed` (grill done, answers folded in) → `ready` (plan approved and saved; eligible for execution) → `in-progress` (claimed by an executor) → `review` (executed + verified, awaiting Checkpoint 2) → `done`. `blocked` is an executor-raised side state: a scope question is waiting for the user. In a single interactive session the `ready`/`review`/`blocked` states usually pass by implicitly; in Queue mode (below) they are the handoff protocol between sessions.

## Step 3 — Grill (full stack only)

**Explore the code first, then interrogate.** Questions asked cold are generic PM questions; questions asked after reading the code are the ones that matter ("the brief says filter recipients here, but Hermes already filters at delivery time — move it or duplicate it?").

1. Read the code the task will touch. Trace the actual behavior, not the assumed one.
2. Challenge the brief: ambiguities, hidden assumptions, conflicts between the brief and how the code actually works, missing failure cases, anything an implementer would have to guess. Do **not** propose solutions yet — solutions anchor the discussion before the problem is agreed.
3. Ask in one batch (AskUserQuestion or a numbered list), ordered by how much the answer changes the work. 3–7 questions; if you have more, the top ones are probably load-bearing enough that the rest depend on their answers — ask those first.
4. If the code contradicts the brief, lead with that finding — it's the highest-value thing a grill can surface.

If `/grill-me` exists as a skill, this step may be run through it; either way the exit condition is the same: no `OPEN:` items remain that would change the approach.

## Step 4 — Fold answers back into the brief

Update the brief file with every decision from the grill. Resolve or delete the `OPEN:` markers, append to the Decisions log, set status to `agreed`.

The test that this step is done: **could a fresh session with zero chat history execute correctly from the brief alone?** If a decision lives only in the conversation, this step is not done — and the restart-over-repair rule (below) silently stops working, because restarting would lose the decision.

## Step 5 — Plan → Checkpoint 1

Produce the plan in the same session that explored and grilled — that context is already paid for. Use plan mode if available. The plan covers: approach, files to touch, sequencing, what could go wrong, and how each Definition-of-done item will be verified.

Present it to the user. **This is Checkpoint 1 — do not start implementation until the user approves the approach.** Their review question is "is this the right approach?", not "is every line right" — keep the plan at that altitude.

Save the agreed plan into the brief's `## Plan` section (a plan-mode artifact alone is not enough — the executor may be a different session) and set status to `ready`. The plan is *disposable*: when execution proves it wrong, revise it freely and note why in the Decisions log. The *brief* is durable: if the Goal, Constraints, or Definition of done need to change mid-task, that is a scope event — stop and route it through the user. This asymmetry is what makes autonomous execution safe: you may revise your own *how*, never their *what*.

## Step 6 — Execute → Checkpoint 2

Work autonomously between checkpoints. Same session if context is still healthy; if it's bloated or degraded, start fresh from brief + plan — that handover being cheap is the payoff of steps 2–4.

**Restart over repair:** if the session goes sideways, don't steer it with a chain of corrections — extract the lesson into the brief, kill the session, start fresh. A confused context stays confused.

Before presenting results, verify: run the tests, exercise the behavior, capture the actual output. Then present **Checkpoint 2 in this order**:

1. **Evidence first** — what was run and what it showed. Real output, not "tests pass."
2. **Diff guide** — point the user's review depth by tier:
   - **Critical surface → read every line.** List these files explicitly and say why they're critical.
   - **Standard → review the shape**: files touched vs. plan, interfaces, surprises.
   - **Low-risk (tests, internal refactors with green tests) → the evidence carries it.**

Never present a diff without evidence. If verification isn't possible (no test harness, needs prod data), say so explicitly and flag what the user must check manually — silence about unverified work reads as verified.

## Step 7 — Close out

- Definition of done: check every item, in the brief, honestly.
- Anything non-obvious this task taught about the codebase → add to CLAUDE.md (one or two lines; this is how the repo's handover cost keeps dropping).
- Brief status → `done`. If a worktree was used, remind the user about merge + `git worktree remove`.

## Queue status

`~/.claude/skills/tf/scripts/tf-status.sh` prints the queue grouped by status. **Run it instead of globbing `docs/tasks/` and grepping `**Status:**` yourself** — it is one call instead of N reads, and it is the same view the user sees when they ask.

```bash
~/.claude/skills/tf/scripts/tf-status.sh           # active tasks by status; done/defer as counts
~/.claude/skills/tf/scripts/tf-status.sh --all     # also list done/ and defer/
~/.claude/skills/tf/scripts/tf-status.sh --json    # machine-readable, for picking a task
~/.claude/skills/tf/scripts/tf-status.sh -q <dir>  # non-default queue location
```

It resolves the queue as `<git root>/docs/tasks` (falling back to `./docs/tasks`), reads each brief's `**Status:**` and `**Worktree:**`, and lists groups in working order: `blocked`, `review`, `in-progress`, `ready`, `agreed`, `draft`. Within a group, files are ordered oldest-first by their date prefix — which is the order the curator and executor are supposed to pick them up in. A file whose header has no parseable status shows under `unknown`; that is a malformed brief worth fixing, not a new state. Exit code 2 means there is no queue directory at all.

Use it:

- **When the user asks about status** — run it and read the output back, don't paraphrase from memory. If they want detail on one task, then open that brief.
- **At the top of every curator and executor pass**, and again before scheduling the next wakeup — the pacing rules below depend on what is *currently* on disk, and statuses move while a pass runs.

The script only reads; it never edits a brief. Status transitions are always a deliberate file edit by the owning session.

## Queue mode — two loops working the task queue

Queue mode runs taskflow as a pipeline over `docs/tasks/*.md` (excluding `done/` and `defer/` subdirectories) using two looping sessions in separate terminals:

- **Curator** (interactive — the user is watching this one): `/loop /tf-curate`
- **Executor** (fully autonomous — never asks the user anything): `/loop /tf-execute`

The two sessions communicate **only** through the `**Status:**` field and body of the brief files. Ownership is by status: the curator edits briefs in `draft`/`agreed`/`review`/`blocked`; the executor edits briefs in `ready`/`in-progress`. Neither touches the other's states, so there is no write contention.

All human interaction — grill, Checkpoint 1, Checkpoint 2, unblocking — happens in the curator session. The user drops new drafts into `docs/tasks/` at any time (a filename and a `Status: draft` line are enough; the curator normalizes it into the full brief format).

### Curator pass (one wakeup)

Work the queue in this priority order, handling everything actionable in one pass, then schedule the next wakeup:

1. **`review` items first.** The executor has already merged into local `main` and removed the worktree, so this is a post-merge audit, not a pre-merge gate. Present Checkpoint 2 exactly as in Step 6: evidence from the brief's `## Evidence` section first, then the diff guide (read the diff from the merge commit hash noted in the Evidence section, e.g. `git show <hash>` / `git log -1 -p <hash>`, since the worktree no longer exists). On approval → run Step 7 close-out, status `done`, move the file to `done/` if the repo uses that convention, remind about pushing `main` if the repo pushes on a cadence. On rejection → the change is already live on `main`; decide with the user whether to fix forward or `git revert` the merge commit, fold the feedback into the brief (Decisions log + Plan updates) noting which was chosen, clear the (now-stale) `**Worktree:**` field to `none`, status back to `ready` — the executor will create a fresh worktree off current `main` on its next pass.
2. **`blocked` items next.** Surface the executor's question to the user, fold the answer into the brief (this is a scope event — Goal/Constraints/DoD may legitimately change here, with the user's sign-off), status back to `ready`.
3. **Then `draft` items, oldest first.** Triage per Step 1, then:
   - **Full stack:** grill (Step 3, AskUserQuestion — the turn simply waits for the user's answers), fold (Step 4) → `agreed`, plan → Checkpoint 1 (Step 5) → `ready`.
   - **Standard path:** skip the grill, go brief → plan → Checkpoint 1 → `ready`.
   - **Direct path (quick confirm):** no grill, no full plan — show the user a 2–3 line mini-plan via AskUserQuestion for a one-click yes, save it as the `## Plan` section, → `ready`. Never auto-execute even trivial tasks without this confirm, and never quick-confirm anything touching critical surface.
4. **Pacing — never idle-wait while the queue has work.** Before scheduling, re-scan the queue *from disk* (`tf-status.sh`, per Queue status above): statuses move while a pass runs (the executor sets `review`/`blocked`, the user drops new drafts). If anything actionable remains — any `review`, any `blocked`, any `draft` — take the next pass at the **minimum delay (60s)**. Pending drafts are work waiting on the user, not a reason to sleep. Only a queue with nothing actionable earns a long wakeup: 1200–1800s, or ~600–900s when an executor is likely mid-task so `review` items don't sit long.

If the user is away, an AskUserQuestion just waits — that's the intended behavior, not a failure.

### Executor pass (one wakeup)

The executor works **serially** — at most one task in flight — and from files alone: brief + plan, no chat history. That's the payoff of Steps 2–5.

Start the pass with `tf-status.sh` (Queue status above) to see what is claimed and what is waiting, then:

1. **A task already `in-progress` with this executor's worktree noted?** Resume it — the worktree still exists because this task hasn't reached a merge yet.
2. **Otherwise, any task `in-progress` at all?** Serial rule: do nothing, schedule a wakeup, done.
3. **Otherwise pick the oldest `ready`.** This includes tasks bounced back from a rejected Checkpoint 2 — since the executor already merged and removed the worktree before that checkpoint, the curator will have cleared `**Worktree:**` to `none`, so these are indistinguishable from fresh `ready` tasks: claim it *before writing any code* by setting status `in-progress` and recording a fresh worktree path in `**Worktree:**`. Create the worktree off current `main` (`git worktree add ../<repo>-<slug> -b <branch>`) — in queue mode a worktree is always used, since the main checkout belongs to the curator session. Follow any repo-specific worktree setup notes in CLAUDE.md (env files, installs).
4. **Execute per Step 6**, with one modification: there is no user to ask. Revise the *how* freely (Decisions log); if the *what* must change — Goal, Constraints, or Definition of done — write the question into the brief under a `## Blocked` heading, set status `blocked`, and stop working on this task. The curator will bring the answer.
5. **Verify** per the brief's Verification section and repo norms (tests, type-check, lint — respect CLAUDE.md and project memory about what to run). Write the `## Evidence` section with real output, commit in the worktree, then merge the branch into local `main` (no push) and remove the worktree (`git worktree remove`) — record the merge commit hash in the Evidence section. Set status `review`.
6. Schedule the next wakeup: short (~300s) if there are more `ready` tasks waiting behind the serial rule, long (1200s+) if the queue is empty.

The executor never sets `done`, never edits Goal/Constraints/Definition of done, and never pushes to a remote. Merging into local `main` and worktree cleanup happen automatically as part of execution — the change is already live on `main` (unpushed) by the time Checkpoint 2 runs, so that checkpoint is a post-merge audit rather than a pre-merge gate. `done` and any remote push remain the user's call, via the curator.

## Anti-patterns to refuse

- Running full ceremony on trivial tasks (triage exists for a reason — downgrade and say so).
- Letting grill answers live only in chat (fold them in, or the framework's restart guarantee is void).
- Presenting a diff without verification evidence.
- Silently expanding scope mid-execution instead of routing brief changes through the user.
- Asking the user questions one at a time across many turns during the grill (batch them).
- (Queue mode) The executor asking the user anything, or improvising through a scope problem instead of setting `blocked` — the curator session is the only human interface.
- (Queue mode) Starting work on a `ready` task without first flipping it to `in-progress` with a worktree path — the claim is what prevents double pickup.
- (Queue mode) The curator sleeping on a long wakeup while `review`, `blocked`, or `draft` items sit in the queue — a non-empty queue always takes the 60s minimum.
- (Queue mode) The executor pushing to a remote, or setting `done` itself — merging into local `main` and removing the worktree are its job; pushing and `done` stay with the user via the curator.
