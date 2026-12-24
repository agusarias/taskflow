#!/usr/bin/env bash
# tf-status — show the taskflow queue at a glance.
#
# Usage: tf-status.sh [-a|--all] [-j|--json] [-q|--queue <dir>] [-h|--help]
#
#   -a, --all     also list the contents of done/ and defer/ (default: counts only)
#   -j, --json    machine-readable output
#   -q, --queue   queue directory (default: <git root>/docs/tasks, else ./docs/tasks)
#
# Exit codes: 0 ok, 1 usage error, 2 queue directory not found.

set -uo pipefail

show_all=0
as_json=0
queue=""

while [ $# -gt 0 ]; do
  case "$1" in
    -a|--all)   show_all=1; shift ;;
    -j|--json)  as_json=1; shift ;;
    -q|--queue) queue="${2-}"; [ -n "$queue" ] || { echo "tf-status: --queue needs a directory" >&2; exit 1; }; shift 2 ;;
    -h|--help)  awk 'NR>1 && /^#/ { sub(/^# ?/, ""); print; next } NR>1 { exit }' "$0"; exit 0 ;;
    *)          echo "tf-status: unknown argument '$1' (try --help)" >&2; exit 1 ;;
  esac
done

if [ -z "$queue" ]; then
  root=$(git rev-parse --show-toplevel 2>/dev/null) || root="$PWD"
  queue="$root/docs/tasks"
fi

if [ ! -d "$queue" ]; then
  echo "tf-status: no queue directory at $queue" >&2
  exit 2
fi

# Emit one TSV record per task: status<TAB>date<TAB>slug<TAB>title<TAB>worktree<TAB>bucket<TAB>tier
scan() {
  local dir="$1" bucket="$2" f
  [ -d "$dir" ] || return 0
  for f in "$dir"/*.md; do
    [ -e "$f" ] || continue
    awk -v file="$f" -v bucket="$bucket" '
      function trim(s) { gsub(/^[ \t]+|[ \t\r]+$/, "", s); return s }
      BEGIN { status=""; title=""; worktree=""; tier="" }
      title == "" && /^#[ \t]/ { title = trim(substr($0, 2)) }
      status == "" && /^\*\*Status:\*\*/ {
        s = tolower(trim(substr($0, index($0, "**Status:**") + 11)))
        gsub(/`/, "", s); status = s
      }
      worktree == "" && /^\*\*Worktree:\*\*/ {
        worktree = trim(substr($0, index($0, "**Worktree:**") + 13))
        gsub(/`/, "", worktree)
      }
      tier == "" && /^\*\*Release tier:\*\*/ {
        t = tolower(trim(substr($0, index($0, "**Release tier:**") + 17)))
        gsub(/`/, "", t); tier = t
      }
      # header block is short; stop once past it
      NR > 45 && status != "" { exit }
      END {
        base = file; sub(/.*\//, "", base); sub(/\.md$/, "", base)
        date = "?"; slug = base
        if (base ~ /^[0-9]{4}-[0-9]{2}-[0-9]{2}-/) {
          date = substr(base, 1, 10); slug = substr(base, 12)
        }
        if (status == "") status = "unknown"
        if (title == "")  title = slug
        if (worktree == "") worktree = "none"
        if (tier == "") tier = "manual-gate"
        printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\n", status, date, slug, title, worktree, bucket, tier
      }
    ' "$f"
  done
}

records=$( { scan "$queue" active; scan "$queue/done" done; scan "$queue/defer" defer; } )

if [ "$as_json" -eq 1 ]; then
  printf '%s\n' "$records" | awk -v queue="$queue" -F'\t' '
    function esc(s) { gsub(/\\/, "\\\\", s); gsub(/"/, "\\\"", s); return s }
    BEGIN { printf "{\n  \"queue\": \"%s\",\n  \"tasks\": [", esc(queue); n = 0 }
    NF >= 7 {
      printf "%s\n    {\"status\":\"%s\",\"date\":\"%s\",\"slug\":\"%s\",\"title\":\"%s\",\"worktree\":\"%s\",\"bucket\":\"%s\",\"release_tier\":\"%s\"}",
        (n++ ? "," : ""), esc($1), esc($2), esc($3), esc($4), esc($5), esc($6), esc($7)
    }
    END { printf "%s  ]\n}\n", (n ? "\n" : "") }'
  exit 0
fi

printf '%s\n' "$records" | awk -v queue="$queue" -v show_all="$show_all" -F'\t' '
  BEGIN {
    split("blocked review validating released in-progress ready agreed draft unknown", order, " ")
    nactive = 0; ndone = 0; ndefer = 0
  }
  NF < 7 { next }
  {
    key = $1
    if ($6 == "done")  { ndone++;  if (!show_all) next; key = "done" }
    if ($6 == "defer") { ndefer++; if (!show_all) next; key = "defer" }
    if ($6 == "active") nactive++
    t = $4
    if (length(t) > 48) t = substr(t, 1, 47) "\xe2\x80\xa6"
    tier_tag = ($7 == "auto" ? "[auto]" : "")
    wt_tag = ($5 == "none" ? "" : "wt: " $5)
    meta = tier_tag (tier_tag != "" && wt_tag != "" ? " " : "") wt_tag
    line = sprintf("  %-10s  %-48s  %s", $2, t, meta)
    sub(/[ \t]+$/, "", line)
    lines[key] = lines[key] line "\n"
    count[key]++
  }
  END {
    printf "Taskflow queue — %s\n", queue
    printf "%d active · %d done · %d deferred\n", nactive, ndone, ndefer

    if (show_all) { order[10] = "done"; order[11] = "defer" }
    shown = 0
    for (i = 1; i <= 11; i++) {
      k = order[i]
      if (k == "" || !(k in count)) continue
      printf "\n%s (%d)\n", k, count[k]
      printf "%s", lines[k]
      shown += count[k]
    }
    if (shown == 0) printf "\n(nothing active — queue is empty)\n"
  }'
