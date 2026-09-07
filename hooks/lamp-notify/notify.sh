#!/usr/bin/env bash
# Notification hook (matcher: permission_prompt|elicitation_dialog|agent_needs_input)
#
# Blinks the lamp, colored by this session's tmux color, for as long as this
# Claude Code session is waiting on a choice -- a tool permission prompt, an
# MCP elicitation dialog, or a background agent needing input -- not a plain
# idle wait for the next free-text message (that's `idle_prompt`, deliberately
# excluded). stop.sh (the UserPromptSubmit hook) tells it to stop and restore
# the light's pre-notification state.
set -u
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$DIR/lib.sh"

session_id=$(session_id_from_payload)
[ -n "$session_id" ] || exit 0

lockdir="$STATE_DIR/$session_id.lock"
stopfile="$STATE_DIR/$session_id.stop"
snapshot="$STATE_DIR/$session_id.snapshot"
sessionfile="$STATE_DIR/$session_id.session"

# Claim the lock atomically (mkdir either succeeds or fails, no PID games --
# macOS ships bash 3.2, which has no $BASHPID, and $$ inside a `( ) &`
# subshell reports the INVOKING shell's PID, not the subshell's own, so a
# PID-based guard can't reliably tell "still running" from "already dead").
# Already blinking for this session (e.g. a repeat idle_prompt)? Don't stack
# a second loop -- unless the lock is old enough that its owner must have
# died without cleaning up (crash, kill -9): the running loop touches it
# every cycle, so a live one is never this stale.
if ! mkdir "$lockdir" 2>/dev/null; then
  lock_age=$(( $(date +%s) - $(stat -f %m "$lockdir" 2>/dev/null || echo 0) ))
  if [ "$lock_age" -lt "$((MAX_BLINK_SECONDS * 2))" ]; then
    exit 0
  fi
  log "stale lock for session $session_id (${lock_age}s old), reclaiming"
  rmdir "$lockdir" 2>/dev/null
  mkdir "$lockdir" 2>/dev/null || exit 0
fi

session_name=$(tmux_session_name) || { log "not in tmux, skipping ($session_id)"; rmdir "$lockdir" 2>/dev/null; exit 0; }
color_name=$("$HOME/.tmux/session-color.sh" --current "$session_name" 2>/dev/null)
[ -n "$color_name" ] || { log "no tmux color for session '$session_name'"; rmdir "$lockdir" 2>/dev/null; exit 0; }
value=$(color_for_name "$color_name")
[ -n "$value" ] || { log "no lamp mapping for tmux color '$color_name'"; rmdir "$lockdir" 2>/dev/null; exit 0; }

hue_config || { log "lamp not configured (run 'lamp pair')"; rmdir "$lockdir" 2>/dev/null; exit 0; }
light_id=$(find_light_id)
[ -n "$light_id" ] || { log "light '$LIGHT_NAME' not found or ambiguous"; rmdir "$lockdir" 2>/dev/null; exit 0; }

read -r xy_x xy_y < <(value_to_xy "$value") || { log "color conversion failed for '$value'"; rmdir "$lockdir" 2>/dev/null; exit 0; }
[ -n "${xy_x:-}" ] && [ -n "${xy_y:-}" ] || { log "empty xy for '$value'"; rmdir "$lockdir" 2>/dev/null; exit 0; }

rm -f "$stopfile"
hue_get "light/$light_id" > "$snapshot.tmp" && mv "$snapshot.tmp" "$snapshot"
# focus.sh (the client-session-changed tmux hook) reads this to map a tmux
# session back to whichever Claude session(s) are blinking for it, so
# switching to this session stops the blink without needing a prompt.
echo "$session_name" > "$sessionfile"

log "blinking ($session_name / $color_name) for session $session_id"

(
  trap 'rmdir "$lockdir" 2>/dev/null; rm -f "$sessionfile"' EXIT

  # The bridge's native `signaling` on/off flash ignores our brightness
  # setting (always pulses at full brightness), so blink by toggling
  # brightness ourselves instead -- that keeps it under our control, and
  # alternating bright/dim (rather than on/off) reads as "blinking", not
  # "the light turned off".
  bright_body="{\"on\":{\"on\":true},\"dimming\":{\"brightness\":$BLINK_BRIGHTNESS},\"color\":{\"xy\":{\"x\":$xy_x,\"y\":$xy_y}}}"
  dim_body="{\"on\":{\"on\":true},\"dimming\":{\"brightness\":$LOW_BRIGHTNESS},\"color\":{\"xy\":{\"x\":$xy_x,\"y\":$xy_y}}}"
  hue_put "$light_id" "$bright_body"

  SECONDS=0
  lit=1
  while [ "$SECONDS" -lt "$MAX_BLINK_SECONDS" ]; do
    sleep "$BLINK_INTERVAL"
    [ -f "$stopfile" ] && break
    touch "$lockdir"   # heartbeat, so a long-but-healthy wait never looks stale
    if [ "$lit" = 1 ]; then
      hue_put "$light_id" "$dim_body"
      lit=0
    else
      hue_put "$light_id" "$bright_body"
      lit=1
    fi
  done

  [ -f "$snapshot" ] && restore_from_snapshot "$light_id" "$snapshot"
  rm -f "$stopfile" "$snapshot"
  log "stopped blinking for session $session_id"
) >>"$STATE_DIR/lamp-notify.log" 2>&1 &
disown

exit 0
