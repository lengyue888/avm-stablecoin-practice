# 90 秒 Demo 视频 · 分镜脚本

> 目标：让评委在 90 秒内相信三件事——**这人在解决真问题、系统能跑、他想清楚了边界**。
> 形式：屏幕录制 + 中文旁白 + 英文字幕（或 AI 英文配音）。

---

## 一、录制前检查（不做完不要开录）

| # | 检查项 | 说明 |
|---|---|---|
| 1 | 停掉后端，`rm -rf backend/.data`，重启 | 状态必须干净，列表为空 |
| 2 | `anvil` 在跑 | 否则支付会失败 |
| 3 | `bash backend/run-local.sh` 已启动 | 浏览器能打开 `localhost:8080` |
| 4 | 浏览器开**无痕窗口** | 没有书签栏、没有插件图标、没有历史记录 |
| 5 | 浏览器缩放 **125%** | 1080p 录制下文字才看得清 |
| 6 | 关闭所有通知 | 微信、邮件、系统更新弹窗 |
| 7 | 分辨率 1920×1080 | 不要录 4K，剪辑和上传都更费时 |
| 8 | 麦克风测试 | 环境噪音、键盘声 |
| 9 | 鼠标速度调慢 | 录屏里快鼠标会让人头晕 |
| 10 | 先完整彩排 3 遍 | 手顺了再录，别边想边点 |

**建议：录制时不要说话，事后单独配音。** 现场解说容易磕巴，而且改不了。

---

## 二、分镜表

### 0:00 – 0:06 ｜ 痛点

| 项 | 内容 |
|---|---|
| **画面** | 全屏黑底，白色大字逐行出现 |
| **屏幕文字** | `Send to the wrong address.`<br>`The money is gone.` |
| **旁白（中文）** | 链上付错人，钱就没了。没有拒付，没有撤回。 |
| **英文字幕** | On-chain, a wrong address means the money is gone. No chargeback. No undo. |
| **备注** | 不要放任何 logo 或片头动画，前 3 秒决定评委是否继续看 |

---

### 0:06 – 0:16 ｜ 一句话方案

| 项 | 内容 |
|---|---|
| **画面** | README 里的架构图（或简化版：浏览器 → 后端 → 链） |
| **屏幕文字** | `InvoiceRail`<br>`invoice → verify → pay → book → reconcile` |
| **旁白** | InvoiceRail。开票、核验、支付、记账、对账，一条链路。 |
| **英文字幕** | InvoiceRail. Invoice, verify, pay, book, reconcile — one flow. |
| **备注** | 架构图停留至少 4 秒，让评委看清三层 |

---

### 0:16 – 0:26 ｜ 开票上链

| 项 | 内容 |
|---|---|
| **画面** | 浏览器 `localhost:8080` |
| **操作** | 鼠标移到「开票并上链」按钮，停顿 0.5 秒，点击 |
| **屏幕文字** | 浮层：`invoice opened on-chain` |
| **旁白** | 商户开一张发票，同时写进链上。 |
| **英文字幕** | The merchant opens an invoice — written on-chain in the same call. |
| **备注** | 点击后等列表刷出来再继续，别抢 |

---

### 0:26 – 0:44 ｜ CoP：一字之差（**第一个高光**）

| 项 | 内容 |
|---|---|
| **画面** | 发票列表 → 点「核验」 |
| **操作** | 弹窗里输入 `深证前海供应链有限公司`（**故意用错字**），确认 |
| **屏幕文字** | 放大结果区：`PARTIAL · 0.917` |
| **旁白** | 付款方把「深圳」打成了「深证」。系统核验出差异，置信度 0.917，建议人工确认。 |
| **英文字幕** | The payer types one wrong character. CoP flags it: 0.917 confidence, manual review advised. |
| **备注** | **这一段的停留时间要给足**，让评委看清「注册名称 / 输入名称 / 匹配结果」三行对比 |

---

### 0:44 – 0:52 ｜ CoP：完全匹配

| 项 | 内容 |
|---|---|
| **画面** | 再点「核验」 |
| **操作** | 输入 `深圳前海供应链有限公司`，确认 |
| **屏幕文字** | `EXACT · 1.0` |
| **旁白** | 改成正确名称，完全匹配。 |
| **英文字幕** | Correct it, and it matches exactly. |
| **备注** | 对比效果靠前后两屏，别剪掉 |

---

### 0:52 – 1:06 ｜ 支付与分账

| 项 | 内容 |
|---|---|
| **画面** | 点「支付」 |
| **操作** | 等 toast 出现 |
| **屏幕文字** | `fee 0.63 · merchant 124.38` |
| **旁白** | 支付 125 个稳定币。手续费在支付时实时分账，资金不经过合约。 |
| **英文字幕** | Pay 125 tUSD8. The fee is split at payment time. Funds never touch the contract. |
| **备注** | 如果时间紧，这段可以压到 10 秒 |

---

### 1:06 – 1:16 ｜ 复式账本

| 项 | 内容 |
|---|---|
| **画面** | 切到 `/api/v1/ledger/trial-balance`，或界面上展示分录 |
| **屏幕文字** | `debit 125 = credit 125`<br>`balanced: true` |
| **旁白** | 复式记账，借贷相等。试算平衡，一分不差。 |
| **英文字幕** | Double-entry books. Debits equal credits. Trial balance: balanced. |
| **备注** | 这是「技术质量」分的来源，别跳过 |

---

### 1:16 – 1:34 ｜ 对账抓住差异（**第二个高光**）

| 项 | 内容 |
|---|---|
| **画面** | 滚动到「对账」区块 |
| **操作 1** | 点「跑对账」→ 显示 `差异 0` |
| **操作 2** | 点「制造一条差异」→ 提示已删除 |
| **操作 3** | 再点「跑对账」→ 显示 `差异 1`，列表里 `MISSING_IN_LEDGER` |
| **旁白** | 对账全部匹配。现在删掉一笔账本记录——链上还在。再对账，系统把它揪出来了。 |
| **英文字幕** | Reconciliation: zero differences. Now delete a ledger entry — the chain still has it. Reconcile again: caught. |
| **备注** | **全片最重要的一段**。三个动作之间各停 1 秒，让结果被看清 |

---

### 1:34 – 1:45 ｜ 收尾

| 项 | 内容 |
|---|---|
| **画面** | 终端 `forge test` 的结果 → GitHub 仓库首页 |
| **屏幕文字** | `22 tests passing · open source · MIT` |
| **旁白** | 22 个合约测试全部通过，链上有真实交易。开源，MIT。 |
| **英文字幕** | 22 contract tests passing. Real on-chain transactions. Open source, MIT. |
| **备注** | 结尾不要放「谢谢观看」，直接停在仓库页面 |

---

## 三、完整英文旁白稿（AI 配音用）

> On-chain, a wrong address means the money is gone. No chargeback. No undo.
>
> InvoiceRail. Invoice, verify, pay, book, reconcile — one flow.
>
> The merchant opens an invoice — written on-chain in the same call.
>
> The payer types one wrong character. CoP flags it: 0.917 confidence, manual review advised.
>
> Correct it, and it matches exactly.
>
> Pay 125 tUSD8. The fee is split at payment time. Funds never touch the contract.
>
> Double-entry books. Debits equal credits. Trial balance: balanced.
>
> Reconciliation: zero differences. Now delete a ledger entry — the chain still has it. Reconcile again: caught.
>
> 22 contract tests passing. Real on-chain transactions. Open source, MIT.

**语速**：约 145 词，按正常语速念完约 75 秒，留 15 秒给停顿，正好 90 秒。

---

## 四、剪辑要求

1. **加英文字幕**，不要只靠配音。评委可能在静音环境看。
2. **关键结果加放大圈注**：`0.917`、`balanced: true`、`MISSING_IN_LEDGER` 三个词。
3. **每段之间不要花哨转场**，硬切即可。
4. **总长控制在 85–95 秒**，超过 2 分钟评委大概率拖进度条。
5. **导出 1080p MP4**，上传到 B 站或 YouTube，设为「不公开链接」。

---

## 五、五个容易翻车的点

| 翻车点 | 预防 |
|---|---|
| 录到一半支付失败 | 提前彩排，确认 anvil 没断 |
| 页面还是上次的旧数据 | 开录前 `rm -rf backend/.data` 并重启 |
| 鼠标乱晃、点错按钮 | 鼠标速度调慢，点击前停 0.5 秒 |
| 旁白念错、改不了 | 画面和声音分开录 |
| 字幕比声音快/慢 | 剪辑时逐句对齐，不要整段套 |

---

## 六、60 秒精简版（如果要求更短）

删掉这两段：

- `0:44 – 0:52` CoP 完全匹配（保留出错的就行）
- `1:06 – 1:16` 复式账本（改用一句旁白带过）

其余不动，总长约 65 秒。
