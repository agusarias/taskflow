---
name: tf-ops
description: Continuous production monitoring, automated root-cause diagnosis with draft fixes (gated before release), and weekly proactive improvement proposals for Taskflow v2 bots.
---

Read `~/.claude/skills/tf/BOT-MODE.md`, `~/workspace/studio/portfolio/projects.yaml`, and the repo's `CLAUDE.md` + `docs/HANDOFF.md` (or `docs/handoff.md`).

Supports two modes: **`fast`** (hourly errors & health) and **`weekly`** (usage, performance & improvement proposals).

---

## Mode 1: `fast` — Hourly Health & Automated Error Diagnosis

### Step 1 — Gather Signals (Read-Only)
1. **Health endpoints:** `curl -sf <health_url>` and `curl -sf <health_db_url>` from `portfolio/projects.yaml`.
2. **Sentry:** Query unresolved issues created or recurring in the last 24h (via Sentry MCP or Sentry API using `SENTRY_AUTH_TOKEN` / `SENTRY_ORG` / `SENTRY_PROJECT`, if configured).
3. **Vercel deploys & runtime logs:** `vercel ls` (flag any `Error` deploy) and `vercel logs` for 5xx spikes or unhandled exceptions.
4. **GitHub Actions:** `gh run list --workflow ci.yml --limit 3` and `gh run list --workflow backup.yml --limit 3` — flag any failed `main` CI or failed daily backup.
5. **Owner Ops MCP** (if enabled): call `ops_salud` / `ops_salud_agencia` and `ops_auditoria` for failing jobs, stuck WhatsApp outbox messages, coexistence inactivity (>10 days without echo), or anomaly spikes.

### Step 2 — Act Only on Real Incidents
- **Everything healthy:** Exit silently. Zero noise.
- **Transient blip / already-reported incident:** Check `docs/ops/incidents/` to avoid duplicate alerts for the same unresolved issue.
- **New production error or broken job:**
  1. Log the incident snapshot in `docs/ops/incidents/YYYY-MM-DD-<slug>.md` (never write secrets).
  2. **Automated Diagnosis & Draft Fix (isolated worktree):**
     - Create a clean worktree off `main`: `git worktree add ../<repo>-fix-<slug> -b fix/<slug> main` with its own isolated test DB.
     - Trace root cause in code using stack trace / logs / `ops_sql` (read-only).
     - Write a failing regression test that reproduces the bug.
     - Implement the minimal safe fix and run `pnpm lint`, `pnpm typecheck`, `pnpm test`, and relevant `pnpm test:e2e`.
     - Commit the fix in the worktree.
  3. **STOP BEFORE RELEASE (Non-Negotiable):**
     - **Never** merge to `main`, push to prod, or deploy an ops-discovered fix without Agustín's explicit approval.
     - Respect `block_pr_push_on_migrations` if the fix involves any migration.
     - Raise a high-priority Orca **Needs You** card containing:
       - **Symptom & Blast Radius** (users/tenants affected, Sentry link / error count)
       - **Root Cause** (exact file & lines)
       - **Proposed Fix & Verification Evidence** (regression test output, diff summary, risk flags)
       - **Action requested:** Approve to merge & release, or reject/adjust.

---

## Mode 2: `weekly` — Usage, Performance & Proactive Improvement Proposals

Run once per week (Sunday evening) so proposals are batched cleanly without spamming.

1. **Collect 7-day telemetry:**
   - **Usage & adoption:** Query `ops_auditoria` / `ops_sql` (read-only) for active users/tenants, top actions, abandoned/failed flows, and volume trends.
   - **Performance & reliability:** Check Sentry issue trends, slow endpoints/queries in Vercel logs, cron reliability, and backup health.
   - **Product context:** Re-read `docs/requirements.md` and `docs/HANDOFF.md` / `docs/handoff.md` — **strictly exclude** any idea previously turned down by Agustín.
2. **Write `docs/ops/weekly-summary.md`:**
   Compact snapshot consumed by `Studio` Bot for the Monday morning Portfolio Digest:
   - Releases shipped this week
   - Uptime, Sentry unresolved count, CI & backup status
   - Key usage metrics (active tenants/users, key business records)
   - Pending *Needs You* items
3. **Propose 3–5 Ranked Improvements (*Needs You*):**
   - Filter every proposal through `~/workspace/studio/policies/multi-tenant-filter.md` (prioritize global multi-tenant value, UX friction removal, performance, or reliability).
   - For each proposal include: *Evidence/Signal*, *Impact*, *Rough Effort*, and *Multi-tenant value*.
   - **Never auto-implement.** Wait for Agustín to approve specific items.
4. **On Owner Approval:**
   - Immediately pass each approved item through `tf-intake` (with `Source: ops-weekly-YYYY-MM-DD`) so it enters `docs/tasks/` as a `draft` and flows through `tf-curate` → `tf-execute` → `tf-validate`.
