#!/usr/bin/env bash
# Shared helpers for the lamp-notify hooks: blink a Philips Hue light,
# colored by the tmux session's own color, whenever a Claude Code session
# needs input, and restore the light's prior state once it's answered.
set -u

LIGHT_NAME="${LAMP_NOTIFY_LIGHT:-Ofi}"
STATE_DIR="${TMPDIR:-/tmp}/claude-lamp"
MAX_BLINK_SECONDS="${LAMP_NOTIFY_MAX_SECONDS:-600}"  # hard stop even if the stop hook never fires
BLINK_BRIGHTNESS="${LAMP_NOTIFY_BRIGHTNESS:-40}"     # brightness (0-100) for the "bright" phase
LOW_BRIGHTNESS="${LAMP_NOTIFY_LOW_BRIGHTNESS:-$((BLINK_BRIGHTNESS * 20 / 100))}"  # "dim" phase -- stays on, never goes fully dark
BLINK_INTERVAL="${LAMP_NOTIFY_INTERVAL:-0.5}"        # seconds per bright/dim half-cycle (also the stop latency)

mkdir -p "$STATE_DIR"

log() { printf '%s %s\n' "$(date '+%H:%M:%S')" "$*" >>"$STATE_DIR/lamp-notify.log"; }

# The `lamp` CLI's shebang points at the pipx venv python that has the `lamp`
# package (and its Hue color-conversion math) importable. Resolve it dynamically
# instead of hardcoding the venv path, since pipx can relocate it.
lamp_python() {
  local bin
  bin=$(command -v lamp) || return 1
  head -1 "$bin" | sed 's/^#!//'
}

hue_config() {
  local cfg="$HOME/.config/lamp/config.json"
  [ -f "$cfg" ] || {
    log "no lamp config at $cfg"
    return 1
  }
  HUE_IP=$(python3 -c "import json; print(json.load(open('$cfg'))['bridge_ip'])" 2>/dev/null)
  HUE_KEY=$(python3 -c "import json; print(json.load(open('$cfg'))['app_key'])" 2>/dev/null)
  [ -n "$HUE_IP" ] && [ -n "$HUE_KEY" ]
}

hue_get() { # $1 = resource path, e.g. "light" or "light/<id>" -> prints response body
  curl -sk -H "hue-application-key: $HUE_KEY" "https://$HUE_IP/clip/v2/resource/$1"
}

hue_put() { # $1 = light id, $2 = JSON body
  curl -sk -X PUT -H "hue-application-key: $HUE_KEY" \
    "https://$HUE_IP/clip/v2/resource/light/$1" -d "$2" >>"$STATE_DIR/lamp-notify.log" 2>&1
}

find_light_id() { # prints the light id matching $LIGHT_NAME, empty if none/ambiguous
  hue_get light | python3 -c "
import json, sys
name = '$LIGHT_NAME'.lower()
data = json.load(sys.stdin).get('data', [])
matches = [l for l in data if name in l['metadata']['name'].lower()]
print(matches[0]['id'] if len(matches) == 1 else '')
"
}

tmux_session_name() { # prints the tmux session this process's ancestor pane belongs to
  [ -n "${TMUX_PANE:-}" ] || return 1
  tmux display-message -p -t "$TMUX_PANE" '#{session_name}' 2>/dev/null
}

# tmux's session-color.sh palette name -> a value lamp's `color` command
# understands (a name from lamp/colors.py's NAMED_COLORS where one exists,
# else a hand-picked #rrggbb hex).
color_for_name() {
  case "$1" in
  green) echo "green" ;;
  lime) echo "#A6FF00" ;;
  teal) echo "#008080" ;;
  cyan) echo "cyan" ;;
  blue) echo "blue" ;;
  sky) echo "#33CCFF" ;;
  indigo) echo "#4B0082" ;;
  purple) echo "purple" ;;
  violet) echo "#8F00FF" ;;
  pink) echo "pink" ;;
  magenta) echo "magenta" ;;
  red) echo "red" ;;
  maroon) echo "#800000" ;;
  orange) echo "orange" ;;
  brown) echo "#8B4513" ;;
  yellow) echo "yellow" ;;
  olive) echo "#808000" ;;
  grey | gray) echo "#808080" ;;
  black) echo "warmwhite" ;;
  white) echo "white" ;;
  *) echo "" ;;
  esac
}

value_to_xy() { # $1 = lamp color name or #rrggbb hex -> prints "x y"
  local py
  py=$(lamp_python) || return 1
  "$py" -c "
import sys
from lamp.colors import resolve_to_xy
x, y = resolve_to_xy(sys.argv[1])
print(f'{x:.4f} {y:.4f}')
" "$1"
}

session_id_from_payload() { # reads the hook JSON payload from stdin, prints session_id
  python3 -c "import json, sys; print(json.load(sys.stdin).get('session_id', ''))" 2>/dev/null
}

restore_from_snapshot() { # $1 = light id, $2 = snapshot file (raw GET /light/<id> response)
  local body
  body=$(python3 -c "
import json
with open('$2') as f:
    resp = json.load(f)
light = (resp.get('data') or [{}])[0]
out = {'on': {'on': light.get('on', {}).get('on', False)}}
brightness = light.get('dimming', {}).get('brightness')
if brightness is not None:
    out['dimming'] = {'brightness': brightness}
xy = light.get('color', {}).get('xy')
if xy:
    out['color'] = {'xy': xy}
print(json.dumps(out))
" 2>>"$STATE_DIR/lamp-notify.log")
  [ -n "$body" ] && hue_put "$1" "$body"
}
