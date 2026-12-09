# 90-Second Demo Video · English Script

> 目标：用英文录一遍，让国际评委直接听懂。
> 结构不变，只把旁白换成英文，**每句都控制在 10 个词以内**。

---

## 一、录制前检查

| # | 检查项 |
|---|---|
| 1 | 停后端 → `rm -rf backend/.data` → 重新启动（干净状态） |
| 2 | 浏览器 **无痕窗口**，缩放 **125%** |
| 3 | 关闭所有通知（微信、邮件、系统更新） |
| 4 | 1920×1080 录制 |
| 5 | 先把脚本打印出来，或放在**另一块屏幕**上 |
| 6 | 麦克风测试：离嘴 20cm，别对着键盘 |
| 7 | **先完整彩排 3 遍**，尤其第 4 句和第 8 句 |

> 你只剩 4 个 tUSD8，彩排时**不要点支付**，只走开票和核验。

---

## 二、分镜表

### 0:00 – 0:06 ｜ 痛点

| 项 | 内容 |
|---|---|
| **画面** | 黑底白字，逐行出现 |
| **屏幕文字** | `One wrong character.`<br>`The money is gone.` |
| **English VO** | On-chain, one wrong character. And the money is gone. There is no undo. |
| **中文意思** | 链上错一个字符，钱就没了，没有撤回 |

---

### 0:06 – 0:16 ｜ 一句话方案

| 项 | 内容 |
|---|---|
| **画面** | 架构图 |
| **屏幕文字** | `InvoiceRail`<br>`invoice → verify → pay → book → reconcile` |
| **English VO** | InvoiceRail. Invoice, verify, pay, book, reconcile. One flow. |
| **中文意思** | 开票、核验、支付、记账、对账，一条链路 |

---

### 0:16 – 0:26 ｜ 开票上链

| 项 | 内容 |
|---|---|
| **操作** | 点 **Open on-chain** |
| **屏幕文字** | `invoice opened on-chain` |
| **English VO** | The merchant opens an invoice. It is written on-chain. |
| **中文意思** | 商户开一张发票，同时写进链上 |

---

### 0:26 – 0:44 ｜ CoP：一字之差（**高光 1**）

| 项 | 内容 |
|---|---|
| **操作** | 点 **Verify**，输入 `深证前海供应链有限公司`（故意错字） |
| **屏幕文字** | 放大：`PARTIAL · 0.917` |
| **English VO** | The payer types one wrong character. The system catches it. Confidence: zero point nine one seven. It asks for manual review. |
| **中文意思** | 付款方打错一个字，系统抓出来，置信度 0.917，建议人工确认 |

> 这四句是整段最长的，**一句一句录**，然后拼起来。

---

### 0:44 – 0:52 ｜ CoP：完全匹配

| 项 | 内容 |
|---|---|
| **操作** | 再点 **Verify**，输入 `深圳前海供应链有限公司` |
| **屏幕文字** | `EXACT · 1.0` |
| **English VO** | Correct the name. Exact match. |
| **中文意思** | 改成正确名称，完全匹配 |

---

### 0:52 – 1:06 ｜ 支付与分账

| 项 | 内容 |
|---|---|
| **操作** | 点 **Pay** |
| **屏幕文字** | `fee 0.005 · merchant 0.995` |
| **English VO** | Pay one tUSD8. The fee is split at payment time. Funds never touch the contract. |
| **中文意思** | 支付 1 个 tUSD8，手续费实时分账，资金不经过合约 |

---

### 1:06 – 1:16 ｜ 复式账本

| 项 | 内容 |
|---|---|
| **画面** | 切到 `/api/v1/ledger/trial-balance` 或分录界面 |
| **屏幕文字** | `debit 1 = credit 1`<br>`balanced: true` |
| **English VO** | Double-entry books. Debits equal credits. The trial balance is clean. |
| **中文意思** | 复式记账，借贷相等，试算平衡 |

---

### 1:16 – 1:34 ｜ 对账抓差异（**高光 2**）

| 项 | 内容 |
|---|---|
| **操作 1** | 点 **Run reconciliation** → 差异 0 |
| **操作 2** | 点 **Break one ledger entry** |
| **操作 3** | 再点 **Run reconciliation** → 差异 1 |
| **屏幕文字** | `MISSING_IN_LEDGER` |
| **English VO** | Reconciliation: zero differences. Now I delete one ledger entry. The chain still has the payment. Run it again. Caught. Missing in ledger. |
| **中文意思** | 对账零差异。现在删掉一笔账本记录，链上还在。再跑一次，抓到了：账本缺失 |

> 六个短句配三个动作，**每句之间的停顿正好用来点鼠标**。

---

### 1:34 – 1:45 ｜ 收尾

| 项 | 内容 |
|---|---|
| **画面** | `forge test` 结果 → GitHub 仓库 |
| **屏幕文字** | `22 tests passing · open source · MIT` |
| **English VO** | Twenty-two contract tests. Real on-chain transactions. Open source, MIT. |
| **中文意思** | 22 个合约测试，链上真实交易，开源 MIT |

---

## 三、发音提示

| 词 | 怎么念 |
|---|---|
| **InvoiceRail** | IN-voice-rail |
| **reconcile** | REK-un-sile |
| **reconciliation** | rek-un-sil-ee-AY-shun |
| **tUSD8** | T-U-S-D-eight（逐字母读，别连读） |
| **ledger** | LEJ-er |
| **debit** | DEB-it |
| **payee** | pay-EE |
| **0.917** | zero point nine one seven |

**念不准没关系，念慢就行。** 评委听的是内容，不是口音。

---

## 四、语速与时间

- 全部旁白约 **110 个词**
- 按 120–130 词/分钟，念完约 **50 秒**
- 剩下 **40 秒**留给停顿和鼠标操作
- **每句之间停 0.5 秒**，剪辑时更好对齐

---

## 五、最关键的一条：**一句一句录**

不要一口气录完 90 秒。做法：

1. 录屏（全程不说话）
2. 单独录旁白，**每一句录 3 遍**，选最好的一条
3. 剪辑时把句子拼到对应画面

**好处**：念错一句只重录那一句，不用从头再来。

设备：Mac 自带的 QuickTime（`文件 → 新建音频录制`）就够。

---

## 六、剪辑要求

1. **必须加英文字幕**——评委可能在静音环境看
2. 三个词加放大圈注：`0.917`、`balanced`、`MISSING_IN_LEDGER`
3. 硬切，不要花哨转场
4. 总长 **85–95 秒**
5. 导出 1080p MP4，上传 B 站或 YouTube，设为**不公开链接**

---

## 七、60 秒精简版

删掉这两段：

- `0:44 – 0:52` CoP 完全匹配
- `1:06 – 1:16` 复式账本

其余不动。

---

## 八、如果某句实在念不顺

**直接删掉那句，让画面说话。**

比如第 4 段太长的四句，可以简化成：

> The payer types one wrong character. The system catches it.

后面的置信度让屏幕上的 `0.917` 自己解释。

**旁白是辅助，不是必须。** 画面清楚比英文流利重要得多。
