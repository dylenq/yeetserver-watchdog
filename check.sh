#!/usr/bin/env bash
# Checks each host in sites.txt from outside, compares with state.txt and
# pushes to ntfy only when a host changes between up and down.
set -uo pipefail

: "${NTFY_TOPIC:?NTFY_TOPIC secret is not set}"
STATE=state.txt
touch "$STATE"

declare -A prev
while read -r h s; do [[ -n ${h:-} ]] && prev[$h]=$s; done < "$STATE"

push() { # title priority tags message
  curl -fsS -m 20 -H "Title: $1" -H "Priority: $2" -H "Tags: $3" -d "$4" "https://ntfy.sh/$NTFY_TOPIC" >/dev/null
}

if [[ ${TEST_PUSH:-false} == true ]]; then
  push "yeetserver watchdog" 3 "white_check_mark" "Test from GitHub Actions: the outside check can reach ntfy."
fi

hosts=$(grep -vE '^\s*(#|$)' sites.txt)
total=0; ndown=0; went_down=(); came_up=(); : > state.new
for h in $hosts; do
  total=$((total + 1)); st=down; code=000
  for attempt in 1 2 3; do
    code=$(curl -s -o /dev/null -m 15 -w '%{http_code}' "https://$h/")
    if [[ $code =~ ^[1-4][0-9][0-9]$ ]]; then st=up; break; fi
    sleep 10
  done
  echo "$h $st" >> state.new
  echo "$h -> $st ($code)"
  [[ $st == down ]] && ndown=$((ndown + 1))
  was=${prev[$h]:-up}
  [[ $was == up && $st == down ]] && went_down+=("$h (HTTP $code)")
  [[ $was == down && $st == up ]] && came_up+=("$h")
done
mv state.new "$STATE"

all_was_down=true
for h in $hosts; do [[ ${prev[$h]:-up} == up ]] && all_was_down=false; done

if (( ndown == total )) && ! $all_was_down; then
  push "yeetserver unreachable" 5 "rotating_light" "None of the $total public sites answer from the internet. The server, its internet connection, the router port-forward or DNS is down."
elif (( ndown < total )) && $all_was_down && (( ${#came_up[@]} > 0 )); then
  push "yeetserver reachable again" 3 "white_check_mark" "Back online from the internet: ${came_up[*]}"
else
  (( ${#went_down[@]} > 0 )) && push "yeetserver site down" 4 "warning" "Not reachable from the internet: ${went_down[*]}"
  (( ${#came_up[@]} > 0 )) && push "yeetserver site recovered" 3 "white_check_mark" "Reachable again: ${came_up[*]}"
fi
exit 0
