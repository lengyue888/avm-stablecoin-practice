# InvoiceRail

**CoP-gated B2B stablecoin payments with automated reconciliation.**

付款前核验收款方身份（Confirmation of Payee），支付后自动复式记账与对账。
Built for the [Aevum Builder Challenge #1](https://dorahacks.io/hackathon/qday/detail) — QDay Aevum Testnet.

> Status: in development · deadline 2026-12-11 08:00 UTC

---

## Why

B2B 稳定币收款缺的不是"能付钱"，而是三件事：

1. **付之前能确认收款方是谁** —— 名称与地址绑定，差异高亮
2. **付完账是平的** —— 复式记账，试算平衡
3. **对得上账** —— 链上事件 / 账本 / 清算三方比对，差异可定位

## Architecture

```
Web (Thymeleaf)
      │
Spring Boot  ── invoice / payee / payment / ledger / settlement / recon / risk / audit
      │
PostgreSQL   ── 发票 / 支付 / 账本 / 事件 / 对账
      │
Aevum Testnet (44005)
   ├─ PayeeRegistry.sol   地址 -> 权威名称
   ├─ InvoiceRouter.sol   开票 / 全额支付 / 分账
   └─ tUSD8 (ERC-20, 6 decimals)
```

## Contracts

| Contract | Address |
|---|---|
| PayeeRegistry | _TBD_ |
| InvoiceRouter | _TBD_ |
| tUSD8 (official) | `0x456569838f1d43009A91ebA4263147Afd7233483` |

## Run

```bash
# 1. 合约测试
cd contracts && forge test -vv

# 2. 部署
export PRIVATE_KEY=0x...
forge script script/Deploy.s.sol:Deploy \
  --rpc-url https://rpc-test.qday.info --broadcast

# 3. 后端
docker compose up
```

## Design notes

- **非托管**：资金不经过合约，付款方直接转给商户与平台，降低攻击面。
- **全额支付**：金额必须等于 `amountDue`，杜绝部分付款歧义。
- **手续费取整**：`fee = floor(amount × bps / 10000)`，余数归商户，保证 `fee + merchantAmount == amount`。
- **事件幂等**：`UNIQUE(tx_hash, log_index)`。
- **签名抽象**：`SignerProvider` 接口，演示实现为本地钱包；生产应替换为 KMS / MPC / HSM。

## License

MIT

# avm-stablecoin-practice
Cop-gated B2B stablecoin payments with automated reconciliation.
Status: in development (Aevum Builder Challenge #1, deadline 2026-12-11)

