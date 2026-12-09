# Demo Video · English Script (screen-by-screen)

> 一屏一句台词，鼠标指到哪就说到哪。开头有问候，结尾有致谢。
> 目标时长 **110–120 秒**；末尾附 90 秒精简版。

---

## 录制策略（先看这段）

你打算「边移动鼠标边讲，顺了再交易」，这个思路对。执行建议：

1. **先不动鼠标**，把整段台词念 3 遍，念顺为止
2. 再**只移动鼠标、不点击**，边移边说一遍
3. 最后**带着交易完整走一遍**
4. 正式录：先录屏，**同时**开口讲；讲错了不要停，继续往下，剪辑时再补

**唯一原则：宁可讲慢，不要讲快。** 评委听不懂可以看字幕，但听不清就跳过了。

---

## 完整台词（按屏幕顺序）

### ① 开场 · 停在页面顶部

**画面**：InvoiceRail 首页，鼠标停在标题附近
**时长**：0:00 – 0:12

> Hi, my name is ______. ‖ This is InvoiceRail. ‖
> It's a B2B stablecoin payment system, with two things most demos skip: ‖
> payee verification before payment, ‖ and reconciliation after.

**中文**：你好，我是 ___。这是 InvoiceRail，一个 B2B 稳定币支付系统。它做了两件大多数 demo 会跳过的事：付款前的收款方核验，和付款后的对账。

> 不想说名字就把 "my name is ___" 删掉，直接 "Hi. This is InvoiceRail."

---

### ② 问题 · 鼠标停留在 Create invoice 区域

**画面**：鼠标移到 "Create invoice" 卡片
**时长**：0:12 – 0:26

> On-chain payments are final. ‖
> One wrong character in the payee's name, ‖ and the money is gone. ‖
> There is no undo.

**中文**：链上支付是终局的。收款方名字错一个字符，钱就没了。没有撤回。

---

### ③ 它做什么 · 鼠标在三块区域之间轻扫

**画面**：鼠标从 Create invoice → Invoices → Reconciliation 缓慢划过
**时长**：0:26 – 0:34

> So InvoiceRail does one flow: ‖
> invoice, verify, pay, book, reconcile.

**中文**：所以 InvoiceRail 做一条链路：开票、核验、支付、记账、对账。

---

### ④ 开票 · 鼠标指向 "Open on-chain"

**画面**：鼠标移到按钮
**时长**：0:34 – 0:46

> The merchant creates an invoice. ‖
> It's written on-chain, in the same call.

**操作**：点击 **Open on-chain**，等列表刷新

> 点完之后停 2 秒，让评委看清发票出现。

**中文**：商户创建发票，同一次调用里就写进链上。

---

### ⑤ 核验 · 鼠标指向第一行的 "Verify"

**画面**：鼠标移到 Verify 按钮
**时长**：0:46 – 1:02

> Before paying, the payer enters the payee name. ‖
> Here, I type it with one wrong character.

**操作**：点击 **Verify**，输入 `深证前海供应链有限公司`，确认

> 停 1 秒，让结果区出现。

> The system catches it. ‖
> Match: partial. ‖ Confidence: zero point nine one seven. ‖
> It asks for manual review.

**中文**：付款前，付款方输入收款方名称。这里我故意打错一个字符。系统抓出来了：部分匹配，置信度 0.917，建议人工确认。

---

### ⑥ 正确名称 · 再点一次 Verify

**画面**：鼠标移到 Verify
**时长**：1:02 – 1:10

> With the correct name, ‖ it's an exact match.

**操作**：点击 **Verify**，输入 `深圳前海供应链有限公司`

**中文**：用正确名称，完全匹配。

---

### ⑦ 支付 · 鼠标指向 "Pay"

**画面**：鼠标移到第一行的 Pay 按钮
**时长**：1:10 – 1:24

> Now I pay one tUSD8. ‖
> The fee is split at payment time. ‖
> The funds never touch our contract.

**操作**：点击 **Pay**，等 toast 出现

> 停 2 秒，让评委看到 fee 和 merchant 的数字。

**中文**：现在支付 1 个 tUSD8。手续费在支付时实时分账。资金从不经过我们的合约。

---

### ⑧ 账本（可选，深水区）

**画面**：切到预先开好的标签页 `/api/v1/ledger/trial-balance`
**时长**：1:24 – 1:34

> Every payment becomes a double-entry posting. ‖
> Debits equal credits. ‖ The trial balance is clean.

**中文**：每笔支付都会生成复式分录，借贷相等，试算平衡。

> 如果觉得切标签页打断节奏，**整段删掉**，不影响主线。

---

### ⑨ 对账 · 鼠标回到 Reconciliation

**画面**：滚回 Reconciliation 区块
**时长**：1:34 – 2:00

> After payment, reconciliation compares two things: ‖
> what happened on-chain, ‖ and what the ledger recorded.

**操作**：点击 **Run reconciliation**

> Zero differences.

**操作**：点击 **Break one ledger entry**

> Now I delete one ledger entry. ‖
> The on-chain payment still exists.

**操作**：再点 **Run reconciliation**

> Run it again. ‖ Caught. ‖
> Missing in ledger.

**中文**：付款后做对账，比对链上发生了什么、账本记了什么。零差异。现在我删掉一笔账本记录，链上的支付还在。再跑一次——抓到了：账本缺失。

> 这一段是**全片最重要**的部分，三个动作之间各停 1 秒。

---

### ⑩ 收尾

**画面**：停在对账结果，或切到 GitHub 仓库
**时长**：2:00 – 2:12

> Twenty-two contract tests. ‖
> Real transactions on Aevum testnet. ‖
> Open source, MIT. ‖
> Thank you.

**中文**：22 个合约测试，Aevum 测试网上的真实交易，开源，MIT。谢谢。

---

## 停顿记号说明

`‖` 表示**停半秒**。这是给非母语者的呼吸点，也让剪辑好对齐。

**不要一口气念完一整段。** 每个 `‖` 都是一个换气点。

---

## 90 秒精简版

删掉这两块：

| 删哪 | 省下 |
|---|---|
| ② 问题（0:12–0:26） | 14 秒 |
| ⑧ 账本（1:24–1:34） | 10 秒 |

删完后 ② 直接并进 ③：

> This is InvoiceRail. One flow: invoice, verify, pay, book, reconcile.

---

## 发音提示

| 词 | 怎么念 |
|---|---|
| reconcile | REK-un-sile |
| reconciliation | rek-un-sil-ee-AY-shun |
| ledger | LEJ-er |
| payee | pay-EE |
| trial balance | TRY-al BAL-ance |
| tUSD8 | T-U-S-D-eight（逐字母） |
| 0.917 | zero point nine one seven |

---

## 三个最容易翻车的点

| 问题 | 预防 |
|---|---|
| 念太快，评委跟不上 | 每句之间停半秒，宁可慢 |
| 鼠标乱晃 | 每个动作前先停 0.3 秒，再移动 |
| 卡壳后重录整段 | 卡了就继续，剪辑时补一句，别停 |

---

## 一句话

**英文不流利不会扣分，讲不清楚才会。**

你的画面上有 `PARTIAL 0.917`、`MISSING_IN_LEDGER` 这些词，**它们自己会说话**。你要做的只是把它们指出来。
