---
name: tf-draft
description: Quickly drop a one-line phrase into the taskflow queue as a draft task file — no triage, no grill, no plan, just capture the intent so the curator can pick it up later. Use when the user hands you a short phrase and wants it saved as a task ("draft a task for X", "add X to the queue", "quick task: X") rather than worked on right now. Do NOT use this for a task the user wants started immediately — that's plain /tf.
---

# Taskflow: quick draft

Capture a phrase as a minimal draft file in the taskflow queue. This is intentionally the *smallest* possible taskflow step — per `~/.claude/skills/tf/SKILL.md`'s Queue mode: "a filename and a `Status: draft` line are enough; the curator normalizes it into the full brief format." Do not triage, grill, or plan here — that's the curator's job on its next pass.

## Steps

1. **Find the queue location.** Default `docs/tasks/` at the repo root; if the repo's memory file (CLAUDE.md/AGENTS.md) or an existing `docs/tasks/*.md` convention says otherwise, follow that instead. Create the directory if it doesn't exist.
2. **Get today's date** via `date +%Y-%m-%d` — never hardcode or guess it.
3. **Slugify the phrase**: lowercase, spaces/punctuation to hyphens, trim to something readable (~5-8 words worth). Check for an existing file with the same date+slug; if it collides, disambiguate (append `-2`, etc.) rather than overwrite.
4. **Write the file** at `docs/tasks/<yyyy-mm-dd>-<slug>.md` with just enough structure for the curator to normalize, using the phrase verbatim as the Goal — don't embellish, infer scope, or add constraints the user didn't say:

   ```markdown
   # <Phrase, title-cased lightly>

   **Status:** draft
   **Worktree:** none

   ## Goal
   <the phrase, as given>
   ```

5. **Confirm in one line**: the file path created. Do not run Step 0 (environment check), triage, or any further taskflow steps — this skill's job ends at "captured."

If the phrase is ambiguous about *what* rather than *how* (e.g. missing which repo, or clearly not actionable as a task), ask one quick clarifying question before writing — but don't turn this into a grill. Everything else — ambiguity about approach, scope, edge cases — is deliberately left as the curator's problem, not this skill's.
