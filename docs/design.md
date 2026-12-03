# Aevum Builder Challenge #1 — 模块与接口设计

> 项目代号：**InvoiceRail** —— 可核验、可对账的 B2B 稳定币收款与自动清算
> 赛事：Aevum Builder Challenge #1（QDay / PQA Labs）
> 提交截止：**2026-12-11 08:00 UTC = 北京时间 16:00**

---

## 1. 赛事事实（已核实）

| 项 | 值 |
|---|---|
| 报名 + 提交 | **DoraHacks**：`https://dorahacks.io/hackathon/qday/detail` |
| 官网信息页 | `https://qday.io/builder-challenge`（赛制、评分、faucet、starter kit、Discord） |
| 报名时间 | 2026-11-16 06:00 UTC 起，现已开放 |
| 构建期 | 2026-11-16 – 2026-12-11 |
| 提交截止 | **2026-12-11 08:00 UTC**（北京 16:00） |
| 评审 | 12-12 – 12-14 |
| Demo Day | **2026-12-15 06:00 UTC**（北京 14:00），前 5 名现场 3–5 分钟演示 |
| 奖金 | $1,500 USDT：$800 / $500 / $200 |
| 参赛形态 | 个人 或 2–4 人队 |
| 网络 | QDay Aevum Testnet，chainId **44005**（0xABE5），EVM 兼容 |
| RPC | `https://rpc-test.qday.info`（WS：`wss://rpc-test.qday.info`） |
| 浏览器 | `https://explorer-test.qday.info` |
| Gas 币 | tQDAY（18 位小数），faucet 每 24h 领 5 个 |
| 测试稳定币 | tUSD8，ERC-20，**6 位小数**，`0x456569838f1d43009A91ebA4263147Afd7233483` |
| Faucet | `https://faucet.qday.info/en`（Discord 认证成员可在 #faucet 用 `/faucet`） |
| Starter Kit | Google Drive（官网按钮）；打不开就去 Discord 要 |

### 评分表（100 分）

| 维度 | 分值 | 你的得分点 |
|---|---|---|
| 用户体验与表达 | 15 | 一个能看懂的页面 + 一条命令跑起来 |
| Demo 清晰、结构化 | 10 | 90 秒视频 + 5 分钟 Demo Day 脚本 |
| 文档 | 10 | README + ARCHITECTURE.md + 对账报告样例 |
| 创新与原创 | 20 | CoP 核验 + 自动对账（几乎没人做） |
| 技术质量与平台集成 | 15 | 复式记账、幂等、状态机、多链适配 |
| 真实世界效用 | 15 | B2B 发票收款是真实业务 |
| **安全、信任与控制** | **15** | **限额、黑名单、重复支付检测、审计日志** |

> 关键判断：**「安全、信任与控制」占 15 分，加上「技术质量」15 分，共 30 分，全部落在你的风控 + 清算履历上。** 这两块是评委最难看懂、也最容易给高分的部分，因为大部分参赛者根本没有生产经验。

---

## 2. 报名与提交路径（结论）

**报名只能去 DoraHacks，官网不能报名。**

```
找比赛信息  → qday.io/builder-challenge     （评分表、faucet、starter kit、Discord）
报名 + 提交 → dorahacks.io/hackathon/qday/detail
```

具体操作：

1. DoraHacks 账号登录（邮箱或钱包均可），找到 **Aevum Builder Challenge #1**，点报名/加入。
2. 建 GitHub 公开仓库（**MIT 或 Apache-2.0**），先推一个空骨架，把链接占位填上。
3. 开发期把成果持续推到仓库。
4. 截止前在 DoraHacks 同页提交：仓库链接、demo 视频、项目文档、可运行的部署方式（Docker 镜像或线上 demo）。
5. 12-15 若进前 5，**必须真人出席**视频会议（官方明确：预录视频不能替代）。

**两个坑：**

- DoraHacks 的提交字段以页面实际为准，别等到 12-10 才去看，提前截图。
- Starter Kit 在 Google Drive，国内可能打不开；Discord（`https://discord.gg/bYPhjmrSfK`）里通常有备份。

---

## 3. 选题定位

### 一句话

> 商户开一张链上发票，付款方先核验收款方身份（Confirmation of Payee），再付 tUSD8；系统实时记账、自动对账、异常拦截。

### 赛道填哪个

| 选项 | 建议 |
|---|---|
| **Invoice Payments** | ✅ 主选。真实世界效用最好讲 |
| Confirmation of Payee | 作为核心功能写进 README 和视频，不单独占赛道 |

理由：Invoice Payments 让评委 10 秒理解业务；CoP 让你的方案在同题里显得专业，且天然命中「安全、信任与控制」15 分。

### 为什么这个题能赢

1. **同质化低**：大部分人做「一键支付」页面，你交的是「发票 → 核验 → 支付 → 记账 → 对账」的闭环。
2. **评委看得懂**：支付、清算、对账是支付行业通用语言。
3. **你的履历直接变成分数**：复式记账、幂等、限额、黑名单，这些你做过，别人只在文章里见过。
4. **单干可交付**：全是后端，UI 只用一页表格。

---

## 4. 系统架构

```
┌──────────────────────────────────────────────────────┐
│  Web（Thymeleaf 静态页 / 一页表格）                     │
│  创建发票 · 核验收款方 · 支付 · 对账看板                 │
├──────────────────────────────────────────────────────┤
│  Spring Boot 3 / Java 21  —  API 层                    │
│                                                       │
│  invoice     发票与收款请求                             │
│  payee       CoP 收款方核验（链上注册表 + 模糊匹配）       │
│  payment     支付编排 + 状态机                          │
│  chain       web3j 网关 / 事件监听 / 交易发送            │
│  ledger      复式记账 + 试算平衡                        │
│  settlement  清算批次 / 手续费 / 净额                    │
│  recon       三方对账（链上 / 账本 / 结算）               │
│  risk        限额 / 黑名单 / 重复支付 / 频率             │
│  audit       审计日志                                   │
├──────────────────────────────────────────────────────┤
│  PostgreSQL  发票 / 支付 / 账本 / 事件 / 对账报告         │
│  Redis（可选）幂等键、分布式锁                            │
├──────────────────────────────────────────────────────┤
│  QDay Aevum Testnet (44005)                            │
│   PayeeRegistry.sol   收款方名称注册与解析                │
│   InvoiceRouter.sol   开票 / 支付 / 取消 + 事件           │
│   tUSD8 (ERC-20, 6 decimals)                           │
└──────────────────────────────────────────────────────┘
```

### 技术选型

| 层 | 选型 | 理由 |
|---|---|---|
| 合约 | Solidity 0.8.24 + Foundry | Foundry 一条命令部署，测试快 |
| 后端 | Spring Boot 3 + Java 21 | 你的主场，能判断 AI 写得对不对 |
| 链交互 | **web3j** | 你 2022 年就用它，恢复最快 |
| 存储 | PostgreSQL | 事务 + 复式记账的天然载体 |
| 前端 | Thymeleaf 单页 / 原生 fetch | 不做 SPA，省 2 天 |
| 打包 | Docker Compose | 评委要「一条命令跑起来」 |

> Aevum 是标准 EVM JSON-RPC，web3j 直接可用。若发现 EIP-1559 不兼容，退回 legacy gas price（`RawTransactionManager` + `GasProvider`），这是最省时的排错路径。

---

## 5. 智能合约设计

### 5.1 PayeeRegistry.sol — 收款方注册表

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

contract PayeeRegistry {
    struct Payee {
        string  name;
        address payout;
        bool    active;
    }

    address public admin;
    mapping(address => Payee) public payees;   // key = 收款地址

    event PayeeRegistered(address indexed payout, string name);
    event PayeeUpdated(address indexed payout, string name);
    event PayeeDeactivated(address indexed payout);

    modifier onlyAdmin() { require(msg.sender == admin, "not admin"); _; }

    constructor() { admin = msg.sender; }

    function register(address payout, string calldata name) external onlyAdmin;
    function update(address payout, string calldata name) external onlyAdmin;
    function deactivate(address payout) external onlyAdmin;
    function resolve(address payout) external view returns (string memory name, bool active);
}
```

**CoP 核验逻辑分两层：**

- **链上**：给出「注册名称」这个权威事实。
- **链下**：把付款方输入的名称与注册名称做归一化匹配 —— 去空格、全半角、大小写、繁简、可选拼音首字母，输出 `EXACT / PARTIAL / NONE` 与置信度。

> 这一层是「创新 20 分」的来源：链上只存事实，判断逻辑在链下可解释、可审计。

### 5.2 InvoiceRouter.sol — 开票与支付

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IERC20 {
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function balanceOf(address who) external view returns (uint256);
}

contract InvoiceRouter {
    enum Status { None, Open, Paid, Cancelled }

    struct Invoice {
        address merchant;
        uint256 amountDue;   // tUSD8 最小单位（6 位小数）
        uint256 paid;
        Status  status;
    }

    IERC20  public immutable token;      // tUSD8
    address public admin;

    mapping(bytes32 => Invoice) public invoices;

    event InvoiceOpened(bytes32 indexed invoiceId, address indexed merchant, uint256 amountDue);
    event PaymentReceived(
        bytes32 indexed invoiceId,
        address indexed payer,
        address indexed merchant,
        uint256 amount,
        uint256 totalPaid
    );
    event InvoiceCancelled(bytes32 indexed invoiceId);

    function openInvoice(bytes32 invoiceId, address merchant, uint256 amountDue) external;
    function pay(bytes32 invoiceId, uint256 amount) external;
    function cancelInvoice(bytes32 invoiceId) external;
    function getInvoice(bytes32 invoiceId) external view returns (Invoice memory);
}
```

**三条硬约束（写进 README，是加分项）：**

1. `openInvoice` 只允许商户本人或 admin 调用；同一 `invoiceId` 不可重复开票。
2. `pay` 只接受**全额**，且 `status == Open`；超付/部分付直接 revert。
3. 资金**不经过合约托管**：`transferFrom(payer → merchant)` 直转，合约只做状态与事件。降低被攻击面，也降低评委对「跑路」的担忧。

> 托管式（escrow）能多讲一个「清算」故事，但会引入资金安全质疑。单干 8 天，选非托管更稳。

### 5.3 部署脚本

```bash
forge create src/PayeeRegistry.sol:PayeeRegistry \
  --rpc-url https://rpc-test.qday.info --private-key $PK

forge create src/InvoiceRouter.sol:InvoiceRouter \
  --rpc-url https://rpc-test.qday.info --private-key $PK \
  --constructor-args 0x456569838f1d43009A91ebA4263147Afd7233483
```

---

## 6. 数据模型（PostgreSQL）

```sql
-- 发票
CREATE TABLE invoice (
  id            UUID PRIMARY KEY,
  invoice_no    VARCHAR(32) NOT NULL UNIQUE,
  merchant_id   UUID NOT NULL,
  payer_addr    VARCHAR(42),
  amount_due    NUMERIC(38,0) NOT NULL,   -- tUSD8 最小单位，禁止浮点
  currency      CHAR(6) NOT NULL DEFAULT 'tUSD8',
  status        VARCHAR(16) NOT NULL,     -- DRAFT/OPEN/PAID/CANCELLED/EXPIRED
  chain_invoice_id BYTES32 NOT NULL UNIQUE,
  open_tx_hash  VARCHAR(66),
  due_at        TIMESTAMPTZ,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 支付意图（一笔发票可能多次尝试）
CREATE TABLE payment_intent (
  id            UUID PRIMARY KEY,
  invoice_id    UUID NOT NULL REFERENCES invoice(id),
  payer_addr    VARCHAR(42) NOT NULL,
  amount        NUMERIC(38,0) NOT NULL,
  status        VARCHAR(16) NOT NULL,     -- CREATED/SUBMITTED/CONFIRMED/FAILED/EXPIRED
  nonce         BIGINT,
  tx_hash       VARCHAR(66),
  submitted_at  TIMESTAMPTZ,
  confirmed_at  TIMESTAMPTZ
);

-- 链上事件（幂等核心）
CREATE TABLE chain_event (
  id            BIGSERIAL PRIMARY KEY,
  tx_hash       VARCHAR(66) NOT NULL,
  log_index     INT NOT NULL,
  block_number  BIGINT NOT NULL,
  event_name    VARCHAR(32) NOT NULL,
  invoice_id    UUID,
  payload       JSONB NOT NULL,
  processed_at  TIMESTAMPTZ,
  UNIQUE (tx_hash, log_index)             -- 重复插入直接冲突，天然幂等
);

-- 复式记账：交易头 + 分录
CREATE TABLE ledger_txn (
  id            UUID PRIMARY KEY,
  txn_type      VARCHAR(24) NOT NULL,     -- PAYMENT/FEE/REFUND/SETTLEMENT
  ref_type      VARCHAR(24) NOT NULL,     -- INVOICE/PAYMENT/BATCH
  ref_id        UUID NOT NULL,
  status        VARCHAR(16) NOT NULL,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE ledger_entry (
  id            BIGSERIAL PRIMARY KEY,
  txn_id        UUID NOT NULL REFERENCES ledger_txn(id),
  account       VARCHAR(64) NOT NULL,     -- e.g. MERCHANT:xxx, PLATFORM:FEE, ASSET:tUSD8
  direction     CHAR(1) NOT NULL,         -- D / C
  amount        NUMERIC(38,0) NOT NULL CHECK (amount > 0),
  asset         CHAR(6) NOT NULL DEFAULT 'tUSD8',
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 结算批次
CREATE TABLE settlement_batch (
  id            UUID PRIMARY KEY,
  merchant_id   UUID NOT NULL,
  period_start  TIMESTAMPTZ NOT NULL,
  period_end    TIMESTAMPTZ NOT NULL,
  gross_amount  NUMERIC(38,0) NOT NULL,
  fee_amount    NUMERIC(38,0) NOT NULL,
  net_amount    NUMERIC(38,0) NOT NULL,
  status        VARCHAR(16) NOT NULL,     -- DRAFT/CONFIRMED
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 对账报告
CREATE TABLE recon_report (
  id            UUID PRIMARY KEY,
  from_block    BIGINT NOT NULL,
  to_block      BIGINT NOT NULL,
  matched       INT NOT NULL,
  unmatched     INT NOT NULL,
  missing_chain INT NOT NULL,
  missing_ledger INT NOT NULL,
  detail        JSONB NOT NULL,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 审计
CREATE TABLE audit_log (
  id            BIGSERIAL PRIMARY KEY,
  actor         VARCHAR(64) NOT NULL,
  action        VARCHAR(48) NOT NULL,
  target_type   VARCHAR(32),
  target_id     VARCHAR(64),
  before_state  JSONB,
  after_state   JSONB,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);
```

**建表三条铁律（写进 README）：**

1. 金额一律 `NUMERIC(38,0)` 存最小单位，**禁止 float/double**。
2. `chain_event(tx_hash, log_index)` 唯一索引 = 幂等基石。
3. `ledger_entry` 每笔 `ledger_txn` 的借贷合计必须相等，由校验任务每日跑。

---

## 7. REST API 设计

统一前缀 `/api/v1`，返回 `{code, message, data}`。

### 7.1 发票

| 方法 | 路径 | 用途 |
|---|---|---|
| POST | `/invoices` | 创建发票（同时上链 `openInvoice`） |
| GET | `/invoices/{id}` | 查发票详情 |
| GET | `/invoices?merchantId=&status=` | 列表 |
| POST | `/invoices/{id}/cancel` | 取消 |

```json
// POST /api/v1/invoices
{
  "merchantId": "m_1001",
  "amountDue": "125000000",      // 125.000000 tUSD8
  "currency": "tUSD8",
  "dueAt": "2026-12-20T00:00:00Z",
  "memo": "INV-2026-0012 服务器采购"
}
```

```json
// 201
{
  "code": 0,
  "data": {
    "invoiceId": "9f1c...",
    "invoiceNo": "INV-2026-0012",
    "amountDue": "125000000",
    "status": "OPEN",
    "chainInvoiceId": "0x8a3f...",
    "openTxHash": "0x71be...",
    "payUrl": "/pay/9f1c..."
  }
}
```

### 7.2 收款方核验（CoP）

| 方法 | 路径 | 用途 |
|---|---|---|
| POST | `/payees` | 注册收款方（写链上注册表） |
| GET | `/payees/{address}` | 查注册信息 |
| POST | `/payees/verify` | 核验名称与地址是否匹配 |

```json
// POST /api/v1/payees/verify
{ "address": "0xMerchant...", "expectedName": "深证前海供应链有限公司" }
```

```json
{
  "code": 0,
  "data": {
    "registeredName": "深圳前海供应链有限公司",
    "match": "PARTIAL",          // EXACT | PARTIAL | NONE
    "confidence": 0.93,
    "diff": ["深证 → 深圳"],
    "advice": "名称存在 1 处差异，建议人工确认后再付款",
    "onChainVerified": true
  }
}
```

### 7.3 支付

| 方法 | 路径 | 用途 |
|---|---|---|
| POST | `/payments` | 创建支付意图（先过风控） |
| POST | `/payments/{id}/submit` | 发起链上交易，返回 txHash |
| GET | `/payments/{id}` | 查状态 |
| POST | `/payments/{id}/mock-confirm` | **仅演示用**：手工推进状态机 |

```json
// POST /api/v1/payments
{ "invoiceId": "9f1c...", "payer": "0xPayer..." }
```

```json
// 风控拦截时 200 + 业务码，便于 UI 展示
{
  "code": 40031,
  "message": "RISK_REJECTED",
  "data": {
    "rule": "SINGLE_PAYMENT_LIMIT",
    "limit": "100000000",
    "requested": "125000000",
    "action": "REQUIRE_APPROVAL"
  }
}
```

### 7.4 账本

| 方法 | 路径 | 用途 |
|---|---|---|
| GET | `/ledger/entries?account=` | 账户分录 |
| GET | `/ledger/trial-balance` | 试算平衡（借贷合计 + 是否平衡） |

### 7.5 清算

| 方法 | 路径 | 用途 |
|---|---|---|
| POST | `/settlements/run` | 生成某商户某周期的结算批次 |
| GET | `/settlements/{batchId}` | 查批次 |
| GET | `/settlements?merchantId=` | 批次列表 |

```json
// POST /api/v1/settlements/run
{ "merchantId": "m_1001", "periodStart": "2026-12-01T00:00:00Z", "periodEnd": "2026-12-10T00:00:00Z" }
```

```json
{
  "code": 0,
  "data": {
    "batchId": "b_001",
    "grossAmount": "125000000",
    "feeAmount": "625000",      // 0.5%
    "netAmount": "124375000",
    "status": "CONFIRMED"
  }
}
```

### 7.6 对账

| 方法 | 路径 | 用途 |
|---|---|---|
| POST | `/recon/run` | 按区块区间对账 |
| GET | `/recon/reports/{id}` | 报告详情 |

```json
{
  "code": 0,
  "data": {
    "fromBlock": 1024000,
    "toBlock": 1031000,
    "matched": 42,
    "unmatched": 1,
    "missingOnChain": 0,
    "missingInLedger": 1,
    "items": [
      { "txHash": "0xab..", "logIndex": 3, "issue": "LEDGER_ENTRY_MISSING", "amount": "125000000" }
    ]
  }
}
```

### 7.7 风控与审计

| 方法 | 路径 | 用途 |
|---|---|---|
| POST | `/risk/rules` | 新建规则（单笔限额/日累计/黑名单/频率） |
| GET | `/risk/events` | 风控命中记录 |
| GET | `/audit/logs` | 审计日志 |

### 7.8 演示辅助

| 方法 | 路径 | 用途 |
|---|---|---|
| GET | `/health` | 健康检查 + 链高度 |
| POST | `/demo/seed` | **一键造数据**（3 张发票 + 2 笔支付 + 1 笔异常） |
| GET | `/demo/flow` | 返回演示脚本的下一步提示 |

> `/demo/seed` 是 Demo Day 的保险绳：现场网络抖动时，一条命令回到已知状态。

---

## 8. 核心流程

### 8.1 开票 + 支付 + 记账

```
商户   → POST /invoices
后端   → InvoiceRouter.openInvoice(chainInvoiceId, merchant, amountDue)
链     → InvoiceOpened(invoiceId, merchant, amountDue)
后端   → 监听器写 chain_event（幂等）
       → invoice.status = OPEN

付款方 → POST /payees/verify {address, expectedName}
后端   → PayeeRegistry.resolve(address) + 链下模糊匹配
       → 返回 EXACT/PARTIAL/NONE

付款方 → POST /payments {invoiceId, payer}
后端   → 风控：限额 / 黑名单 / 重复支付 / 频率
       → 通过则创建 payment_intent(status=CREATED)，返回待签参数

付款方 → POST /payments/{id}/submit
后端   → 钱包签名（演示用后端托管私钥）+ 发送 InvoiceRouter.pay
链     → PaymentReceived(invoiceId, payer, merchant, amount, totalPaid)

后端   → 监听器收到事件（确认数 ≥ N）
       → INSERT chain_event ON CONFLICT DO NOTHING   ← 幂等
       → 开启事务：
            payment_intent.status = CONFIRMED
            ledger_txn(PAYMENT) + 两条分录
              Dr  ASSET:tUSD8            125000000
              Cr  MERCHANT:m_1001        124375000
              Cr  PLATFORM:FEE              625000
            invoice.status = PAID
            audit_log 写一条
```

### 8.2 清算

```
POST /settlements/run
  → 汇总周期内该商户所有 CONFIRMED 支付
  → gross = Σ amount
  → fee   = gross × 0.5%
  → net   = gross - fee
  → 生成 settlement_batch(CONFIRMED)
  → 生成 ledger_txn(SETTLEMENT)：把 MERCHANT 余额结转
```

### 8.3 对账（最能拿分的一段）

```
POST /recon/run {fromBlock, toBlock}
  1. 拉链上 PaymentReceived 事件清单（按 txHash + logIndex）
  2. 拉账本中对应的 ledger_txn / ledger_entry
  3. 拉结算批次
  4. 三方比对：
     - 链上有、账本无      → missingInLedger
     - 账本有、链上无      → missingOnChain（严重）
     - 金额 / 收款方不一致  → unmatched
     - 其余                → matched
  5. 落 recon_report，返回差异明细
```

> 演示时**故意制造一条差异**（比如手工删一条账本分录），再跑对账把它抓出来。这 10 秒比任何 PPT 都有说服力。

---

## 9. 一致性与安全设计（这是你的护城河）

| 机制 | 做法 | 对应评分 |
|---|---|---|
| 事件幂等 | `UNIQUE(tx_hash, log_index)` + `ON CONFLICT DO NOTHING` | 技术质量 |
| 状态机 | `CREATED→SUBMITTED→CONFIRMED→SETTLED`，非法跃迁抛异常 | 技术质量 |
| 金额精度 | 全链路 `NUMERIC(38,0)` 最小单位，禁止浮点 | 技术质量 |
| 复式记账 | 每笔交易借贷相等，日终试算平衡 | 安全/信任 |
| 链上防重复付 | 合约层 `status == Open` + 全额校验 | 安全/信任 |
| 重组处理 | 确认数 N=3 后再入账；从 `last_processed_block` 续跑 | 技术质量 |
| 风控 | 单笔限额、日累计、黑名单、频率、重复支付 | 安全/信任 |
| 审计 | 所有状态变更落 `audit_log`，含前后值 | 安全/信任 |
| 地址核验 | CoP 三层匹配 + 差异高亮 | 创新/安全 |

---

## 10. 工程结构

```
invoicerail/
├─ contracts/                     Foundry
│  ├─ src/PayeeRegistry.sol
│  ├─ src/InvoiceRouter.sol
│  ├─ test/
│  └─ script/Deploy.s.sol
├─ backend/                       Spring Boot 3
│  └─ src/main/java/io/qday/invoicerail/
│     ├─ api/           controller + dto
│     ├─ invoice/
│     ├─ payee/
│     ├─ payment/
│     ├─ chain/         web3j gateway / listener / sender
│     ├─ ledger/
│     ├─ settlement/
│     ├─ recon/
│     ├─ risk/
│     ├─ audit/
│     └─ config/
├─ web/                           Thymeleaf 单页
├─ docker-compose.yml             postgres + backend
├─ seed.sql
└─ README.md / ARCHITECTURE.md
```

---

## 11. 8 天任务拆解

今天 12-02 夜，截止 12-11 16:00（北京）。

| 天 | 日期 | 交付物 | 验收 |
|---|---|---|---|
| D0 | 12-02 夜 | 领 tQDAY/tUSD8，Remix 或 cast 转一笔 tUSD8 | 浏览器能看到交易 |
| D1 | 12-03 | 两个合约 + Foundry 测试 + 部署到 44005 | 合约地址写进 README |
| D2 | 12-04 | 后端骨架 + web3j 连通 + 事件监听落库 | 监听器能打印 `InvoiceOpened` |
| D3 | 12-05 | 发票 CRUD + 支付状态机 | 能开票、能支付、状态流转 |
| D4 | 12-06 | 复式账本 + 试算平衡接口 | `/trial-balance` 返回 balanced=true |
| D5 | 12-07 | 对账 + 风控规则 | 能抓出人为制造的差异 |
| D6 | 12-08 | 单页 UI + Docker Compose + seed | `docker compose up` 一条命令起 |
| D7 | 12-09 | README + 架构图 + 对账报告样例 | 陌生人 30 秒看懂 |
| D8 | 12-10 | 90 秒视频 + 提交 | DoraHacks 提交成功 |
| 缓冲 | 12-11 上午 | 修 + 补 | 16:00 前 |

**砍范围顺序**：前端 → 结算批次 → 拼音匹配 → 重组处理。
**永远不砍**：支付主链路、账本、对账、README、视频。

---

## 12. 提交清单

- [ ] GitHub 公开仓库，LICENSE = MIT
- [ ] README：问题、架构图、3 条命令跑起来、Demo 链接
- [ ] ARCHITECTURE.md：模块图 + 数据流 + 一致性设计
- [ ] 合约地址（浏览器可查）
- [ ] 真实链上交易哈希（至少 5 笔）
- [ ] 对账报告样例（含一条差异）
- [ ] 90 秒 Demo 视频（B 站/YouTube 不公开链接）
- [ ] Docker Compose 一键启动
- [ ] DoraHacks 提交页填完

---

## 13. Demo Day（若进前 5）

5 分钟结构：

| 时间 | 内容 |
|---|---|
| 0:00–0:30 | 一句话：B2B 稳定币收款，核验 + 对账 |
| 0:30–2:00 | 现场跑：开票 → CoP 核验（故意输错一个字）→ 支付 → 账本 |
| 2:00–3:30 | 对账：跑出差异并定位 |
| 3:30–4:30 | 架构 + 一致性设计（幂等、复式、确认数） |
| 4:30–5:00 | 下一步：接 x402 / ERC-4337 agent wallet |

**必答三问**：

1. 钱为什么不经过你的合约？→ 非托管，降低攻击面。
2. 重复支付怎么防？→ 合约状态 + 事件唯一索引两层。
3. 对账抓到差异之后呢？→ 自动生成调整分录，人工复核。

### 语言预案（英语不好怎么办）

官方**没有规定语言**。主办方 PQA Labs 是香港团队，站点有简中/繁中版本，中文大概率能听懂，但默认预期是英文。**开赛前必须在 Discord 问清楚，并截图留证。**

**情形 A：允许中文**

- 演讲用中文，幻灯片全英文术语（Invoice / Payee Verification / Reconciliation / Double-entry Ledger）。
- 优势：讲得清楚，术语不会说错。

**情形 B：必须英文**

- 逐字稿写到纸上，每句 ≤ 12 个词，只练 20 遍，不即兴。
- 屏幕共享占 80% 时间，让 demo 自己说话，解说只做"这是什么"。
- 幻灯片信息密度拉高，评委能读就不需要听懂。
- 语速慢、句子短、不道歉。口音不扣分，含糊才扣分。

**情形 C：不确定**

- 按 B 准备，开场第一句问："May I present in Mandarin, or would you prefer English?" 让评委选，比自己猜安全。
- 备一份中英对照的 Q&A 文档，听不懂问题时直接屏幕共享让对方指。

### 视频部分可以彻底绕开英语

提交的 90 秒 Demo 视频**不是现场**，可以用 AI 英文配音 + 英文字幕，不违反任何规则。
现场只有 Demo Day 那 3–5 分钟需要真人开口。

---

## 14. 风险与退路

| 风险 | 应对 |
|---|---|
| 8 天做不完 | 砍前端，用 CLI + 表格；提交物允许「prototype interface or packaged Docker image」 |
| web3j 与链不兼容 | 退回 legacy gas；实在不行用 cast/viem 写个脚本兜底 |
| 评委看不懂清算 | 视频里用「支付宝商户结算单」类比 |
| 没进前 5 | 仓库照样是求职资产，可改包装打 BNB Hack |

---

## 附：得分对照

| 评分项 | 你交的东西 |
|---|---|
| 15 UX | 一页三栏：开票 / 核验 / 对账 |
| 10 Demo | 90 秒视频 + 5 分钟现场脚本 |
| 10 文档 | README + ARCHITECTURE + 对账样例 |
| 20 创新 | CoP 三层匹配 + 自动对账 |
| 15 技术 | 复式记账、幂等、状态机、确认数 |
| 15 效用 | 真实 B2B 发票场景 |
| 15 安全 | 限额、黑名单、审计、非托管 |
