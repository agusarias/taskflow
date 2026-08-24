#!/usr/bin/env bash
# Notification hook (matcher: permission_prompt|idle_prompt|elicitation_dialog|agent_needs_input)
#
# Blinks the lamp, colored by this session's tmux color, for as long as this
# Claude Code session is waiting on input. stop.sh (the UserPromptSubmit hook)
# tells it to stop and restore the light's pre-notification state.
set -u
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$DIR/lib.sh"

session_id=$(session_id_from_payload)
[ -n "$session_id" ] || exit 0

pidfile="$STATE_DIR/$session_id.pid"
stopfile="$STATE_DIR/$session_id.stop"
snapshot="$STATE_DIR/$session_id.snapshot"

# Already blinking for this session (e.g. a repeat idle_prompt)? Don't stack a
# second loop.
if [ -f "$pidfile" ] && kill -0 "$(cat "$pidfile" 2>/dev/null)" 2>/dev/null; then
  exit 0
fi

session_name=$(tmux_session_name) || { log "not in tmux, skipping ($session_id)"; exit 0; }
color_name=$("$HOME/.tmux/session-color.sh" --current "$session_name" 2>/dev/null)
[ -n "$color_name" ] || { log "no tmux color for session '$session_name'"; exit 0; }
value=$(color_for_name "$color_name")
[ -n "$value" ] || { log "no lamp mapping for tmux color '$color_name'"; exit 0; }

hue_config || { log "lamp not configured (run 'lamp pair')"; exit 0; }
light_id=$(find_light_id)
[ -n "$light_id" ] || { log "light '$LIGHT_NAME' not found or ambiguous"; exit 0; }

read -r xy_x xy_y < <(value_to_xy "$value") || { log "color conversion failed for '$value'"; exit 0; }
[ -n "${xy_x:-}" ] && [ -n "${xy_y:-}" ] || { log "empty xy for '$value'"; exit 0; }

rm -f "$stopfile"
hue_get "light/$light_id" > "$snapshot.tmp" && mv "$snapshot.tmp" "$snapshot"

log "blinking ($session_name / $color_name) for session $session_id"

(
  echo $$ > "$pidfile"
  trap 'rm -f "$pidfile"' EXIT

  # The bridge's native `signaling` on/off flash ignores our brightness
  # setting (always pulses at full brightness), so blink by toggling `on`
  # ourselves instead -- that keeps brightness under our control.
  on_body="{\"on\":{\"on\":true},\"dimming\":{\"brightness\":$BLINK_BRIGHTNESS},\"color\":{\"xy\":{\"x\":$xy_x,\"y\":$xy_y}}}"
  hue_put "$light_id" "$on_body"

  SECONDS=0
  lit=1
  while [ "$SECONDS" -lt "$MAX_BLINK_SECONDS" ]; do
    sleep "$BLINK_INTERVAL"
    [ -f "$stopfile" ] && break
    if [ "$lit" = 1 ]; then
      hue_put "$light_id" '{"on":{"on":false}}'
      lit=0
    else
      hue_put "$light_id" "$on_body"
      lit=1
    fi
  done

  [ -f "$snapshot" ] && restore_from_snapshot "$light_id" "$snapshot"
  rm -f "$stopfile" "$snapshot"
  log "stopped blinking for session $session_id"
) >>"$STATE_DIR/lamp-notify.log" 2>&1 &
disown

exit 0
