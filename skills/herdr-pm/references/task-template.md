# 任務檔範本

PM 開工作線前，從下面挑一個範本，複製成 `<PM repo>/.athena/tmp/session-task-<線>-<階段>.md`，填 `<>` 的欄位，刪掉不適用的區塊。每份都帶「規則」那一行，指向 `rules-a.md`（驗證線指向 `rules-verify.md`）。

工作線看不到 PM 的對話，任務檔是它拿到的唯一交接。決策、背景、驗收條件都寫進檔裡，不要寫「照之前討論的」。

寫法：

- **skill 用名稱，不用路徑。** 寫「叫用 `mattpocock-skills:pr`」。含版本號的路徑（`~/.claude/plugins/cache/<plugin>/<版本>/...`）換機器或升版就失效。
- **不能用 Skill tool 叫用的 skill，寫「Read 它的 SKILL.md」。** frontmatter 有 `disable-model-invocation: true` 的都是，例如 `poteto-mode`、`no-comments`、`principle-*`。任務檔寫名稱和找檔指令，不寫絕對路徑：`find ~/.claude/plugins/marketplaces -path '*/skills/<名稱>/SKILL.md' | head -1`。
- **每個範本都要有停止點**，例如「等待確認」「不合併」「回報 PR 網址」，工作線才知道做到哪裡算完。
- **用正向寫法**：寫「推送被拒就停下回報」，不寫「不要用別的帳號推送」。只有守衛類規則保留明確的禁止。
- **完成條件寫成可以實跑判斷的主張**（✅「金額 0.5 的明細，彙總取位後等於 1」；❌「金額計算正確」）。驗證方式讓工作線選，PM 只定要成立的結果。工作線照它交實證，驗證線照它重跑。

## 要讀的原則（`rules-a.md` 第 9 條）

選用。任務有明顯對應的情境時，PM 挑原則寫在任務書的「第 9 條：開工前 Read <檔>」一行（`rules-a.md` 第 9 條會叫工作線去讀）。第一次挑之前 Read `${CLAUDE_PLUGIN_ROOT}/skills/herdr-pm/references/principles.md`：裡面有每條原則的適用情境、依任務類型的預設組合，以及找檔指令。第 9 條照上面「不能用 Skill tool 叫用的 skill」的寫法，給原則名稱和找檔指令。

## 共用規則檔（複製，不手寫）

工作線與驗證線的固定規則放在本 skill 的 `references/` 裡。每個 repo 第一次派工前用 `cp` 放進 `.athena/tmp/`，PM 不必 Read 也不必重寫內容：

```bash
R=<PM repo 絕對路徑>/.athena/tmp; S="${CLAUDE_PLUGIN_ROOT}/skills/herdr-pm/references"
cp "$S/line-rules.md" "$R/rules-a.md"; cp "$S/verify-rules.md" "$R/rules-verify.md"
```

專案自己的規則（推送方式、程序管理、要保留的 port、DB 連線方式）用 `cat >> "$R/rules-a.md"` 附加在後面。之後每份任務書只放這一行：

```
規則：開工前 Read `<rules-a.md 的絕對路徑>`，照做。回報方式：<SendMessage 給 PM（<PM 的名字>）｜寫進 `.athena/tmp/<線>-progress.md`，全部做完最後建 `.athena/tmp/<線>-DONE`（單向線）>。
```

遠端線讀不到本機的檔：開線時把 `rules-a.md`（驗證線是 `rules-verify.md`）一起 `hc file write` 到遠端 cwd 的 `.athena/tmp/`，路徑寫遠端的。規則檔改了要重新 `cp`，進行中的線照舊版做。

`rules-a.md` 的第 9 條叫工作線讀任務書「第 9 條」列的原則檔。那是每份任務書不同的內容：任務書寫「第 9 條：開工前 Read <檔>」，沒有就不寫。

## 範本 1：計畫（金額、schema、migration、權限、對外 API）

```
# 任務：<單號> <一句話主旨>——先列計畫，確認後才實作

## 背景
- 使用者原話：「<原話>」
- 需求來源：<單據或規格，給讀取方式>
- 已合併的相關 PR：<清單>；以最新主幹重查行號。
- 相關單與交界：<哪張單做什麼，避免重複實作>

## 計畫檔 <cwd>/.athena/tmp/<單號>-plan.md 要包含
1. 現況：檔案:行號、現行行為。
2. 做法與替代方案比較；跨前後端時另寫契約檔 <單號>-contract.md。
3. 測試清單與驗證方式（區塊 C；有驗證矩陣檔時照它填）。
4. 風險：既有資料、下游、升級舊資料。
5. 要使用者決定的點：每點附選項與建議。

寫完計畫就停下，回報摘要並寫「等待確認」。
規則：開工前 Read `<rules-a.md 的絕對路徑>`，照做。回報方式：<SendMessage 給 PM（<PM 的名字>）｜寫進 `.athena/tmp/<線>-progress.md`，全部做完最後建 `.athena/tmp/<線>-DONE`（單向線）>。
```

## 範本 2：實作（計畫確認後）

```
# 任務：<單號> 計畫已確認（<日期>），開始實作

計畫檔：<絕對路徑>
使用者決定：
1. <決定>

接著：
- 依區塊 C 寫測試<；有驗證矩陣檔時寫：照 <路徑> 跑驗證矩陣>；依區塊 D 處理主幹與 CI。
- 開 PR：叫用 `mattpocock-skills:pr`，用繁體中文。<本檔授權 push 時才寫這行>
- 不合併；回報 PR 網址與 head SHA。
規則：開工前 Read `<rules-a.md 的絕對路徑>`，照做。回報方式：<SendMessage 給 PM（<PM 的名字>）｜寫進 `.athena/tmp/<線>-progress.md`，全部做完最後建 `.athena/tmp/<線>-DONE`（單向線）>。
```

## 範本 3：Code review／re-review

能在遠端機器跑就開單向線（見 `app.md`「單向線」），省本機用量。

```
# 任務：對 <repo>#<PR>（<單號>）執行 <code review | 只針對修改的 re-review>

叫用 `athena:code-review`。
發布：<使用者已同意 CR 結果直接發到 PR 時寫「只發 comment，不 approve」；還沒同意時寫「不發布，結果只寫進報告檔」>。
<re-review 才填> 範圍：上一輪 CR（<comment 連結>，head <sha>）之後的 commit；合入主幹的 merge commit 只確認衝突解法。comment 標題註明 re-review。

背景：<單號、決策、計畫檔與契約檔路徑>
請特別看：<3～6 點>

判定規則：只列有實跑證據的 finding；只靠讀碼推出的問題列在「未確認」，不列 Major。
完成後寫 `.athena/tmp/<線>-report.md`：`## 結論` 寫審查模式、各嚴重度的發現數、SP、comment 連結；後面才是發現清單（嚴重度、檔案:行號、實跑證據）。
規則：開工前 Read `<rules-a.md 的絕對路徑>`，照做。回報方式：<SendMessage 給 PM（<PM 的名字>）｜寫進 `.athena/tmp/<線>-progress.md`，全部做完最後建 `.athena/tmp/<線>-DONE`（單向線）>。
```

## 範本 4：CR 修正

開一條**新的線**來修，只帶這份任務檔、PR 連結與 CR 意見。交回原本的長 session，每一輪都要重讀它整段歷史。

```
# 任務：修正 <repo>#<PR>（<單號>）的 CR 意見

CR：<comment 連結>。
1. 把每條意見寫成可以 grep 的模式，附指令；列出 repo 裡所有命中的位置，每處標「一起修／語意不同不修（附理由）／範圍外列後續」。
2. 照清單修：屬實就修，先寫會紅的測試；不採納的寫理由。
<使用者對個別意見的決定>
3. 依區塊 D 先合入最新主幹。
不合併；回報每條的處理、同類寫法清單與新的 head SHA。
規則：開工前 Read `<rules-a.md 的絕對路徑>`，照做。回報方式：<SendMessage 給 PM（<PM 的名字>）｜寫進 `.athena/tmp/<線>-progress.md`，全部做完最後建 `.athena/tmp/<線>-DONE`（單向線）>。
```

工作線把同類寫法清單寫在報告裡，驗證線會照 `rules-verify.md` 第 4 條用自己的 pattern 再找一次。

## 範本 5：唯讀調查

```
# 任務：<問題>——唯讀調查，寫報告，不改程式

要回答：<問題清單>
做法：<重現方式、查哪些來源>
產出：`.athena/tmp/<名稱>-report.md`，含結論、證據（檔案:行號、實跑輸出）、建議與預估工時。
不開單、不留言、不改程式。
規則：開工前 Read `<rules-a.md 的絕對路徑>`，照做。回報方式：<SendMessage 給 PM（<PM 的名字>）｜寫進 `.athena/tmp/<線>-progress.md`，全部做完最後建 `.athena/tmp/<線>-DONE`（單向線）>。
```

## 範本 6：驗證（fresh-context 驗證線）

驗證線自己讀工作線的報告與任務書，PM 不讀實證表、不抄主張，只給路徑。

```
# 任務：驗證 <線> 的成果（head <sha>）

工作線任務書：<絕對路徑>
工作線報告：<絕對路徑>
工作線 worktree（不碰）：<絕對路徑>
要 commit 或合併：<是｜否>
<PM 另外要驗的主張，寫成「工作線聲稱 X」；沒有就刪這行>

規則：開工前 Read `<rules-verify.md 的絕對路徑>`，照做。回報：<SendMessage 給 PM（<PM 的名字>），要短：判定總結與 verify 檔的絕對路徑｜進度寫 `.athena/tmp/<線>-progress.md`，全部做完最後建 `.athena/tmp/<線>-DONE`（單向線）>。
```

---

## 區塊 C：測試

- 修 bug：先寫會紅的測試或重現腳本，再修。
- 模組全套跑一次，和主幹基線比對失敗清單，PR 獨有的失敗要是 0。
- 專案有自己的測試規範或驗證矩陣時照專案的，任務書寫它的路徑。

## 區塊 D：主幹與 CI

- 開 PR 前與要合併前，都用一般 merge 合入最新主幹。
- CI 出現和本單無關的大量「新增失敗」時，先合入主幹再判斷。
