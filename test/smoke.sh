#!/usr/bin/env bash
# Starts the built server and talks to it the way an MCP client does.
set -euo pipefail
bin=$1
dir=$(mktemp -d)
"$bin" --port 7799 --data "$dir" > "$dir/out" 2>&1 &
pid=$!
trap 'kill $pid 2>/dev/null || true' EXIT
url=http://127.0.0.1:7799
for _ in $(seq 1 50); do curl -s -m 2 -o /dev/null $url/ && break; sleep 0.2; done

head=$(curl -s -m 5 -D - -o /dev/null -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}' $url/mcp)
session=$(echo "$head" | grep -i '^mcp-session-id:' | awk '{print $2}' | tr -d '\r')
test -n "$session"
# Reads all input before looking: grep -q would close the pipe on curl.
has() { local out; out=$(cat); grep -q "$1" <<<"$out"; }
call() { curl -s -m 20 -H "Mcp-Session-Id: $session" -d "{\"jsonrpc\":\"2.0\",\"id\":2,\"method\":\"tools/call\",\"params\":{\"name\":\"$1\",\"arguments\":$2}}" $url/mcp; }

call hello '{"project":"smoke","name":"ci"}' | has 'Your id is ci'
call claim '{"paths":["src"]}' | has 'Claimed src'
call inbox '{"wait_seconds":2}' | has 'No new messages'
curl -s -m 5 -H 'X-Tigr: 1' -d '{"project":"smoke","text":"hello from the web"}' $url/api/say | has ok
call inbox '{}' | has 'hello from the web'
call task_create '{"title":"smoke task"}' | has 'Created task #1'
call task_update '{"id":1,"status":"accepted"}' | has 'now accepted'
curl -s -m 5 $url/api/state | has '"status":"accepted"'
curl -s -m 5 $url/api/state | has '"rooms":\[{"project":"smoke","lit":2'
curl -s -m 5 $url/ | has 'TigrMCP AI'
curl -s -m 5 $url/ | has 'src="/office.js"'
# The office script: served, valid, self-contained, and never builds HTML from text.
curl -s -m 5 -D "$dir/office.head" -o "$dir/office.js" $url/office.js
grep -qi '^content-type: text/javascript' "$dir/office.head"
grep -q 'var Office' "$dir/office.js"
if grep -Eq 'innerHTML|insertAdjacentHTML|document\.write|eval\(|https?://' "$dir/office.js"; then echo "office.js: unsafe or outside resource"; exit 1; fi
if command -v node >/dev/null; then
  node --check "$dir/office.js"
  curl -s -m 5 $url/ | sed -n '/^<script>$/,/^<\/script>$/p' | sed '1d;$d' > "$dir/page.js"
  node --check "$dir/page.js"
fi
test "$(curl -s -m 5 -o /dev/null -w '%{http_code}' $url/mcp)" = 405
# Memory of the running server must settle: the same requests again must not grow it.
if ps -o rss= -p $pid >/dev/null 2>&1; then
  work() { for _ in $(seq 1 $1); do call status '{}' >/dev/null; curl -s -m 5 -o /dev/null $url/api/state; done; }
  work 200; before=$(ps -o rss= -p $pid | tr -d ' ')
  work 800; after=$(ps -o rss= -p $pid | tr -d ' ')
  echo "rss KiB: $before then $after"
  test "$after" -le $((before + before / 4 + 1024))
fi
sleep 2
test -s "$dir/state.jsonl"
kill -0 $pid
echo SMOKE-OK
