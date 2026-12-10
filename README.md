# InvoiceRail

**CoP-gated B2B stablecoin payments with automated reconciliation.**
Built for the [Aevum Builder Challenge #1](https://dorahacks.io/hackathon/qday/detail) on QDay Aevum Testnet.

> **TL;DR** — invoice on-chain → Confirmation of Payee → full payment with fee split → double-entry ledger → reconciliation that catches differences.

---

## Live deployment

Deployed and verified on **QDay Aevum Testnet** (chainId 44005).

| Contract | Address |
|---|---|
| `PayeeRegistry` | `0xa6202A1D69eA1A4B1fB8862DF32D7250057fB468` |
| `InvoiceRouter` | `0x9Ee469fACF7dED1760c6Ba779E20f493E97EE1aA` |
| `tUSD8` (official test stablecoin, ERC-20, 6 decimals) | `0x456569838f1d43009A91ebA4263147Afd7233483` |

Sample on-chain transactions:

| Action | Transaction |
|---|---|
| `registerPayee` | `0x7e9dee5ed6b2627f02c23e261528dcf5661512a71a18a686da1c823f9e977b4e` |
| `openInvoice` | `0x23a230ac5fe3621e5d1c057c84826461b6cdaf011f1817a52bb51101f9d31029` |
| `pay` (1 tUSD8, fee split) | `0x3ce518b04d8a6460c4861ac2b8e8c731a3d92678760e975090bf1ca8d58baf4b` |

Verify any of them at <https://explorer-test.qday.info>.

---

## 1. The problem

Stablecoin payments are cheap and fast, but B2B adoption stalls on three things that
have nothing to do with speed:

**① Paying the wrong recipient is irreversible.**
A single wrong character in the payee's name or address and the money is gone.
Card rails have chargebacks and name checks; on-chain transfers have neither.

**② The books do not balance.**
Most payment demos stop at "the transaction succeeded". Finance teams need double-entry
bookkeeping, a trial balance, and an audit trail — otherwise the money is unaccounted for.

**③ Reconciliation is manual.**
Matching on-chain transfers to invoices, fees and settlement statements is done in
spreadsheets. Errors are found weeks later, by accident.

InvoiceRail treats these three as the product, not as afterthoughts.

---

## 2. What it does

One end-to-end flow:

```
merchant creates invoice ──► payer verifies payee ──► payer pays tUSD8
        (on-chain)              (Confirmation of Payee)        │
                                                                ▼
        reconciliation ◄── settlement / trial balance ◄── double-entry ledger
```

Four guarantees:

| Guarantee | Mechanism |
|---|---|
| The payee is who you think it is | On-chain name registry + off-chain fuzzy matching with a confidence score |
| An invoice can only be paid once | Contract state machine + full-amount check |
| The books always balance | Double-entry ledger, every transaction debits = credits |
| Discrepancies are found, not guessed | Three-way reconciliation with typed difference codes |

---

## 3. Architecture

```
┌────────────────────────────────────────────────────────────────────┐
│  Browser — single-page console (invoice / CoP / reconciliation)     │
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
│  PaymentService ──► LedgerService ──► H2 (local) / PostgreSQL      │
│  ReconService   ──►                                                │
└────────────────────────────────────────────────────────────────────┘
                                │
┌───────────────────────────────▼────────────────────────────────────┐
│  QDay Aevum Testnet (chainId 44005)                                │
│                                                                    │
│   PayeeRegistry.sol     address ──► authoritative name             │
│   InvoiceRouter.sol     open / pay / cancel, fee split on payment  │
│   tUSD8 (ERC-20, 6 decimals)                                       │
└────────────────────────────────────────────────────────────────────┘
```

**Contract layer**

| Contract | Responsibility | Key invariant |
|---|---|---|
| `PayeeRegistry` | Binds a payout address to a registry name | Only the platform admin can register; names are immutable to third parties |
| `InvoiceRouter` | Opens invoices, accepts payment, splits fee | An invoice can be paid exactly once, for exactly `amountDue` |

---

## 4. Payment flow

```
Payer        Backend              InvoiceRouter        Ledger (DB)
  │            │                       │                   │
  │ POST pay   │                       │                   │
  ├───────────►│                       │                   │
  │            │ read invoice (OPEN)   │                   │
  │            │ feeBps() ────────────►│                   │
  │            │◄──────────────────────┤                   │
  │            │ pay(id, amount) ─────►│                   │
  │            │                       │ transferFrom(payer→merchant, 99.5%)
  │            │                       │ transferFrom(payer→treasury, 0.5%)
  │            │◄──── PaymentReceived ─┤                   │
  │            │ wait for receipt      │                   │
  │            │                       │                   │
  │            ├─────────────── post payment + ledger ────►│
  │            │                Dr ASSET:tUSD8   amount    │
  │            │                Cr MERCHANT:0x..  amount-fee│
  │            │                Cr PLATFORM:FEE   fee       │
  │            │                       │                   │
  │◄───────────┤ txHash, fee, net      │                   │
```

### Reconciliation flow

```
POST /recon/run
        │
        ├─ load CONFIRMED payments (each carries a txHash)
        ├─ load ledger transactions of type PAYMENT
        │
        ├─ payment without ledger txn  ──► MISSING_IN_LEDGER
        ├─ ledger txn without payment  ──► MISSING_ON_CHAIN
        ├─ debit total ≠ payment amount ─► AMOUNT_MISMATCH
        └─ otherwise                    ──► MATCHED
        │
        └─ persist recon_report + recon_item, return the diff list
```

---

## 5. Why it is designed this way

| Decision | Alternative | Why |
|---|---|---|
| **Non-custodial**: contracts never hold funds | Escrow inside the contract | Removes the "can the operator run away with the money" question entirely, and shrinks the attack surface. Funds move payer → merchant in the same transaction. |
| **Full payment only** | Partial payments | Ambiguous partial states make reconciliation and settlement reasoning much harder than they are worth. Failed/partial payments are rejected at the contract level. |
| **Fee split at payment time** | Deduct fees at settlement | Makes the fee auditable on-chain, and keeps the settlement statement a pure accounting document rather than a second money movement. |
| **Fee rounds down, remainder to merchant** | Round to nearest | `fee = floor(amount × bps / 10000)` and `merchant = amount − fee` guarantees `fee + merchant == amount` exactly. Any other order of operations produces a 1-unit drift that permanently breaks reconciliation. |
| **Chain is the source of truth, DB is a projection** | DB as primary | Invoice status and payment facts are derived from contract events. A manual DB edit cannot create money. |
| **Idempotency on `(tx_hash, log_index)`** | Dedupe by tx hash | One transaction can emit several events; the pair is the only safe unique key. |
| **Two signing identities** | One key for everything | Opening an invoice is a merchant/admin action; paying is a payer action that needs an allowance. Separating them keeps the permission model honest. |
| **CoP split: chain stores facts, off-chain scores similarity** | Store a "verified" flag on-chain | The registry proves *what the name is*; deciding *how close a typed name is* is a policy that changes over time and must be explainable. Keeping it off-chain keeps it auditable and tunable. |
| **H2 locally, PostgreSQL in production** | One DB everywhere | Removes an entire install step for reviewers while keeping the SQL explicit. |

---

## 6. Consistency and safety

| Mechanism | Where | Effect |
|---|---|---|
| Checks-Effects-Interactions | `InvoiceRouter.pay` | State is written before external calls, so a re-entrant token cannot pay twice |
| Full-amount assertion | `InvoiceRouter.pay` | Overpay / underpay revert |
| Status machine | `InvoiceRouter` | `Open → Paid` or `Open → Cancelled`, never back |
| Unique `(tx_hash, log_index)` | `chain_event` | Replaying an event is a no-op |
| Double-entry check | `LedgerService` | Every posting has equal debits and credits |
| Trial balance | `GET /ledger/trial-balance` | One call proves the books are internally consistent |
| Typed diff codes | `ReconService` | Discrepancies are classified, not dumped as free text |
| Append-only audit log | `audit_log` | Every payment records tx hash, amount and actor |
| Explicit amount units | everywhere | Amounts are integer minor units (`NUMERIC(38,0)`), never floating point |

---

## 7. API

| Method | Path | Purpose |
|---|---|---|
| `POST` | `/api/v1/invoices` | Create an invoice and open it on-chain |
| `GET` | `/api/v1/invoices` | List invoices |
| `GET` | `/api/v1/invoices/{id}` | Invoice detail |
| `POST` | `/api/v1/invoices/{id}/pay` | Pay an invoice (signs, broadcasts, waits, books) |
| `POST` | `/api/v1/payees` | Register a payee on-chain |
| `GET` | `/api/v1/payees/{address}` | Read the registry entry |
| `POST` | `/api/v1/payees/verify` | Confirmation of Payee: returns `EXACT / PARTIAL / NONE` + confidence |
| `GET` | `/api/v1/ledger/trial-balance` | Debit total, credit total, balanced flag |
| `GET` | `/api/v1/ledger/entries` | Ledger entries, optionally by account |
| `POST` | `/api/v1/recon/run` | Run reconciliation, return typed differences |
| `GET` | `/api/v1/recon/reports` | Recent reconciliation reports |
| `GET` | `/api/v1/health` | Service, database and chain status |

---

## 8. Run it locally

```bash
# terminal A — local chain
anvil

# terminal B — deploy contracts, mint test tokens, register a merchant
bash scripts/dev-local.sh

# terminal C — backend (loads contract addresses from .local/addresses.env)
bash backend/run-local.sh

# terminal D — end-to-end smoke test
bash scripts/smoke-test.sh
```

Open <http://localhost:8080> for the console.

> Reset state between demos: stop the backend, `rm -rf backend/.data`, restart.

---

## 9. Deploy to Aevum Testnet

```bash
export PRIVATE_KEY=0x...
forge script script/Deploy.s.sol:Deploy \
  --rpc-url https://rpc-test.qday.info --broadcast
```

Then point the backend at the deployed addresses:

```bash
export APP_RPC_URL=https://rpc-test.qday.info
export APP_CHAIN_ID=44005
export APP_INVOICE_ROUTER=0x...
export APP_PAYEE_REGISTRY=0x...
export APP_TOKEN=0x456569838f1d43009A91ebA4263147Afd7233483
```

---

## 10. What an enterprise has to add before using this

This repository is a working prototype, not a production payment system. A real operator
would need to close the following gaps — none of them are optional.

### 10.1 Key management

- Replace the environment-variable signer with **HSM / KMS / MPC** (e.g. Fireblocks, Turnkey, or an in-house TSS cluster).
- The backend should never hold a raw private key. Implement the `SignerProvider` seam and route every signature through it.
- Separate keys by role: invoice issuance, fee treasury, and payer signing must not share a key.
- Define key rotation and disaster recovery before the first real transaction.

### 10.2 Identity and the payee registry

- Today the registry is `admin`-only with a free-text name. In production the name must come from **KYB verification**, with evidence stored and versioned.
- Bind the registry entry to a legal entity, not just an address.
- Support disputes: an entity may need to change its payout address without changing identity, and that history must be auditable.

### 10.3 Compliance

- **Sanctions and AML screening** on payer and payee addresses, at onboarding and per transaction.
- **Travel Rule** data exchange where the jurisdiction requires it.
- Retain audit records for the statutory period (commonly 5–7 years), with immutable storage.
- Define what happens when a sanctioned address is discovered *after* payment.

### 10.4 Reconciliation operations

- Run reconciliation **daily (T+1)** and on every incident, not on demand.
- Route differences into an **exception queue** with owner, SLA and maker-checker approval before any adjusting entry.
- Never auto-correct: adjustments are new postings, never edits.
- Keep the three sources independently observable: chain, ledger, settlement.

### 10.5 Settlement and treasury

- Decide the settlement model: gross to merchant with fee invoiced separately, or net at payment time (what this prototype does).
- Manage stablecoin liquidity, redemption windows, and depeg risk.
- Handle on/off-ramp and banking partners, plus the accounting treatment of fees.

### 10.6 Smart contract operations

- Independent audit before mainnet.
- **Multisig or timelock** on admin functions (`setFeeBps`, `setTreasury`, `transferAdmin`).
- A pause switch for incident response.
- A documented upgrade or migration path.

### 10.7 Reliability

- An event indexer with reorg handling and a persistent cursor — this prototype reads receipts synchronously and does not yet run a listener.
- Idempotency keys on every write endpoint.
- Alerting on: stuck transactions, confirmation latency, unbalanced trial balance, any `MISSING_ON_CHAIN`.
- Backups and point-in-time recovery for the ledger database.

### 10.8 Security posture

- Never expose the demo endpoints (`/api/v1/demo/*`) outside local development.
- Add authentication and per-tenant authorization.
- Rate limiting and replay protection on all state-changing endpoints.
- Regular reconciliation between the database and the chain as a control, not just a feature.

---

## 11. Limitations of this prototype

- **Local-first**: reviewers run it against `anvil`. Aevum Testnet deployment depends on faucet availability.
- **Synchronous confirmation**: the backend waits for one receipt; there is no background indexer or reorg handling yet.
- **Single tenant**: no user accounts, roles, or API authentication.
- **Full payment only**: partial payments, refunds and credit notes are out of scope.
- **H2 by default**: PostgreSQL is supported by the schema but not wired into the default profile.
- **Fee rate is read from chain but the treasury is the deployer** in the local setup.

---

## 12. Repository layout

```
contracts/                 Foundry project
  src/PayeeRegistry.sol    address → authoritative name
  src/InvoiceRouter.sol    open / pay / cancel, fee split
  src/mocks/MockTUSD8.sol  local test stablecoin
  test/                    22 tests, including fuzz invariants
  script/                  Deploy (testnet) and DeployLocal (anvil)

backend/                   Spring Boot 3 / Java 17
  chain/                   web3j client, manual ABI encoding
  service/                 CoP matcher, payment, ledger, reconciliation
  api/                     REST controllers
  resources/db/            H2 schema

scripts/                   dev-local.sh, smoke-test.sh
docs/                      requirements, design, hackathon notes
```

---

## 13. License

MIT
