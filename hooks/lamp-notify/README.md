# lamp-notify

Blinks a Philips Hue light whenever *any* Claude Code session needs you to
make a choice (a permission prompt, an MCP elicitation dialog, or a
background agent waiting on an answer), colored to match that session's
tmux status-bar color. Once you respond, the light stops blinking and
returns to whatever it was doing before.

Deliberately excludes the plain `idle_prompt` notification (Claude finished
responding and is just waiting for your next free-text message, no options
involved) -- the lamp is for "come make a decision," not "come say
anything."

This is intentionally personal/custom — it depends on your own `lamp` CLI,
Hue bridge pairing, tmux `session-color.sh` setup, and a specific light
name. That's why it lives on its own branch rather than `main`.

## How it works

- **`notify.sh`** — wired to the `Notification` hook. Resolves the current
  tmux session (via `$TMUX_PANE`, which Claude Code inherits from the shell
  it was launched in) and its color (`session-color.sh --current`), maps
  that to a Hue-friendly color, snapshots the light's current state, then
  blinks it by alternating brightness between `LAMP_NOTIFY_BRIGHTNESS` and a
  dim floor (the bridge's native `signaling` effect ignores brightness, so
  this is done manually — and alternating brightness rather than full on/off
  reads as "blinking", not "the light turned off") until told to stop.
- **`stop.sh`** — wired to the `UserPromptSubmit` hook (fires on every
  prompt submission, every session). Drops a stop-flag file that the
  running blink loop notices within one `LAMP_NOTIFY_INTERVAL` and then
  restores the light to its pre-notification snapshot.
- **`focus.sh`** — wired to two tmux hooks: `client-session-changed` (you
  switch which session a client is attached to) and `client-focus-in` (plain
  OS-level terminal focus, e.g. alt-tabbing back to the Ghostty window,
  needs `focus-events on`; the session-changed hook alone misses this when
  the attention-needing session is already the one your client is attached
  to). While blinking, `notify.sh` records which tmux session it's blinking
  for (`<session_id>.session`); on either hook, `focus.sh` looks up the
  session now in view and, if it matches, drops the same stop-flag file
  `stop.sh` would. Still can't see OS-level focus if you attach each session
  in its own terminal window/tab instead of switching within one client —
  `client-focus-in` fires per client, keyed to whatever session that client
  is attached to.
- State lives in `$TMPDIR/claude-lamp/`, keyed by Claude Code's
  `session_id`, so concurrent sessions don't clobber each other's
  snapshots. They *do* share one physical bulb, though — see Limitations.
- The duplicate-loop guard is an atomic `mkdir` lock directory
  (`<session_id>.lock`), not a PID file: macOS ships bash 3.2, which has no
  `$BASHPID`, and `$$` inside a `( ... ) &` subshell reports the *invoking*
  shell's PID rather than the subshell's own — so PID-based liveness checks
  can't tell "still running" from "already dead" here. The running loop
  touches its lock every cycle as a heartbeat; a lock older than
  `2 * LAMP_NOTIFY_MAX_SECONDS` is assumed abandoned (crashed, `kill -9`d)
  and reclaimed.

## Requirements

- [`lamp`](https://github.com/agusarias/lamp) installed and paired
  (`lamp pair`) — used for its Hue color-conversion math and to confirm the
  target light's name.
- `~/.tmux/session-color.sh` (session-colored tmux status bars) and running
  Claude Code from inside a tmux pane.
- `curl` and `python3` (both stdlib-only, no extra deps).

## Install

Add to `~/.claude/settings.json` (this repo's checkout path is hardcoded
into the hook `command`, so update it if you clone elsewhere):

```json
{
  "hooks": {
    "Notification": [
      {
        "matcher": "permission_prompt|elicitation_dialog|agent_needs_input",
        "hooks": [
          { "type": "command", "command": "/absolute/path/to/tf-skills/hooks/lamp-notify/notify.sh", "async": true }
        ]
      }
    ],
    "UserPromptSubmit": [
      {
        "matcher": "",
        "hooks": [
          { "type": "command", "command": "/absolute/path/to/tf-skills/hooks/lamp-notify/stop.sh", "async": true }
        ]
      }
    ]
  }
}
```

Optionally, to also stop the blink on focus (see `focus.sh` above), add both
hooks to `~/.tmux.conf`. Use *indexed* array slots rather than a bare
`set-hook -g client-session-changed`, since an unindexed `set-hook` replaces
array member `[0]` instead of adding a new one — pick an index that isn't
already used by another hook on that event:

```tmux
set-hook -g client-session-changed[1] 'run-shell "/absolute/path/to/tf-skills/hooks/lamp-notify/focus.sh #{q:session_name}"'

# Needs focus-events on, and a terminal that sends xterm focus escapes
# (Ghostty does) -- covers plain OS-level window focus, not just switching
# which tmux session a client is attached to.
set -g focus-events on
set-hook -g client-focus-in 'run-shell "/absolute/path/to/tf-skills/hooks/lamp-notify/focus.sh #{q:session_name}"'
```

`client-session-changed` alone only fires stop-on-focus for a single tmux
client switching between sessions in place (`switch-client`, a fuzzy picker,
etc) — it misses the case where the attention-needing session is already
the one attached, so alt-tabbing back to the terminal window doesn't change
tmux's session and never fires it. `client-focus-in` covers that case, but
still won't help if you attach each session in its own terminal window/tab
instead of switching within one client, since each client independently
tracks only the one session it's attached to.

## Configuration

Environment variables (set them wherever `claude` is launched, e.g. your
shell profile):

| Variable | Default | Meaning |
|---|---|---|
| `LAMP_NOTIFY_LIGHT` | `Ofi` | Light name/substring passed to the Hue bridge (matches `lamp`'s own name resolution). |
| `LAMP_NOTIFY_BRIGHTNESS` | `40` | Brightness (0-100) during the "bright" half of each blink. |
| `LAMP_NOTIFY_LOW_BRIGHTNESS` | 20% of `LAMP_NOTIFY_BRIGHTNESS` | Brightness during the "dim" half — the light stays on, never goes fully dark. |
| `LAMP_NOTIFY_INTERVAL` | `0.5` | Seconds per bright/dim half-cycle. Also roughly the stop latency after you respond. |
| `LAMP_NOTIFY_MAX_SECONDS` | `600` | Hard cap on blink duration, in case `stop.sh` never fires (crashed session, etc). |

The tmux palette name → lamp color mapping lives in `color_for_name()` in
`lib.sh`; edit it there if you want different colors.

Logs (including raw Hue API responses, for debugging) go to
`$TMPDIR/claude-lamp/lamp-notify.log`.

## Limitations

- One physical bulb, potentially many concurrent sessions: if two sessions
  need input at once, their blink loops both drive the same light and will
  visibly fight over its color. Each session still restores correctly to
  its own pre-notification snapshot when it's done — the interleaving while
  both are blinking is just a cosmetic quirk, not a bug worth solving for
  a single-bulb personal setup.
- Only works when Claude Code was launched inside a tmux pane (needs
  `$TMUX_PANE` to resolve a session name/color). Outside tmux, the hooks
  no-op silently.
