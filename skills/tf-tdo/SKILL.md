---
name: tf-tdo
description: Turn pending `tdo` todos into taskflow draft task files — lists the todos, lets the user pick which ones, writes one draft per pick in docs/tasks, then marks the picked todos done in tdo. Use when the user says "/tf-tdo", "draft tasks from my todos", "turn my tdo list into tasks", or otherwise wants captured todos promoted into the taskflow queue. Do NOT use for capturing a phrase the user just typed (that's /tf-draft) or for working the queue (/tf-curate, /tf-execute).
---

# Taskflow: draft from tdo

Bridge the `tdo` capture list into the taskflow queue. A todo is a one-liner someone typed mid-work; a draft task file is the same one-liner in a place the curator will pick up. This skill does nothing more than move it across — no triage, no grill, no plan, no implementation.

## Steps

1. **List the todos.** Run `tdo list --json` — no scope flags, so it returns the active set (this tmux session + this repo directory), which is what the user meant by "my todos". Parse it rather than the human-readable output; the text field can contain newlines and quotes.
   - If `tdo` isn't on PATH, say so in one line and stop — don't fall back to inventing a list.
   - If there are no pending todos (`tasks` empty, or every entry has `done: true`), say "No hay todos pendientes" / "No pending todos" in one line and stop.
2. **Check the queue for overlap.** `ls docs/tasks/*.md` (plus `docs/tasks/done/`, `docs/tasks/defer/`) and skim the filenames. If a todo obviously matches an existing task file, flag it in the listing as *already queued* so the user doesn't create a duplicate — but still let them pick it if they want to.
3. **Present the todos as a numbered list**, one line each, in the order `tdo list` gave them (newest first). Use the tdo id as the number so the user's reply maps back unambiguously:

   ```
   43  bugfix: label value color picker saves immediately…
   42  label manager feedback: complex for how often it's used…  (⚠ maybe already queued: 2026-08-14-label-manager.md)
   ```

   Truncate long texts for the listing only — the draft file gets the full text.
4. **Ask which ones to promote.** Accept ids (`42 39 24`), ranges (`33-36`), `all`, or `none`. Also accept a grouping instruction like `42+36 as one` — related todos genuinely belong in one task sometimes, and the user is better placed to know than you are. Default when they answer with bare ids: **one draft file per todo**. Use a plain free-form question here, not your harness's structured batched-question tool (AskUserQuestion / `question`) — there are usually more than four todos and the answer is free-form.
5. **Write one draft per selection**, using the file format from `~/.claude/skills/tf-draft/SKILL.md` (that skill is the authority on the format — read it if this template has drifted):
   - Queue location: `docs/tasks/` at the repo root, unless the repo's memory file (CLAUDE.md/AGENTS.md) or an existing convention says otherwise.
   - Get today's date via `date +%Y-%m-%d` — never guess it.
   - Slugify the todo text: lowercase, punctuation to hyphens, ~5-8 words. On a date+slug collision, append `-2` rather than overwriting.

   ```markdown
   # <Todo text, title-cased lightly>

   **Status:** draft
   **Worktree:** none
   **Source:** tdo #<id>

   ## Goal
   <the todo text, verbatim>
   ```

   Use the todo text **verbatim** as the Goal. Don't embellish it, infer scope, add constraints, or "fix" its typos and Spanglish — the curator normalizes, and the user's own wording is the most reliable record of what they meant. For a grouped draft, list each source id on the `**Source:**` line and keep each todo's text as its own bullet under Goal.
6. **Mark the promoted todos done.** `tdo done <id>` for every id that made it into a file, so the two lists don't drift. Skip ids whose file write failed. `tdo` has no un-done command, so only mark what you actually wrote.
7. **Report in a few lines**: the files created (paths) and the tdo ids marked done. Then stop — do not run taskflow's Step 0, triage, grill, plan, or touch a worktree. This skill's job ends at "captured."

## Boundaries

- Never `tdo rm` — marking done keeps the history; deleting loses it.
- Never mark a todo done that you didn't write a file for, and never write a file for a todo the user didn't pick.
- If a selected todo is too vague to slugify into anything meaningful (`user scope configuration`), still write it — vagueness is exactly what the curator's grill is for. Only ask a clarifying question if you can't tell *which repo or module* it belongs to.
