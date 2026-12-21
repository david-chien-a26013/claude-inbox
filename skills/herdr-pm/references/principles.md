# 原則索引（pstack principle-*）

PM 寫任務書時選用：任務有明顯對應的情境才挑原則，寫進任務書的「第 9 條」，一條線最多 4 條；不挑也可以。驗證線不讀原則。

- 原則檔是 pstack 的 `principle-<名稱>/SKILL.md`，設了 `disable-model-invocation`，要 Read，不能用 Skill tool。
- 找檔：`find ~/.claude/plugins/marketplaces -path '*/skills/principle-<名稱>/SKILL.md' | head -1`。找不到 pstack 就略過原則。
- 檔內的 Cursor 用語，對照同一個 plugin 的 `docs/harness/claude-code.md`。
- 原則和使用者規則（模式規則、herdr-pm、專案 CLAUDE.md、任務書）衝突時，聽使用者規則，並在任務書寫明。

每條格式：情境 → 規則摘要。

## Core
- **laziness-protocol**：重構、評估 diff 大小、想加抽象層或層層傳參數 → 用能解決問題的最小改動，偏向刪除。同一個決定只放一個地方，其他地方傳結果。
- **foundational-thinking**：寫邏輯前 → 先定資料形狀與核心型別，依主要存取路徑選結構。共用狀態前先問「別的角色同時改會怎樣」。CI、測試、共用型別這類骨架先做。
- **redesign-from-first-principles**：把新需求整合進既有設計 → 不外掛。先讀完受影響的檔，想「一開始就有這個需求會怎麼寫」，改動傳到所有引用處，再分步交付。
- **attack-the-premise**：兩個以上基於同一前提的修法在同一關失敗 → 停止寫下一個修法，把前提寫成一句話，找能推翻它的觀察驗證完再繼續。
- **subtract-before-you-add**：安排新增、重構、重寫的順序 → 先刪再建。不寫規格沒要求的驗證、parser、防呆。
- **minimize-reader-load**：審查或整理難追的程式碼 → 只轉呼叫的 wrapper、單一實作的 adapter 直接 inline；狀態範圍縮到最小。
- **outcome-oriented-execution**：有明確階段的重寫或遷移 → 以最終狀態為準，不寫中間態的暫時相容程式；中間可以壞，但事先宣告範圍、可回復，結束時完整驗證。
- **experience-first**：產品、UX、功能範圍的取捨 → 實作方便和使用體驗衝突時選體驗。只提建議，由使用者決定。
- **exhaust-the-design-space**：沒有前例的互動或架構決策 → 先做 2–3 個方案並排比較再決定；要不要做多個原型先出題問使用者。
- **build-the-lever**：非小事的工作 → 寫工具（codemod、腳本、可重跑的檢查）來做或證明，不手工改。第一個單元手做，再用工具重跑驗證。

## Architecture
- **model-the-domain**：有狀態的邏輯、分支很多、同一種資料形狀的假設散在多個檔 → 用資料結構表達領域（state machine、typed model、registry），取代散落的 if/else。
- **boundary-discipline**：接驗證、錯誤處理、框架 adapter → 只在跨系統邊界驗證並轉成領域型別；內部信任型別。商業邏輯寫成不依賴框架的純函式。
- **type-system-discipline**：設計型別或函式簽章 → 讓編譯器擋掉不可能的狀態；外部資料在邊界 parse 成型別。
- **make-operations-idempotent**：會遇到當機或重試的指令、生命週期步驟 → 讀目前狀態、比對目標、只套用差異；殘留物要能被辨認為過期。
- **migrate-callers-then-delete-legacy-apis**：新的內部 API 上線時還有舊呼叫端 → 同一波遷移所有呼叫端並刪掉舊 API，不留相容層。有外部使用者時不適用。
- **separate-before-serializing-shared-state**：多個並行角色可能寫同一個檔、分支、key → 先給每個角色自己的位置，讀取時才合併。

## Verification
- **prove-it-works**：宣稱完成之前 → 直接檢查真實結果；「編譯過了」、自我回報、快取輸出都不算。
- **fix-root-causes**：除錯 → 先重現，追到做錯決定的第一個地方修；找出所有同樣的錯一起修。
- **sequence-verifiable-units**：多步驟工作與 commit 排序 → 拆成小單元，每個單元跑檢查，綠了才往下；失敗的測試在修正之前。
- **test-behavior-not-implementation**：寫、改、保留測試 → 只驗呼叫端看得到的結果；期望值從需求推，不從被測程式算。
- **explain-the-number**：量測、回報或依據量測數字行動之前 → 先寫下什麼結果會改變決定、雜訊多大；附執行次數、變異範圍與限制因素。

## Delegation
- **guard-the-context-window**：大量輸出、長檔、重複讀取 → 大量內容交給 subagent 或工作線，主對話只留摘要。

## Meta
- **encode-lessons-in-structure**：發現自己第二次寫同一條指示 → 改成 lint、檢查或腳本，不再加文字。

## 刻意不收
- `principle-never-block-on-the-human`：和出題流程衝突。

## 依任務類型的預設組合

| 任務類型 | 要讀的原則 |
|---|---|
| 修 bug | fix-root-causes、prove-it-works、sequence-verifiable-units |
| 第二次修同一個 bug（前一個修法沒過） | 上一列加 attack-the-premise |
| 新功能 | foundational-thinking、redesign-from-first-principles、subtract-before-you-add、prove-it-works |
| 重構 | laziness-protocol、minimize-reader-load、subtract-before-you-add、migrate-callers-then-delete-legacy-apis |
| 批次修改、遷移 | build-the-lever、sequence-verifiable-units、outcome-oriented-execution、make-operations-idempotent |
| 狀態機、資料模型、跨邊界的資料 | model-the-domain、boundary-discipline、type-system-discipline |
| 並行寫入、重試 | make-operations-idempotent、separate-before-serializing-shared-state |
| 寫或改測試 | test-behavior-not-implementation |
| 效能、量測 | explain-the-number、prove-it-works |

跨類型時挑最相關的，總數不超過 4 條。
