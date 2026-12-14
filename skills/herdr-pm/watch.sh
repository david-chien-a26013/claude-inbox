#!/usr/bin/env bash
# herdr-pm 背景監看器：收件匣有回覆，或 PM 開的線狀態「變成」要處理的值時結束並印出原因。
# 用法：watch.sh <線代號>...   （TUI 是 pane_id；APP 是 terminal 位址，遠端線是 <machine>/tN）
# 沒有工作線時不帶參數，只等收件匣。
# 啟動時的狀態只當基準、不回報；之後某條線變成下列狀態才回報：
#   本機線：blocked／waiting／error（做完由 SendMessage 的 idle 通知叫醒 PM）
#   遠端線：再加 done／idle（遠端線不能 SendMessage，做完只能靠這裡）
# 輸出第一個字：INBOX＝有回覆；LINE＝有線狀態變了；INBOX-ERROR＝inbox 指令本身壞了。
# 只用 bash 3.2 有的語法（macOS 內建的 bash）。
MINE="$*"
here=$(cd "$(dirname "$0")" && pwd)
if command -v inbox >/dev/null 2>&1; then INBOX=(inbox)
else INBOX=(python3 "$here/../../inbox/inbox.py"); fi

# 每行印「線代號 狀態 名稱」，只印 MINE 裡的線
statuses() {
  [ -z "$MINE" ] && return
  if [ "${HERDR_ENV:-}" = 1 ]; then
    herdr agent list 2>/dev/null | MINE="$MINE" python3 -c "import json,sys,os;m=os.environ['MINE'].split();print('\n'.join(a['pane_id']+' '+a['agent_status']+' '+(a['tokens'].get('cs') or '') for a in json.load(sys.stdin)['result']['agents'] if a['pane_id'] in m))"
  else
    hc ls --json 2>/dev/null | jq -r --arg m "$MINE" '($m|split(" ")) as $mine | .terminals[] | select(.address as $a | $mine | index($a)) | "\(.address) \(.status // "none") \(.name // "")"'
  fi
}

# 從上一輪的輸出比出「狀態變了、而且要處理」的線
changed() {  # $1＝上一輪 statuses，$2＝這一輪 statuses
  PREV="$1" awk '
    BEGIN { n = split(ENVIRON["PREV"], ls, "\n"); for (i = 1; i <= n; i++) { split(ls[i], f, " "); if (f[1] != "") old[f[1]] = f[2] } }
    $1 == "" { next }
    old[$1] == $2 { next }
    $2 ~ /^(blocked|waiting|error)$/ || ($2 ~ /^(done|idle)$/ && $1 ~ /\//) { print $1, $3, $2 }
  ' <<<"$2"
}

last=$(statuses)
while true; do
  ans=$("${INBOX[@]}" wait --timeout 30 2>&1); rc=$?   # 0＝有回覆，2＝30 秒內沒有
  [ $rc -eq 0 ] && { echo "INBOX: $ans"; exit 0; }
  [ $rc -ne 2 ] && { echo "INBOX-ERROR($rc): $ans"; exit 1; }
  now=$(statuses)
  hits=$(changed "$last" "$now")
  [ -n "$hits" ] && { printf 'LINE:\n%s\n' "$hits"; exit 0; }
  last=$now
done
