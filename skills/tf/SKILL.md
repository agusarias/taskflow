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

**Repo memory file exists?** Check the repo root for the file your harness reads as persistent project memory — `CLAUDE.md` in Claude Code, `AGENTS.md` in opencode. Match whichever the repo already has; if neither exists, create the one your current harness reads before starting the task — it pays for itself within this very task. Explore briefly (README, package manifest, directory layout, test/build commands) and write a *short* file: how to run tests and builds, repo layout in a few lines, conventions that aren't obvious, known pitfalls. Aim for under 60 lines — a memory file nobody maintains is worse than none. Tell the user you created it and what you'd like them to sanity-check.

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

**When unsure, ask — with a recommendation.** Use your harness's batched-question tool (AskUserQuestion in Claude Code, `question` in opencode) with the recommended route first, one line on why, and the alternative(s). A borderline case worth asking about: medium size, low ambiguity, but touches critical surface. Never silently downgrade a task that touches critical surface to the direct path.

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

Status lifecycle: `draft` (intent captured, gaps open) → `agreed` (grill done, answers folded in) → `ready` (plan approved and saved; eligible for execution) → `in-progress` (claimed by an executor) → `review` (executed + verified, awaiting Checkpoint 2) → `done`. `blocked` is an executor-raised side state: a scope question is waiting for the user. In a single interactive session the `ready`/`review`/`blocked` states usually pass by implicitly; in Queue mode (`QUEUE-MODE.md`) they are the handoff protocol between sessions.

## Step 3 — Grill (full stack only)

**Explore the code first, then interrogate.** Questions asked cold are generic PM questions; questions asked after reading the code are the ones that matter ("the brief says filter recipients here, but Hermes already filters at delivery time — move it or duplicate it?").

1. Read the code the task will touch yourself, or dispatch a sub-agent to. Trace the actual behavior, not the assumed one. Facts are your job, never the user's: if a question's answer is something you could find by looking, go find it — don't ask. A lookup still in flight doesn't hold up the rest of the batch; ask everything that doesn't depend on it now, and fold the lookup's answer in separately when it lands.
2. Challenge the brief: ambiguities, hidden assumptions, conflicts between the brief and how the code actually works, missing failure cases, anything an implementer would have to guess. Do **not** propose solutions yet — solutions anchor the discussion before the problem is agreed.
3. Ask in one batch (the batched-question tool or a numbered list) the questions that are genuinely the user's to decide, ordered by how much the answer changes the work. 3–7 questions; if you have more, the top ones are probably load-bearing enough that the rest depend on their answers — ask those first.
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
- Anything non-obvious this task taught about the codebase → add to the repo's memory file (CLAUDE.md/AGENTS.md, whichever this repo uses) (one or two lines; this is how the repo's handover cost keeps dropping).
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

## Queue mode

Running taskflow as a two-loop pipeline over `docs/tasks/*.md` — a curator loop and an executor loop in separate terminals — is a distinct mode from the single-session steps above. Read [`QUEUE-MODE.md`](QUEUE-MODE.md) alongside this file (its Curator/Executor pass steps point back to Steps 1 and 3–7 above by number) when running as `tf-curate`, `tf-execute`, or `tf-dce`, or when the user asks how the two-loop pipeline works.

## Guardrails

Each of these restates a rule from the steps above; read the linked step for the reasoning, not just the rule.

- **Match ceremony to the triage** (Step 1): downgrade a trivial task to the direct path and say so — running full ceremony on it is theater that erodes trust in the process.
- **Fold every grill answer into the brief before moving on** (Step 4): a decision left only in chat voids the restart guarantee the whole framework depends on.
- **Show evidence before the diff, always** (Step 6): a diff without verification evidence reads as "trust me," which is exactly what checkpoints exist to replace.
- **Route scope changes through the user** (Step 6): revise the plan's *how* freely; a change to the brief's *what* — Goal, Constraints, Definition of done — is the user's call, made explicitly, never absorbed silently mid-execution.
- **Batch the whole grill round in one turn** (Step 3): one batched-question tool call or numbered list covering everything askable now, not a drip of single questions spread across many turns.
- **(Queue mode) Batch grill questions across every pending draft, not just the oldest** (`QUEUE-MODE.md`, Curator pass): triage all drafts before asking anything, then fire every draft's grill in the same turn — processing drafts one at a time end-to-end starves the user of questions they could have answered while the curator was folding/planning an earlier one.
- **(Queue mode) Raise scope questions through `blocked`, never by asking directly** (`QUEUE-MODE.md`, Executor pass): the executor works from files alone; the curator session is the only human interface.
- **(Queue mode) Claim a task before writing any code** (`QUEUE-MODE.md`, Executor pass): flip `ready` → `in-progress` with a worktree path first — the claim is what prevents two passes from double-picking it up.
- **(Queue mode) Give a non-empty queue the 60s minimum wakeup** (`QUEUE-MODE.md`, Curator pass): any `review`, `blocked`, or `draft` item waiting means the next pass comes soon, not on a long timer.
- **(Queue mode) Leave pushing and `done` to the user, via the curator** (`QUEUE-MODE.md`, Executor pass): the executor's job ends at merging into local `main` and removing the worktree.
- **(Queue mode, parallel mode) Merge one task at a time, even though the work ran concurrently** (`QUEUE-MODE.md`, Executor pass): concurrent worktrees are fine, concurrent merges into `main` aren't — serialized merges are what keep `main` deterministic and each Checkpoint 2 a single reviewable diff.
