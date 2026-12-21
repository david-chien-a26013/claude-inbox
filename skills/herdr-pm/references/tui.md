# herdr TUI（`herdr`）的指令

`<線代號>` 是 pane_id，例如 `w1:p70`。

| 動作 | 指令 |
|---|---|
| 讀畫面 | `herdr pane read <pane> --source recent-unwrapped --lines 40`（不夠再加） |
| 按鍵放行 | `herdr pane send-keys <pane> 1` |
| 看狀態 | `herdr agent list` 的 `agent_status` |
| 關線 | `herdr tab close` |

SKILL.md 寫「讀畫面」「放行」「關線」時，換成上表的指令。

## 開工作線

```bash
# 開 tab，取 .result.root_pane.pane_id
herdr tab create --workspace "$HERDR_WORKSPACE_ID" --label "<線> <階段>" \
  --cwd <worktree 絕對路徑> --env CLAUDE_INBOX_NO_DELIVER=1 --no-focus

# 起 claude；回傳的 .result.agent.tokens.cs 就是 SendMessage 的名字
herdr agent start <name> --kind claude --pane <pane_id> --timeout 120000 \
  -- --permission-mode <與 PM 相同的模式>
```
