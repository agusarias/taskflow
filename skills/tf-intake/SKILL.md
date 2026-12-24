---
name: tf-intake
description: Turn raw voice recordings, call transcripts, or unstructured notes into structured docs/intake/ records and Taskflow v2 draft briefs — applying the studio Blueprints catalog and Multi-Tenant Filter before curation.
---

Read `~/.claude/skills/tf/BOT-MODE.md`, `~/workspace/studio/policies/multi-tenant-filter.md`, `~/workspace/studio/policies/risk-tripwires.md`, and `~/workspace/studio/blueprints/README.md`.

## Steps

1. **Preserve raw intent verbatim.**
   - If given an audio file, transcribe it accurately (preserving Spanish terminology, client names, and edge cases).
   - Save the verbatim transcript/notes to `docs/intake/YYYY-MM-DD-<slug>.md` with date, source (client call / owner note / bug report), and participants. Never edit this file after creation.

2. **Load project & studio context.**
   - Read the repo's `CLAUDE.md`, `docs/requirements.md`, and `docs/HANDOFF.md` (or `docs/handoff.md`) if present.
   - Check `docs/tasks/` to determine the next free sequence number and avoid duplicating active/deferred work.
   - Check `~/workspace/studio/blueprints/` for any proven pattern relevant to the requested work (auth/tenancy, commands/ledger, WhatsApp, MCP, R2 attachments, AI assistant, mobile UI, Sentry/obs).

3. **Decompose & apply the Multi-Tenant Filter.**
   Split the raw input into distinct, cohesive units of work. For **every** item, classify per `~/workspace/studio/policies/multi-tenant-filter.md`:
   - `global`: generalizes cleanly for all tenants in the niche (default target).
   - `feature-flagged`: useful for some tenants; design behind a clean setting/flag.
   - `push-back`: hyper-specific one-off that harms multi-tenant simplicity. Do **not** create an implementation brief yet — prepare a clear explanation + workaround + ready-to-send Spanish (`es-AR`) client reply.
   - Also check `docs/handoff.md` / `docs/HANDOFF.md` for previously turned-down ideas and flag if one resurfaces.

4. **Draft Taskflow v2 briefs.**
   For each `global` or `feature-flagged` item, create `docs/tasks/YYYY-MM-DD-NN-<slug>.md` with:
   - `**Status:** draft`
   - `**Worktree:** none`
   - `**Branch:** none`
   - `**Source:** docs/intake/YYYY-MM-DD-<slug>.md`
   - `**Multi-tenant scope:** global | feature-flagged`
   - `**Release tier:** auto | manual-gate` (preliminary assessment using `policies/risk-tripwires.md`)
   - `**Risk flags:** ...`
   - `**Validation retries:** 0/2`
   - Concise `## Goal`, `## Why`, `## Constraints`, `## Critical surface`, `## Definition of done`, `## Verification`, explicit `OPEN:` markers for genuine gaps, and citations to any matching Studio blueprints.

5. **Hand off immediately to `tf-curate`.**
   If there are `push-back` items, include them (with their Spanish reply drafts) in the same batched **Needs You** card that `tf-curate` emits for grilling & Checkpoint 1.
