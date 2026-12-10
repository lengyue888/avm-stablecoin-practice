# InvoiceRail

**可核验收款方、可自动对账的 B2B 稳定币支付系统。**
为 [Aevum Builder Challenge #1](https://dorahacks.io/hackathon/qday/detail) 而作，运行在 QDay Aevum 测试网。

> 一条链路：链上开票 → 收款方核验（Confirmation of Payee）→ 全额支付并实时分账 → 复式记账 → 三方对账抓差异。

---

## 链上部署

已部署并验证于 **QDay Aevum 测试网**（chainId 44005）。

| 合约 | 地址 |
|---|---|
| `PayeeRegistry` | `0xa6202A1D69eA1A4B1fB8862DF32D7250057fB468` |
| `InvoiceRouter` | `0x9Ee469fACF7dED1760c6Ba779E20f493E97EE1aA` |
| `tUSD8`（官方测试稳定币，ERC-20，6 位小数） | `0x456569838f1d43009A91ebA4263147Afd7233483` |

真实交易示例：

| 动作 | 交易哈希 |
|---|---|
| `registerPayee` | `0x7e9dee5ed6b2627f02c23e261528dcf5661512a71a18a686da1c823f9e977b4e` |
| `openInvoice` | `0x23a230ac5fe3621e5d1c057c84826461b6cdaf011f1817a52bb51101f9d31029` |
| `pay`（支付 1 tUSD8，实时分账） | `0x3ce518b04d8a6460c4861ac2b8e8c731a3d92678760e975090bf1ca8d58baf4b` |

在 <https://explorer-test.qday.info> 可查询任意一笔。

---

## 1. 要解决的问题

稳定币转账又快又便宜，但 B2B 场景真正卡住的不是速度，是另外三件事：

**① 付错人不可逆。**
收款方名称或地址错一个字符，钱就没了。银行卡有拒付和户名核验，链上转账两样都没有。

**② 账不平。**
大多数支付 Demo 停在「交易成功」。财务需要的是复式记账、试算平衡和审计留痕——否则这笔钱在账上无处安放。

**③ 对账靠手工。**
把链上转账、发票、手续费、结算单对上，现在是用 Excel 做的。错误往往几周后才偶然被发现。

InvoiceRail 把这三件事当作产品本身，而不是事后补丁。

---

## 2. 它做了什么

```
商户开票 ──► 付款方核验收款方 ──► 支付 tUSD8
（上链）      （Confirmation of Payee）      │
                                            ▼
        对账 ◄── 清算 / 试算平衡 ◄── 复式账本
```

四条保证：

| 保证 | 靠什么实现 |
|---|---|
| 收款方是它自称的那个人 | 链上名称注册表 + 链下模糊匹配与置信度 |
| 一张发票只能付一次 | 合约状态机 + 全额校验 |
| 账永远是平的 | 复式记账，每笔交易借贷相等 |
| 差异是被找出来的，不是猜的 | 三方对账 + 分类差异码 |

---

## 3. 架构

```
┌────────────────────────────────────────────────────────────────────┐
│  浏览器 —— 单页控制台（开票 / 核验 / 对账）                          │
└───────────────────────────────┬────────────────────────────────────┘
                                │ HTTP + JSON
┌───────────────────────────────▼────────────────────────────────────┐
│  Spring Boot 3 · Java 17                                           │
│                                                                    │
│  InvoiceController ─┐                                              │
│  PayeeController  ──┼──► ChainClient ──► web3j ──► JSON-RPC        │
│  PaymentController ─┤        │                                     │
│  ReconController  ──┘        │                                     │
│                              │                                     │
│  PaymentService ──► LedgerService ──► H2（本地）/ PostgreSQL（生产） │
│  ReconService   ──►                                                │
└────────────────────────────────────────────────────────────────────┘
                                │
┌───────────────────────────────▼────────────────────────────────────┐
│  QDay Aevum 测试网（chainId 44005）                                 │
│                                                                    │
│   PayeeRegistry.sol     地址 ──► 权威名称                           │
│   InvoiceRouter.sol     开票 / 支付 / 取消，支付时实时分账            │
│   tUSD8（ERC-20，6 位小数）                                          │
└────────────────────────────────────────────────────────────────────┘
```

**合约层**

| 合约 | 职责 | 关键不变量 |
|---|---|---|
| `PayeeRegistry` | 把收款地址和登记名称绑定 | 只有平台 admin 能登记；第三方改不了别人的名字 |
| `InvoiceRouter` | 开票、收款、分账 | 一张发票只能付一次，且必须正好等于 `amountDue` |

---

## 4. 支付流程

```
付款方       后端                  InvoiceRouter          账本（DB）
  │            │                       │                   │
  │ POST pay   │                       │                   │
  ├───────────►│                       │                   │
  │            │ 读发票（必须 OPEN）     │                   │
  │            │ feeBps() ────────────►│                   │
  │            │◄──────────────────────┤                   │
  │            │ pay(id, amount) ─────►│                   │
  │            │                       │ transferFrom(付款方→商户, 99.5%)
  │            │                       │ transferFrom(付款方→平台, 0.5%)
  │            │◄──── PaymentReceived ─┤                   │
  │            │ 等回执                  │                   │
  │            │                       │                   │
  │            ├───────────── 落支付单 + 记账 ─────────────►│
  │            │                Dr ASSET:tUSD8   amount    │
  │            │                Cr MERCHANT:0x..  amount-fee│
  │            │                Cr PLATFORM:FEE   fee       │
  │            │                       │                   │
  │◄───────────┤ txHash、手续费、净额    │                   │
```

### 对账流程

```
POST /recon/run
        │
        ├─ 取所有 CONFIRMED 支付（每条带 txHash）
        ├─ 取所有 PAYMENT 类型的账本交易
        │
        ├─ 有支付、没账本    ──► MISSING_IN_LEDGER
        ├─ 有账本、没支付    ──► MISSING_ON_CHAIN
        ├─ 借方合计 ≠ 支付额 ──► AMOUNT_MISMATCH
        └─ 其余              ──► MATCHED
        │
        └─ 落 recon_report + recon_item，返回差异清单
```

---

## 5. 为什么这样设计

| 决策 | 替代方案 | 理由 |
|---|---|---|
| **非托管**：合约不持有资金 | 资金进合约托管 | 直接消除「运营方会不会卷款跑路」这个问题，同时缩小攻击面。资金在同一笔交易里从付款方直达商户。 |
| **只允许全额支付** | 支持部分付款 | 部分付款状态会让对账和清算的推理复杂到不值得。合约层直接拒绝。 |
| **支付时实时分账** | 清算时统一扣费 | 手续费在链上可验证；结算单退回成纯账务文件，而不是第二次资金流动。 |
| **手续费向下取整，余数归商户** | 四舍五入 | `fee = floor(amount × bps / 10000)`、`merchant = amount − fee` 保证 `fee + merchant == amount` 恒等。换个算法就会产生 1 个最小单位的漂移，对账永远平不了。 |
| **链上是事实源，数据库是投影** | 数据库为准 | 发票状态和支付事实来自合约事件。手工改库造不出钱。 |
| **幂等键用 `(tx_hash, log_index)`** | 只用 tx_hash | 一笔交易可能发多个事件，只有这个组合是安全的唯一键。 |
| **两个签名身份** | 一把私钥走天下 | 开票是商户/admin 动作，付款是付款方动作且需要授权。分开才符合权限模型。 |
| **CoP 分工：链上存事实，链下算相似度** | 链上存一个「已核验」标记 | 注册表证明「名字是什么」；判断「你打的名字像不像」是会变的策略，必须可解释、可调参。放链下才能审计。 |
| **本地 H2，生产 PostgreSQL** | 处处 Postgres | 让评审少装一个东西，同时 SQL 保持显式。 |

---

## 6. 一致性与安全

| 机制 | 位置 | 作用 |
|---|---|---|
| Checks-Effects-Interactions | `InvoiceRouter.pay` | 先写状态再外部调用，代币回调也无法重复扣款 |
| 全额断言 | `InvoiceRouter.pay` | 多付、少付直接 revert |
| 状态机 | `InvoiceRouter` | `Open → Paid` 或 `Open → Cancelled`，不可逆 |
| `(tx_hash, log_index)` 唯一 | `chain_event` | 事件重放是空操作 |
| 复式校验 | `LedgerService` | 每笔凭证借贷相等 |
| 试算平衡 | `GET /ledger/trial-balance` | 一个接口证明账本内部自洽 |
| 分类差异码 | `ReconService` | 差异被归类，不是一堆自由文本 |
| 只追加审计 | `audit_log` | 每笔支付留 txHash、金额、操作者 |
| 金额单位显式 | 全链路 | 全部用最小单位整数（`NUMERIC(38,0)`），绝不用浮点 |

---

## 7. 接口

| 方法 | 路径 | 用途 |
|---|---|---|
| `POST` | `/api/v1/invoices` | 创建发票并在链上开票 |
| `GET` | `/api/v1/invoices` | 发票列表 |
| `GET` | `/api/v1/invoices/{id}` | 发票详情 |
| `POST` | `/api/v1/invoices/{id}/pay` | 支付（签名、广播、等回执、记账） |
| `POST` | `/api/v1/payees` | 在链上登记收款方 |
| `GET` | `/api/v1/payees/{address}` | 读取注册表 |
| `POST` | `/api/v1/payees/verify` | CoP 核验，返回 `EXACT / PARTIAL / NONE` + 置信度 |
| `GET` | `/api/v1/ledger/trial-balance` | 借方合计、贷方合计、是否平衡 |
| `GET` | `/api/v1/ledger/entries` | 分录流水，可按账户过滤 |
| `POST` | `/api/v1/recon/run` | 跑对账，返回分类差异 |
| `GET` | `/api/v1/recon/reports` | 历史对账报告 |
| `GET` | `/api/v1/health` | 服务、数据库、链状态 |

---

## 8. 本地运行

```bash
# 终端 A —— 本地链
anvil

# 终端 B —— 部署合约、发测试币、登记商户
bash scripts/dev-local.sh

# 终端 C —— 启动后端（自动读取 .local/addresses.env 里的合约地址）
bash backend/run-local.sh

# 终端 D —— 端到端冒烟测试
bash scripts/smoke-test.sh
```

打开 <http://localhost:8080> 是控制台。

> 演示之间要复位：停掉后端，`rm -rf backend/.data`，重新启动。

---

## 9. 部署到 Aevum 测试网

```bash
export PRIVATE_KEY=0x...
forge script script/Deploy.s.sol:Deploy \
  --rpc-url https://rpc-test.qday.info --broadcast
```

然后让后端指向部署好的地址：

```bash
export APP_RPC_URL=https://rpc-test.qday.info
export APP_CHAIN_ID=44005
export APP_INVOICE_ROUTER=0x...
export APP_PAYEE_REGISTRY=0x...
export APP_TOKEN=0x456569838f1d43009A91ebA4263147Afd7233483
```

---

## 10. 企业要用这套东西，还缺什么

这是一个能跑的原型，不是生产支付系统。真实运营方必须补齐下面这些，没有一项是可选的。

### 10.1 密钥管理

- 把环境变量里的明文私钥换成 **HSM / KMS / MPC**（例如 Fireblocks、Turnkey，或自建 TSS 集群）。
- 后端绝不能持有裸私钥。抽出 `SignerProvider` 接口，所有签名走它。
- 按角色分密钥：开票、手续费归集、付款签名不能共用一个。
- 在发生第一笔真实交易之前，把密钥轮换和灾难恢复流程定好。

### 10.2 身份与收款方注册表

- 现在注册表是 admin 手填名称。生产环境名称必须来自 **KYB 审核**，证据要留档、要版本化。
- 注册项要绑定到法律实体，而不是一个地址。
- 要支持争议处理：企业换收款地址但身份不变，这段历史必须可审计。

### 10.3 合规

- 付款方和收款方地址的**制裁名单与 AML 筛查**，入网时做一次，每笔交易再做一次。
- 辖区要求时，执行 **Travel Rule** 信息交换。
- 审计记录按法定年限保存（通常 5–7 年），存不可篡改介质。
- 定义「付款后才发现收款方在制裁名单上」的处理流程。

### 10.4 对账运营

- **每日 T+1 自动对账**，出事故时额外触发，而不是靠人点按钮。
- 差异进**异常队列**，有负责人、有 SLA，调整分录要 maker-checker 双人复核。
- 绝不自动改账：调整是新增分录，永远不是编辑原分录。
- 保持三个来源相互独立可观测：链、账本、结算。

### 10.5 清算与资金

- 明确结算模式：全额到商户、手续费另行开票；或像本原型一样支付时净额分账。
- 管理稳定币流动性、赎回窗口和脱锚风险。
- 处理法币出入金、银行合作方，以及手续费的会计处理。

### 10.6 合约运维

- 上主网前做独立审计。
- 管理函数（`setFeeBps`、`setTreasury`、`transferAdmin`）加**多签或时间锁**。
- 准备暂停开关应对事故。
- 写清楚升级或迁移路径。

### 10.7 可靠性

- 带重组处理的事件索引器 + 持久化游标——本原型是同步读回执，还没有跑后台监听。
- 所有写接口加幂等键。
- 告警项：交易卡住、确认延迟、试算不平衡、任何 `MISSING_ON_CHAIN`。
- 账本数据库的备份与时间点恢复。

### 10.8 安全姿态

- 演示接口（`/api/v1/demo/*`）绝不能出现在非本地环境。
- 增加认证与多租户授权。
- 所有写接口加限流与重放保护。
- 把「数据库与链的定期对账」当作内控动作，而不只是一个功能。

---

## 11. 这个原型的局限

- **本地优先**：评审对着 `anvil` 跑。Aevum 测试网部署取决于水龙头是否可用。
- **同步确认**：后端等一次回执，没有后台索引器和重组处理。
- **单租户**：没有用户、角色、接口认证。
- **只支持全额付款**：部分付款、退款、红字冲销不在范围内。
- **默认 H2**：schema 支持 PostgreSQL，但没有接进默认配置。
- **本地环境的收款账户就是部署者**。

---

## 12. 仓库结构

```
contracts/                 Foundry 工程
  src/PayeeRegistry.sol    地址 → 权威名称
  src/InvoiceRouter.sol    开票 / 支付 / 取消，实时分账
  src/mocks/MockTUSD8.sol  本地测试稳定币
  test/                    22 个测试，含 fuzz 不变量
  script/                  Deploy（测试网）与 DeployLocal（anvil）

backend/                   Spring Boot 3 / Java 17
  chain/                   web3j 客户端、手工 ABI 编码
  service/                 CoP 匹配、支付、账本、对账
  api/                     REST 控制器
  resources/db/            H2 schema

scripts/                   dev-local.sh、smoke-test.sh
docs/                      需求分析、设计文档、赛事笔记
```

---

## 13. 许可证

MIT
