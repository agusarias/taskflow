# Bot mode — Autonomous Orca Bot pipeline

Read alongside [`SKILL.md`](SKILL.md) and `~/workspace/studio/policies/risk-tripwires.md` + `multi-tenant-filter.md`.

While [`QUEUE-MODE.md`](QUEUE-MODE.md) runs Taskflow as two interactive terminal loops (`tf-curate` + `tf-execute`) that always stop at local `main` merge for human Checkpoint 2 review, **Bot mode** extends Taskflow for autonomous **Orca Bots** with four separated stages:

1. **Intake & Curation (`tf-intake` + `tf-curate`)** — Audio/notes → `docs/intake/` → Blueprint lookup + Multi-Tenant Filter → `draft` briefs → batched **Orca *Needs You*** card (grill + Checkpoint 1 plan + `Release tier`).
2. **Execution (`tf-execute`)** — Autonomous implementation in an isolated git worktree from `ready` briefs alone → tests + `## Evidence` → commit on branch → `status: validating`.
3. **Independent Validation & Smart Release (`tf-validate`)** — Runs in a **fresh, isolated subagent** (never the Builder's context). Verifies automated suites, actual user-goal achievement, and deterministic diff risk tripwires → either **auto-releases** (`auto` tier) or routes to **Needs You** (`manual-gate` tier).
4. **Continuous Monitoring & Improvement (`tf-ops`)** — Hourly production error checks (auto-diagnose + draft fix in worktree → *Needs You* before release) + weekly improvement proposals (*Needs You* → approved items enter `docs/tasks/` as `draft`s).

## Extended Brief Header (Taskflow v2)

```markdown
# <Task title>

**Status:** draft | agreed | ready | in-progress | validating | review | blocked | released | done
**Worktree:** <path, or "none">
**Branch:** <branch-name, or "none">
**Source:** <docs/intake/YYYY-MM-DD-slug.md, ops-weekly-YYYY-MM-DD, or "direct">
**Multi-tenant scope:** global | feature-flagged | tenant-only
**Release tier:** auto | manual-gate
**Risk flags:** none | cost | security | data-model | external-side-effects
**Validation retries:** 0/2
```

All fields beyond `Status` and `Worktree` are optional for backwards compatibility with existing v1 briefs; if `Release tier` is omitted, default to `manual-gate` (fail safe).

## Ownership by Status (No Write Contention)

| Status | Owner | Next transitions |
|---|---|---|
| `draft`, `agreed`, `blocked`, `review` | **Curator (`tf-curate`)** | `draft` → `agreed` → `ready`; `blocked` → `ready`; `review` → `released` or `ready` |
| `ready`, `in-progress` | **Executor (`tf-execute`)** | `ready` → `in-progress` → `validating` (or `blocked`) |
| `validating` | **Independent Validator (`tf-validate`)** | `validating` → `released` (`auto`) \| `review` (`manual-gate`) \| `ready` (retry ≤ 2) \| `blocked` (> 2 retries) |
| `released` | **Releaser (`tf-validate` / `tf-curate`)** | `released` → `done` (after prod deploy + `/api/health?db=1` pass + learning check) |

## Human Interface Rule (Orca Bots)
- In an Orca Bot session, **every owner decision goes on an Orca *Needs You* item** (never `AskUserQuestion` or blocking terminal prompts).
- Batch all open questions, Checkpoint 1 plan sign-offs, `blocked` escalations, and `review` approvals into **one concise *Needs You* card per sweep**, putting a clear recommendation first for each decision.
- Never interrupt the user during `tf-execute` or a passing `auto` release.

## Cross-Project Learning Loop
When closing out a task (`released` → `done`), check whether it fixed a subtle pitfall or improved a primitive cataloged in `~/workspace/studio/blueprints/`. If yes, write a short proposal to `~/workspace/studio/inbox/learnings/YYYY-MM-DD-<project>-<slug>.md` following its README template.
