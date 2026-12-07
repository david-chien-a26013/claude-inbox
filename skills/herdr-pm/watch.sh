#!/usr/bin/env bash
# herdr-pm 背景監看器：收件匣有回覆，或 PM 開的線 blocked／error 時結束並印出原因。
# 用法：watch.sh <線代號>...   （TUI 是 pane_id，APP 是 terminal 位址）
# 沒有工作線時不帶參數，只等收件匣。
# 輸出第一個字：INBOX＝有回覆；BLOCKED＝有線卡住；INBOX-ERROR＝inbox 指令本身壞了。
MINE="$*"
here=$(cd "$(dirname "$0")" && pwd)
if command -v inbox >/dev/null 2>&1; then INBOX=(inbox)
else INBOX=(python3 "$here/../../inbox/inbox.py"); fi

blocked() {
  [ -z "$MINE" ] && return
  if [ "${HERDR_ENV:-}" = 1 ]; then
    herdr agent list 2>/dev/null | MINE="$MINE" python3 -c "import json,sys,os;m=os.environ['MINE'].split();r=[a['pane_id']+' '+(a['tokens'].get('cs') or '') for a in json.load(sys.stdin)['result']['agents'] if a['agent_status'] in ('blocked','waiting') and a['pane_id'] in m];print('\n'.join(r))"
  else
    hc ls --json 2>/dev/null | jq -r --arg m "$MINE" '($m|split(" ")) as $mine | .terminals[] | select((.status=="blocked" or .status=="error") and (.address as $a | $mine | index($a))) | "\(.address) \(.name // "") \(.status)"'
  fi
}

while true; do
  ans=$("${INBOX[@]}" wait --timeout 30 2>&1); rc=$?   # 0＝有回覆，2＝30 秒內沒有
  [ $rc -eq 0 ] && { echo "INBOX: $ans"; exit 0; }
  [ $rc -ne 2 ] && { echo "INBOX-ERROR($rc): $ans"; exit 1; }
  out=$(blocked)
  [ -n "$out" ] && { echo "BLOCKED: $out"; exit 0; }
done
