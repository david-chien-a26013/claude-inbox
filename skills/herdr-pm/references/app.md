# Herdr APP（`hc`，herdr-core）的指令

開第一條線前先載入 `hc` skill（沒有就跑 `hc --skill` 讀官方手冊）。指令細節以手冊為準，下表只是速查。

`<線代號>` 是 terminal 位址，例如 `t25`。

| 動作 | 指令 |
|---|---|
| 讀畫面 | `hc read <t> --lines 40`（不夠再加） |
| 按鍵放行 | `hc keys <t> 1`（游標選項用 `hc keys <t> down enter`） |
| 看狀態 | `hc get <t>` 的 `status`：`working`／`idle`／`done`／`blocked`／`error`，由 claude 自己回報。`blocked` 時看 `kind`、`msg` 卡在什麼，`error` 代表出錯，再讀畫面確認 |
| 關線 | `hc kill <t>`，再用 `hc ls` 確認不在清單裡 |

SKILL.md 寫「讀畫面」「放行」「關線」時，換成上表的指令。

## 開工作線

```bash
# PM 所在的 space id
SPACE=$(hc get "$HC_TERMINAL_ID" --json | jq -r '.labels["herdr.space"]')

# 在 PM 的 space 開一個新 tab 跑 claude；PM 是它的 parent
hc run --bg --json --name <線> --cwd <worktree 絕對路徑> --outlive-parent \
  --label herdr.space="$SPACE" \
  -- env CLAUDE_INBOX_NO_DELIVER=1 claude --permission-mode <與 PM 相同的模式> -n <線名>
# 回傳的 .address（例如 t25）就是 <線代號>；-n 給的 <線名> 就是 SendMessage 的名字
```

- `--outlive-parent` 不能省：省了 PM 一重開，工作線全部跟著結束。
- `--label herdr.space=...` 不能省：沒有這個標籤，terminal 在 APP 裡看不到。
- 不要用 `herdr-app do tab.new --task` 或 `hc run ... claude "<任務>"` 帶第一則訊息，任務書照 SKILL.md「溝通」用 SendMessage 送。
- 第一次在某個資料夾開 claude 會先停在「信任這個資料夾」：`hc wait <t> --timeout 40`，`hc get <t>` 的 status 是 `blocked`、`msg` 是 `trust this folder` 時，確認路徑是自己開的 worktree，再 `hc keys <t> down enter`。
- 起來之後用 `ListAgents` 確認 `<線名>` 在清單裡，再送任務書。
- **要對話的工作線只開在本機。** 遠端機器（`hc run --on`）的 claude 不在 `ListAgents` 裡，SendMessage 送不到。遠端只開下一節的「遠端審查線」。

## 遠端審查線

code review 很花 token，可以交給遠端機器跑，用的是那台機器帳號的額度。遠端線只有單向：PM 能開線、讀畫面、按鍵、讀寫檔，對方回不了話。所以只把「一份任務檔就能做完、結果寫成檔或發到 PR」的工作開成遠端線。目前就是 code review 和 re-review。

前提（第一次用某台機器時查一次，結果記進狀態檔）：

- 成果已推到 remote，PR／MR 已開。遠端線從 remote 拿程式碼，看不到本機沒推的東西。
- 遠端有這個 repo 的 clone、`gh`／`glab` 已登入、裝了要用的 skill（例如 `athena:code-review`）。用 `hc exec --on <m> -- sh -lc '<指令>'` 查。
- `hc machine ls` 列出可用的機器。claude 要給絕對路徑：`hc exec --on <m> -- sh -lc 'command -v claude'`。

開線：

```bash
M=<machine>; R=<遠端 repo 絕對路徑>; T=$R/.athena/tmp/session-task-<線>.md
hc file write --on $M $T < <本機任務檔>   # 會自己建好上層資料夾
hc file write --on $M $R/.athena/tmp/rules-a.md < <PM repo>/.athena/tmp/rules-a.md   # 任務檔的「規則」行寫這個遠端路徑
# 任務直接放在 run 的參數裡：遠端線收不到 SendMessage，放參數裡才算它使用者給的指令
hc run --on $M --bg --json --name <線> --cwd $R --outlive-parent \
  -- /usr/bin/env CLAUDE_INBOX_NO_DELIVER=1 <claude 絕對路徑> <模式參數> -n <線> "Read $T，照檔案內容做。"
# 回傳的 .address（例如 dev-macmini-142/t1f）就是 <線代號>
```

- 第一次在那個資料夾開 claude 會停在「trust this folder」，處理方式同上一節。
- 任務檔用 `task-template.md` 範本 3。心跳寫進 `.athena/tmp/<線>-progress.md`，報告寫進 `.athena/tmp/<線>-report.md`。
- 遠端 repo 的 `.athena/tmp/` 也要被 git 忽略，做法同 SKILL.md「工作檔與狀態檔」，指令改用 `hc exec --on`。
- 把 `<線代號>` 加進 `pm-lines`。遠端線做完時，監看器會回報 `done`／`idle`，這是 PM 唯一的完成通知。
- 做完讀報告的結論段：`hc file read --on $M $R/.athena/tmp/<線>-report.md | awk '/^## /{f=/^## 結論/} f'`，要判斷時才讀其他段。報告不在、或 `hc read $M/tN --lines 40` 看到它停在權限詢問，照 SKILL.md「存活偵測」處理；按鍵前先讀畫面。
- 一台機器一次只跑一條 Deep CR。
- 收尾：`hc kill <線代號>`，再刪遠端 `.athena/tmp/` 裡這條線的檔。
