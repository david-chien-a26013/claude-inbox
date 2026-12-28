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
  -- env CLAUDE_INBOX_NO_DELIVER=1 <模式規則要求的環境變數> claude <模式參數> --permission-mode <與 PM 相同的模式> -n <線名>
# 回傳的 .address（例如 t25）就是 <線代號>；-n 給的 <線名> 就是 SendMessage 的名字
```

- `--outlive-parent` 不能省：省了 PM 一重開，工作線全部跟著結束。
- `--label herdr.space=...` 不能省：沒有這個標籤，terminal 在 APP 裡看不到。
- 不要用 `herdr-app do tab.new --task` 或 `hc run ... claude "<任務>"` 帶第一則訊息，任務書照 SKILL.md「溝通」用 SendMessage 送。
- 第一次在某個資料夾開 claude 會先停在「信任這個資料夾」：`hc wait <t> --timeout 40`，`hc get <t>` 的 status 是 `blocked`、`msg` 是 `trust this folder` 時，確認路徑是自己開的 worktree，再 `hc keys <t> down enter`。
- 起來之後用 `ListAgents` 確認 `<線名>` 在清單裡，再送任務書。
- **要對話的工作線只開在本機。** 遠端機器（`hc run --on`）的 claude 不在 `ListAgents` 裡，SendMessage 送不到，只能當下一節的「單向線」。

## 單向線

遠端機器上的 Claude，以及本機的外部 agent（agy、Cursor 等），都收不到 SendMessage，也回不了話。PM 只能開線、讀畫面、按鍵、讀寫檔。所以只派「一份任務檔就能做完、結果寫成檔」的工作：code review、驗證、實機、e2e、重現、計畫已核准的實作。

### 任務檔

用 `task-template.md` 對應的範本，另外寫明：

- 需要的東西全部列出：起點 SHA、要讀的檔、環境怎麼用、已裁決的事。中途沒辦法補問，遇到沒寫到的決定就寫進報告停下。
- 進度寫 `.athena/tmp/<線>-progress.md`，報告寫 `.athena/tmp/<線>-report.md`（驗證線是 `-verify.md`）。
- **全部做完、報告寫好後，最後才建 `.athena/tmp/<線>-DONE`**，內容一行結論。
- 不推送、不開 PR、不動工單，成果留在本機 commit，由 PM 取回後推送。使用者已同意由它發布的（例如 CR comment）才例外。

任務檔、規則檔和它要讀的檔放在那條線的 cwd 底下。外部 agent 讀 cwd 以外的檔可能每次都跳權限詢問。

### 前提（第一次用某台機器或某個 agent 時查一次，結果記進專案的環境筆記）

- 遠端：`hc machine ls` 看連線狀態；`hc exec --on <m> -- sh -lc '<指令>'` 查 repo clone、`claude` 絕對路徑、`gh`／`glab` 登入、要用的 skill，以及連不連得到 git remote。
- 外部 agent：用一個唯讀的小任務試一次，確認它讀得到檔、跑得了指令、會建 `DONE`。
- cwd 的 `.athena/tmp/` 被 git 忽略，做法同 SKILL.md「工作檔與狀態檔」。

### 送程式碼

已推到 remote、那台機器也連得到，就讓它自己 fetch。其他情況用 bundle：

```bash
git -C <worktree> bundle create <檔> <分支> ^<對方已有的 SHA>
hc file write --on $M <遠端檔> < <檔>
hc exec --on $M -- sh -lc 'cd <repo> && git fetch <遠端檔> <分支> && git worktree add <路徑> -b <分支> FETCH_HEAD && git -C <路徑> rev-parse HEAD'
```

印出的 SHA 要等於送出的 head，才開線。取回反過來做：對方建 bundle，PM 用 `hc exec --on $M -- cat <檔> > <本機檔>` 取回（二進位檔不用 `hc file read`），`git bundle verify` 後 fetch，核對 SHA 等於報告寫的 head，再推送。

### 開線

```bash
# 遠端 Claude。任務放在參數裡：這樣才算它使用者給的指令，用 hc send 送會被當成別的 session 的請求
M=<machine>; R=<遠端 cwd 絕對路徑>; T=$R/.athena/tmp/session-task-<線>.md
hc file write --on $M $T < <本機任務檔>
hc file write --on $M $R/.athena/tmp/rules-a.md < <PM repo>/.athena/tmp/rules-a.md   # 驗證線送 rules-verify.md；任務檔的「規則」行寫遠端路徑
hc run --on $M --bg --json --name <線> --cwd $R --outlive-parent \
  -- /usr/bin/env CLAUDE_INBOX_NO_DELIVER=1 <模式規則要求的環境變數> <claude 絕對路徑> <模式參數> --permission-mode <與 PM 相同的模式> -n <線> "Read $T，照檔案內容做。"

# 本機外部 agent
hc run --bg --json --name <線> --cwd <worktree> --outlive-parent --label herdr.space="$SPACE" \
  -- env CLAUDE_INBOX_NO_DELIVER=1 <agent 指令與參數> "讀 <任務檔絕對路徑>，照檔案內容做。"
```

- 模式參數裡的檔（例如 `--append-system-prompt-file`）要在那台機器上存在，沒有就先送過去。
- 外部 agent 的權限參數選「需要時會詢問」的模式，不用全部放行的參數。實際指令、模型名記在專案的環境筆記，不寫進本 skill。
- 開完等十幾秒讀一次畫面：可能停在「trust this folder」或 MCP server 的啟用詢問。外部 agent 啟動時短暫的 `blocked (auth)` 通常會自己過去，還停著才處理。
- 把 `<線代號>` 加進 `pm-lines`。監看器報 `done`／`idle` 是 PM 唯一的完成通知。
- 一台機器一次只跑一條 Deep CR；同一套實機環境一次只給一個版本用。

### 收件

1. 監看器報停下後先看 `DONE` 在不在。在，就讀報告的結論段；遠端用 `hc file read --on $M <報告> | awk '/^## /{f=/^## 結論/} f'`。
2. 不在，就讀畫面 40 行與 progress 檔，判斷是權限詢問、額度用完、出錯還是漏建檔。額度用完時記下恢復時間，已落檔的部分照樣能用。
3. 外部 agent 的結論是自報，照 `context.md`「分派」安排 Claude 複驗。
4. 收尾：取回報告與成果後 `hc kill <線代號>`，從 `pm-lines` 刪掉，再刪這條線留在遠端的檔。它另外開的 dev server、容器也要收，或在狀態檔寫明誰在用。
