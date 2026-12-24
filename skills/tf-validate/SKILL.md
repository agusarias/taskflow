---
name: tf-validate
description: Independent autonomous validation and smart risk-gated release for Taskflow v2 briefs in status "validating". Runs in a fresh isolated context separate from the builder — verifies automated tests, actual goal achievement, and deterministic diff risk tripwires before auto-releasing or escalating to Needs You.
---

Read `~/.claude/skills/tf/BOT-MODE.md` and `~/workspace/studio/policies/risk-tripwires.md`.

**Independence rule:** You are an **independent verifier**, never the implementer. If invoked from the same session that built the task, spawn a **fresh subagent** passing ONLY:
- The brief path (`docs/tasks/...md`)
- The worktree path and branch name
- `~/workspace/studio/policies/risk-tripwires.md`
- `~/workspace/studio/portfolio/projects.yaml`

Do NOT pass the builder's conversation history.

## Validation Pass (on the oldest `validating` brief)

### Gate 1 — Automated Verification (Real Run, No Trusting Builder Claims)
In the task's worktree (using Node 24: `source ~/.nvm/nvm.sh && nvm use 24` and the worktree's isolated `TEST_DATABASE_URL` / `E2E_PORT`):
1. Ensure branch merges cleanly with current `main` (`git fetch origin && git merge-base --is-ancestor main HEAD` or test-merge `main` cleanly).
2. Run and record exact exit codes & counts:
   - `pnpm lint`
   - `pnpm typecheck`
   - `pnpm test` (includes guard tests: `tenancy`, `classification`, `actions-guard`, `no-raw-colors`, `no-multi-agency-text`)
   - `pnpm test:e2e` (relevant specs + full suite when blast radius warrants it; check `git checkout -- docs/tasks/evidence` for unrelated screenshot churn)
   - Domain AI evals (`pnpm agent:eval`, `pnpm contracts:eval`, `pnpm assistant:eval`) ONLY if AI prompts/models/tools were touched.

### Gate 2 — Goal-Achievement Audit (Outcome, Not Just Green Tests)
1. Re-read the brief's `## Goal`, `## Constraints`, `## Decisions`, and every bullet in `## Definition of done`.
2. Inspect the full `git diff main...HEAD` against each bullet. Look for shortcuts, stubs, mocked-out real paths, unhandled edge cases, Spanish copy issues, or multi-tenant leaks.
3. For UI/UX changes: run `pnpm ux:tour` (or Playwright screenshot verification) against the built app and inspect screenshots to confirm layout, mobile ergonomics, and visual polish match the project's taste in `CLAUDE.md` / `HANDOFF.md`.

### Gate 3 — Deterministic Diff Risk Audit (Two-Layer Safety)
Inspect every changed file in `git diff --name-only main...HEAD` and the diff hunks against `~/workspace/studio/policies/risk-tripwires.md`:
- **Cost:** `package.json` paid SDKs, `vercel.ts`/`vercel.json` schedules, AI model IDs, `infra/`/`cdk/`
- **Security:** `auth.ts`, `session.ts`, `action.ts`, `proxy.ts`, `domain/auth/`, `domain/users/`, `tenancy.ts`, `mcp/`, `publicAction`, webhook verifiers, secret/encryption code
- **Big Data Model:** `drizzle/**`, `src/db/schema/**` core/non-additive/trigger changes, `wipe-data`/`clean-data`
- **External Side Effects:** `whatsapp/`, `mailer.ts`, `api/cron/`, `ledger/`, `money.ts`, `formal.ts`
- **Project Shared-DB Guard:** Check `portfolio/projects.yaml` for `block_pr_push_on_migrations: true`.

If **any** tripwire fires in the diff, **override `Release tier` to `manual-gate`** and record the exact triggered tripwires in `**Risk flags:**`.

## Routing the Result

Write a `## Validation` section in the brief with verdict (`PASS` | `FAIL`), Gate 1–3 outputs, and final `Release tier`.

### Case A — `FAIL`
1. Record exact failures and concrete fix instructions under `## Validation feedback`.
2. Increment `**Validation retries:**` (e.g. `1/2`).
3. If retries ≤ 2: set `**Status:** ready` (keep the worktree path noted so Executor fixes in place).
4. If retries > 2: set `**Status:** blocked`, summarize why automated validation could not pass, and raise an Orca **Needs You** card.

### Case B — `PASS` + `Release tier: auto`
1. From the main repo root (never inside the worktree), perform a **serialized merge**:
   - `git merge --no-ff <branch>` (if conflict → abort merge, set `blocked`, leave worktree for curator).
   - Remove the worktree, delete the task branch, and drop the temporary worktree test DB.
2. Push `main` (`git push origin main`) and set `**Status:** released` with the merge commit SHA.
3. Wait for Vercel production deploy (`vercel ls`) and verify live health:
   - `curl -sf <health_url>` and `curl -sf <health_db_url>` → both 200 OK.
   - If deploy or health check fails → immediately alert via high-priority **Needs You** card with deploy logs and revert option.
4. Close out:
   - Update `CLAUDE.md` only if a durable non-obvious lesson was learned.
   - Set `**Status:** done`, move brief to `docs/tasks/done/`, commit & push closeout if clean.
   - If the task improved a cataloged primitive, drop a learning note into `~/workspace/studio/inbox/learnings/`.
   - Emit a concise 3-line release summary (what shipped, commit SHA, health verified).

### Case C — `PASS` + `Release tier: manual-gate`
1. Check `block_pr_push_on_migrations` in `portfolio/projects.yaml`:
   - If `true` AND the diff touches `drizzle/`: **do NOT push the branch** (prevents preview build from migrating prod DB). Keep branch local and include the full SQL migration diff in the *Needs You* card.
   - Otherwise: push the feature branch (`git push -u origin <branch>`) and open a GitHub PR (`gh pr create`) with the validation evidence and Vercel Preview URL.
2. Set `**Status:** review`.
3. Create an Orca **Needs You** card containing:
   - Goal verdict & Definition-of-Done checklist
   - Evidence summary (test counts + screenshot links if UI)
   - Exact **Risk flags** that triggered `manual-gate`
   - PR link (or local SQL diff) and clear **Approve & Release** / **Reject with feedback** options.
4. Once Agustín approves, complete Steps 1–4 of Case B (merge, deploy, smoke-check, close out to `done/`, emit learning).
