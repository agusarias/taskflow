#!/usr/bin/env bash
# UserPromptSubmit hook (matcher: "" — fires on every prompt, every session).
#
# Tells notify.sh's blink loop for this session (if any is running) to stop
# and restore the lamp's pre-notification state.
#
# IMPORTANT: UserPromptSubmit's stdout is injected as context into the user's
# next prompt, so this script must never print anything to stdout.
set -u
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$DIR/lib.sh" >/dev/null 2>&1

session_id=$(session_id_from_payload)
[ -n "$session_id" ] && touch "$STATE_DIR/$session_id.stop" 2>/dev/null

exit 0
