#!/usr/bin/env bash
# See the Agent Wall's status marks without your own agents: opens N stand-in agents (demo/agent.sh, no Claude, no
# usage) in a Rex session named "demo", shows it in the Rex app and puts the wall up. The stand-ins work, stop to ask
# (⏳ → 🔵), and finish (✅), so every mark shows within a minute. Press Enter here to close it all.
#   demo/try-wall.sh [N]   N stand-ins, 2–6 (default 4)
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
PATH="$PATH:$HOME/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS"
command -v rex >/dev/null || { echo "Rex isn't installed (no rex command)." >&2; exit 1; }

app=$(rex client ls --json | jq -r 'first(.clients[] | select(.info.kind? == "app") | .client_id) // empty')
[ -n "$app" ] || { echo "Open the Rex app first." >&2; exit 1; }
back=$(rex client ls --json | jq -r --arg c "$app" '.clients[] | select(.client_id == $c) | .session_ids[0] // empty')

# A demo closed in the app leaves its saved state behind: clear it first.
last=${XDG_STATE_HOME:-$HOME/.local/state}/rex-wall/demo.json
[ -f "$last" ] && ! rex session inspect "$(jq -r .demo "$last")" --json >/dev/null 2>&1 && "$here/start.sh" --stop >/dev/null
"$here/start.sh" --stand-ins --no-view "${1:-4}" >/dev/null
demo=$(jq -r .demo "${XDG_STATE_HOME:-$HOME/.local/state}/rex-wall/demo.json")
close() {
  "$here/start.sh" --stop >/dev/null
  [ -n "$back" ] && rex -C "$app" do session.select session_id="$back" >/dev/null 2>&1 || true
  echo "Closed."
}
trap close EXIT

rex -C "$app" do session.select session_id="$demo" >/dev/null 2>&1 || echo "(Pick the \"demo\" session in Rex by hand.)"
sleep 1
"$here/../bin/rex-wall" -s "$demo" on >/dev/null

cat <<EOF
The "demo" session is up in Rex, on the wall. Each pane's name follows its agent:
  ⏳ working   🔵 waiting on you (press Enter in that pane to answer)   ✅ done, until you click in
The wall's tab counts who's waiting.
Cmd+Shift+A puts the tabs back (their own tab marks are Rex's) and again brings the wall back.

Press Enter here to close the demo.
EOF
read -r _
