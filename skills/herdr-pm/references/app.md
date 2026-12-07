# Herdr APP（`hc`，herdr-core）的指令

開第一條線前先載入 `hc` skill（沒有就跑 `hc --skill` 讀官方手冊）。指令細節以手冊為準，下表只是速查。

`<線代號>` 是 terminal 位址，例如 `t25`。

| 動作 | 指令 |
|---|---|
| 讀畫面 | `hc read <t> --lines 120` |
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
- **工作線只開在本機。** 遠端機器（`hc run --on`）的 claude 不在 `ListAgents` 裡，SendMessage 送不到。
