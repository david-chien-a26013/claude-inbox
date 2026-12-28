#!/usr/bin/env bash
# herdr-pm 背景監看器：收件匣有回覆，或 PM 開的線狀態「變成」要處理的值時結束並印出原因。
# 用法：watch.sh [<線代號>...]
#   線清單每輪從 $PWD/.athena/tmp/pm-lines 讀（一行一個線代號，# 開頭是註解），再加上參數裡的線。
#   開線、關線時改 pm-lines 就好，不用重起監看器。HERDR_PM_LINES 可改清單檔路徑。
#   線代號：TUI 是 pane_id；APP 是 terminal 位址，遠端線是 <machine>/tN。
# 某條線在上一輪已經在清單裡，這一輪狀態變成下列值才回報（新加進清單的線先當基準）：
#   本機線：blocked／waiting／error（做完由 SendMessage 的 idle 通知叫醒 PM）
#   遠端線：再加 done／idle（遠端線不能 SendMessage，做完只能靠這裡）
# 本機的外部 agent（APP，agent 不是 claude-code，例如 agy、Cursor）也不能 SendMessage：連續 3 輪都是
#   done／idle 才回報（啟動或換步驟時會短暫閒置）。同一線同一 turn 只報一次，記在「<清單檔>.reported」，
#   所以監看器沒在跑時做完的，重起後也會補報。
# 同一份清單檔只留一個監看器：啟動時收掉上一個（/clear 後舊的還活著，會搶收件匣答案，
#   也量不到新 PM 的 context）。PID 與啟動時間記在「<清單檔>.watch」。
# 本機線（APP）每 5 分鐘量一次 context，「跨過」門檻 HERDR_PM_CONTEXT_LIMIT（預設 250000 token）時回報；
#   啟動時已經超過的線當基準，不重報。TUI 拿不到線名，不量。
# 每分鐘量 PM 自己的 context（靠 CLAUDE_CODE_SESSION_ID 找 transcript）：超過 HERDR_PM_SELF_LIMIT
#   （預設 170000）回報「收尾再清」，超過 HERDR_PM_SELF_HARD（預設 220000）回報「現在清」；
#   同一個 session 之後每再多 HERDR_PM_SELF_STEP（預設 50000）才再報一次，
#   重起監看器不會重複報。
# 輸出第一個字：INBOX＝有回覆；LINE＝有線狀態變了；CONTEXT＝有線的 context 跨過門檻；
#   PM-CONTEXT＝PM 自己的 context 過門檻；INBOX-ERROR＝inbox 指令本身壞了。
# 只用 bash 3.2 有的語法（macOS 內建的 bash）。
ARGS="$*"
LINES_FILE=${HERDR_PM_LINES:-$PWD/.athena/tmp/pm-lines}
here=$(cd "$(dirname "$0")" && pwd)
if command -v inbox >/dev/null 2>&1; then INBOX=(inbox)
else INBOX=(python3 "$here/../../inbox/inbox.py"); fi

# 目前要盯的線：參數 + 清單檔，以空白分隔
mine() {
  { printf '%s\n' $ARGS; [ -f "$LINES_FILE" ] && sed 's/#.*//' "$LINES_FILE"; } | awk 'NF { print $1 }' | sort -u | tr '\n' ' '
}

# 每行印「線代號 狀態 名稱」，只印 MINE 裡的線
statuses() {
  [ -z "$MINE" ] && return
  if [ "${HERDR_ENV:-}" = 1 ]; then
    herdr agent list 2>/dev/null | MINE="$MINE" python3 -c "import json,sys,os;m=os.environ['MINE'].split();print('\n'.join(a['pane_id']+' '+a['agent_status']+' '+(a['tokens'].get('cs') or '') for a in json.load(sys.stdin)['result']['agents'] if a['pane_id'] in m))"
  else
    hc ls --json 2>/dev/null | jq -r --arg m "$MINE" '($m|split(" ")) as $mine | .terminals[] | select(.address as $a | $mine | index($a)) | "\(.address) \(.status // "none") \(.name // "")"'
  fi
}

# 從上一輪的輸出比出「狀態變了、而且要處理」的線；上一輪不在的線只當基準
changed() {  # $1＝上一輪 statuses，$2＝這一輪 statuses
  PREV="$1" awk '
    BEGIN { n = split(ENVIRON["PREV"], ls, "\n"); for (i = 1; i <= n; i++) { split(ls[i], f, " "); if (f[1] != "") old[f[1]] = f[2] } }
    $1 == "" || !($1 in old) { next }
    old[$1] == $2 { next }
    $2 ~ /^(blocked|waiting|error)$/ || ($2 ~ /^(done|idle)$/ && $1 ~ /\//) { print $1, $3, $2 }
  ' <<<"$2"
}

# 每行印「線代號 turn 狀態 名稱」，只印 MINE 裡停下來的本機外部 agent；turn 0 是還沒開工
external_stopped() {
  [ -z "$MINE" ] || [ "${HERDR_ENV:-}" = 1 ] && return
  hc ls --json 2>/dev/null | jq -r --arg m "$MINE" '($m|split(" ")) as $mine | .terminals[]
    | select(.address as $a | $mine | index($a)) | select(.address | contains("/") | not)
    | select((.agent // "claude-code") != "claude-code" and (.status == "done" or .status == "idle") and (.turn // 0) > 0)
    | "\(.address) \(.turn) \(.status) \(.name // "")"'
}

STOP_ROUNDS=3
ext_count=""   # 每行「線代號 turn 連續停下的輪數」
# 停滿 STOP_ROUNDS 輪、而且這個 turn 還沒報過的線放進 ext_hits（每行「線代號 名稱 狀態」）
check_external() {
  local stopped a t st name n next=""
  ext_hits=""
  stopped=$(external_stopped)
  while read -r a t st name; do
    [ -z "$a" ] && continue
    grep -qxF "$a $t" "$LINES_FILE.reported" 2>/dev/null && continue
    n=$(awk -v a="$a" -v t="$t" '$1 == a && $2 == t { print $3 }' <<<"$ext_count")
    n=$((${n:-0} + 1))
    next="$next$a $t $n"$'\n'
    if [ "$n" -ge "$STOP_ROUNDS" ]; then
      ext_hits="$ext_hits$a $name $st"$'\n'
      echo "$a $t" >> "$LINES_FILE.reported"
    fi
  done <<<"$stopped"
  ext_count=$next
}

# 印出 PID 的啟動時間，用來分辨 PID 是否已分給別的程式
started() { LC_ALL=C ps -o lstart= -p "$1" 2>/dev/null; }

# $1 與它底下所有行程的 PID
tree() {
  local c
  echo "$1"
  for c in $(pgrep -P "$1"); do tree "$c"; done
}

# 收掉盯同一份清單檔的上一個監看器，再登記自己
take_over() {
  local pid when
  [ -d "$(dirname "$LINES_FILE")" ] || return
  if read -r pid when 2>/dev/null < "$LINES_FILE.watch" && [ -n "$pid" ] && [ "$pid" != $$ ] &&
     [ "$(started "$pid" | xargs)" = "$when" ]; then
    kill $(tree "$pid") 2>/dev/null
  fi
  echo "$$ $(started $$ | xargs)" > "$LINES_FILE.watch"
}

LIMIT=${HERDR_PM_CONTEXT_LIMIT:-250000}

# 每行印「線名 token數」，只印超過門檻的本機線
over_limit() {
  [ "${HERDR_ENV:-}" = 1 ] && return
  names=$(statuses | awk '$1 !~ /\// && $3 != "" { $1 = ""; $2 = ""; sub(/^  /, ""); print }')
  [ -z "$names" ] && return
  printf '%s\n' "$names" | tr '\n' '\0' | xargs -0 python3 -I "$here/line_context.py" 2>/dev/null |
    awk -v lim="$LIMIT" '$NF + 0 > lim'
}

SELF_LIMIT=${HERDR_PM_SELF_LIMIT:-170000}
SELF_HARD=${HERDR_PM_SELF_HARD:-220000}
SELF_STEP=${HERDR_PM_SELF_STEP:-50000}
# PM 自己的 context 過門檻就印出並結束
check_self() {
  [ -z "${CLAUDE_CODE_SESSION_ID:-}" ] && return
  self=$(python3 -I "$here/line_context.py" --session "$CLAUDE_CODE_SESSION_ID" 2>/dev/null)
  [ -z "$self" ] && return
  mark="${TMPDIR:-/tmp}/herdr-pm-self-$CLAUDE_CODE_SESSION_ID"
  prev=$(cat "$mark" 2>/dev/null)
  # 上次報過的值比現在大，代表中間壓縮過，重新從門檻算
  if [ -z "$prev" ] || [ "$prev" -gt "$self" ]; then next=$SELF_LIMIT
  elif [ "$prev" -le "$SELF_HARD" ]; then next=$((SELF_HARD + 1))
  else next=$((prev + SELF_STEP)); fi
  if [ "$self" -gt "$SELF_LIMIT" ] && [ "$self" -ge "$next" ]; then
    echo "$self" > "$mark"
    if [ "$self" -gt "$SELF_HARD" ]; then echo "PM-CONTEXT: ${self} token，現在清（門檻 ${SELF_HARD}）"
    else echo "PM-CONTEXT: ${self} token，收尾再清（門檻 ${SELF_LIMIT}）"; fi
    exit 0
  fi
}

take_over
check_self
MINE=$(mine)
last=$(statuses)
ctx_last=$(over_limit)
tick=0
while true; do
  ans=$("${INBOX[@]}" wait --timeout 30 2>&1); rc=$?   # 0＝有回覆，2＝30 秒內沒有
  [ $rc -eq 0 ] && { echo "INBOX: $ans"; exit 0; }
  [ $rc -ne 2 ] && { echo "INBOX-ERROR($rc): $ans"; exit 1; }
  MINE=$(mine)
  now=$(statuses)
  hits=$(changed "$last" "$now")
  check_external
  hits=$(printf '%s\n%s\n' "$hits" "$ext_hits" | sed '/^$/d')
  [ -n "$hits" ] && { printf 'LINE:\n%s\n' "$hits"; exit 0; }
  last=$now
  tick=$((tick + 1))
  [ $((tick % 2)) -eq 0 ] && check_self
  if [ $((tick % 10)) -eq 0 ]; then
    ctx_now=$(over_limit)
    # 只回報這次才超過的線（上一輪不在名單裡）
    new=$(PREV="$ctx_last" awk '
      function key(s) { sub(/ [0-9]+$/, "", s); return s }
      BEGIN { n = split(ENVIRON["PREV"], ls, "\n"); for (i = 1; i <= n; i++) if (ls[i] != "") old[key(ls[i])] = 1 }
      $0 != "" && !(key($0) in old)
    ' <<<"$ctx_now")
    [ -n "$new" ] && { printf 'CONTEXT（門檻 %s）:\n%s\n' "$LIMIT" "$new"; exit 0; }
    ctx_last=$ctx_now
  fi
done
