#!/usr/bin/env bash
# Wired to two tmux hooks (~/.tmux.conf):
#   - `client-session-changed` -- fires when a client switches which session
#     it's attached to (switch-client, the Ctrl-p picker, prefix+L, etc).
#   - `client-focus-in` -- fires on plain OS-level terminal focus (needs
#     `focus-events on`; requires the terminal to send xterm focus escapes,
#     which Ghostty does). Covers the case the session-changed hook can't:
#     the session that needs attention is already the one your client is
#     attached to, so alt-tabbing back to the Ghostty window never changes
#     which session is attached and client-session-changed never fires.
#
# Either way, stops the lamp blinking for any Claude Code session running in
# the tmux session you're now looking at, the same way stop.sh does when you
# submit a prompt -- so focusing the session is itself enough, no need to
# type first.
#
# $1 = the tmux session name now in view (pass as #{q:session_name} -- see
# ~/.tmux.conf's existing client-session-changed hook for why the q: modifier
# matters: unquoted, a name with a space or apostrophe breaks the shell
# parse).
set -u
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$DIR/lib.sh" >/dev/null 2>&1

session_name="${1:-}"
[ -n "$session_name" ] || exit 0

for f in "$STATE_DIR"/*.session; do
  [ -e "$f" ] || continue
  [ "$(cat "$f" 2>/dev/null)" = "$session_name" ] || continue
  claude_session_id=$(basename "$f" .session)
  touch "$STATE_DIR/$claude_session_id.stop" 2>/dev/null
done

exit 0
