# lamp-notify

Blinks a Philips Hue light whenever *any* Claude Code session needs input
from you (a permission prompt, an idle timeout, an MCP elicitation, or a
background agent waiting on an answer), colored to match that session's
tmux status-bar color. Once you respond, the light stops blinking and
returns to whatever it was doing before.

This is intentionally personal/custom — it depends on your own `lamp` CLI,
Hue bridge pairing, tmux `session-color.sh` setup, and a specific light
name. That's why it lives on its own branch rather than `main`.

## How it works

- **`notify.sh`** — wired to the `Notification` hook. Resolves the current
  tmux session (via `$TMUX_PANE`, which Claude Code inherits from the shell
  it was launched in) and its color (`session-color.sh --current`), maps
  that to a Hue-friendly color, snapshots the light's current state, then
  blinks it (toggling `on`/`off` directly — the bridge's native `signaling`
  effect ignores brightness, so this is done manually) until told to stop.
- **`stop.sh`** — wired to the `UserPromptSubmit` hook (fires on every
  prompt submission, every session). Drops a stop-flag file that the
  running blink loop notices within one `LAMP_NOTIFY_INTERVAL` and then
  restores the light to its pre-notification snapshot.
- State lives in `$TMPDIR/claude-lamp/`, keyed by Claude Code's
  `session_id`, so concurrent sessions don't clobber each other's
  snapshots. They *do* share one physical bulb, though — see Limitations.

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
        "matcher": "permission_prompt|idle_prompt|elicitation_dialog|agent_needs_input",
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

## Configuration

Environment variables (set them wherever `claude` is launched, e.g. your
shell profile):

| Variable | Default | Meaning |
|---|---|---|
| `LAMP_NOTIFY_LIGHT` | `Ofi` | Light name/substring passed to the Hue bridge (matches `lamp`'s own name resolution). |
| `LAMP_NOTIFY_BRIGHTNESS` | `15` | Brightness (0-100) during the "on" half of each blink. |
| `LAMP_NOTIFY_INTERVAL` | `0.5` | Seconds per on/off half-cycle. Also roughly the stop latency after you respond. |
| `LAMP_NOTIFY_MAX_SECONDS` | `1200` | Hard cap on blink duration, in case `stop.sh` never fires (crashed session, etc). |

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
