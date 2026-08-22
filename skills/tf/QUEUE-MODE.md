# Queue mode — two loops working the task queue

Read alongside [`SKILL.md`](SKILL.md): the Curator and Executor passes below point back to its Steps 1 and 3–7 by number.

Queue mode runs taskflow as a pipeline over `docs/tasks/*.md` (excluding `done/` and `defer/` subdirectories) using two looping sessions in separate terminals:

- **Curator** (interactive — the user is watching this one): `/loop /tf-curate`
- **Executor** (fully autonomous — never asks the user anything): `/loop /tf-execute`

The two sessions communicate **only** through the `**Status:**` field and body of the brief files. Ownership is by status: the curator edits briefs in `draft`/`agreed`/`review`/`blocked`; the executor edits briefs in `ready`/`in-progress`. Neither touches the other's states, so there is no write contention.

All human interaction — grill, Checkpoint 1, Checkpoint 2, unblocking — happens in the curator session. The user drops new drafts into `docs/tasks/` at any time (a filename and a `Status: draft` line are enough; the curator normalizes it into the full brief format).

## Curator pass (one wakeup)

Work the queue in this priority order, handling everything actionable in one pass, then schedule the next wakeup:

1. **`review` items first.** The executor has already merged into local `main` and removed the worktree, so this is a post-merge audit, not a pre-merge gate. Present Checkpoint 2 exactly as in Step 6: evidence from the brief's `## Evidence` section first, then the diff guide (read the diff from the merge commit hash noted in the Evidence section, e.g. `git show <hash>` / `git log -1 -p <hash>`, since the worktree no longer exists). On approval → run Step 7 close-out, status `done`, move the file to `done/` if the repo uses that convention, remind about pushing `main` if the repo pushes on a cadence. On rejection → the change is already live on `main`; decide with the user whether to fix forward or `git revert` the merge commit, fold the feedback into the brief (Decisions log + Plan updates) noting which was chosen, clear the (now-stale) `**Worktree:**` field to `none`, status back to `ready` — the executor will create a fresh worktree off current `main` on its next pass.
2. **`blocked` items next.** Surface the executor's question to the user, fold the answer into the brief (this is a scope event — Goal/Constraints/DoD may legitimately change here, with the user's sign-off), status back to `ready`.
3. **Then `draft` items, oldest first.** Triage per Step 1, then:
   - **Full stack:** grill (Step 3, AskUserQuestion — the turn simply waits for the user's answers), fold (Step 4) → `agreed`, plan → Checkpoint 1 (Step 5) → `ready`.
   - **Standard path:** skip the grill, go brief → plan → Checkpoint 1 → `ready`.
   - **Direct path (quick confirm):** no grill, no full plan — show the user a 2–3 line mini-plan via AskUserQuestion for a one-click yes, save it as the `## Plan` section, → `ready`. Never auto-execute even trivial tasks without this confirm, and never quick-confirm anything touching critical surface.
4. **Pacing — never idle-wait while the queue has work.** Before scheduling, re-scan the queue *from disk* (`tf-status.sh`, per `SKILL.md`'s "Queue status" section): statuses move while a pass runs (the executor sets `review`/`blocked`, the user drops new drafts). If anything actionable remains — any `review`, any `blocked`, any `draft` — take the next pass at the **minimum delay (60s)**. Pending drafts are work waiting on the user, not a reason to sleep. Only a queue with nothing actionable earns a long wakeup: 1200–1800s, or ~600–900s when an executor is likely mid-task so `review` items don't sit long.

If the user is away, an AskUserQuestion just waits — that's the intended behavior, not a failure.

## Executor pass (one wakeup)

The executor works **serially** — at most one task in flight — and from files alone: brief + plan, no chat history. That's the payoff of Steps 2–5.

Start the pass with `tf-status.sh` (`SKILL.md`'s "Queue status" section) to see what is claimed and what is waiting, then:

1. **A task already `in-progress` with this executor's worktree noted?** Resume it — the worktree still exists because this task hasn't reached a merge yet.
2. **Otherwise, any task `in-progress` at all?** Serial rule: do nothing, schedule a wakeup, done.
3. **Otherwise pick the oldest `ready`.** This includes tasks bounced back from a rejected Checkpoint 2 — since the executor already merged and removed the worktree before that checkpoint, the curator will have cleared `**Worktree:**` to `none`, so these are indistinguishable from fresh `ready` tasks: claim it *before writing any code* by setting status `in-progress` and recording a fresh worktree path in `**Worktree:**`. Create the worktree off current `main` (`git worktree add ../<repo>-<slug> -b <branch>`) — in queue mode a worktree is always used, since the main checkout belongs to the curator session. Follow any repo-specific worktree setup notes in CLAUDE.md (env files, installs).
4. **Execute per Step 6**, with one modification: there is no user to ask. Revise the *how* freely (Decisions log); if the *what* must change — Goal, Constraints, or Definition of done — write the question into the brief under a `## Blocked` heading, set status `blocked`, and stop working on this task. The curator will bring the answer.
5. **Verify** per the brief's Verification section and repo norms (tests, type-check, lint — respect CLAUDE.md and project memory about what to run). Write the `## Evidence` section with real output, commit in the worktree, then merge the branch into local `main` (no push) and remove the worktree (`git worktree remove`) — record the merge commit hash in the Evidence section. Set status `review`.
6. Schedule the next wakeup: short (~300s) if there are more `ready` tasks waiting behind the serial rule, long (1200s+) if the queue is empty.

The executor never sets `done`, never edits Goal/Constraints/Definition of done, and never pushes to a remote. Merging into local `main` and worktree cleanup happen automatically as part of execution — the change is already live on `main` (unpushed) by the time Checkpoint 2 runs, so that checkpoint is a post-merge audit rather than a pre-merge gate. `done` and any remote push remain the user's call, via the curator.
