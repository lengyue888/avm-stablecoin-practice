-- =============================================================================
-- InvoiceRail · V1 初始化
-- PostgreSQL 14+
--
-- 设计约定：
--   1. 金额统一 NUMERIC(38,0)，存最小单位（tUSD8 为 6 位小数），禁止浮点。
--   2. chain_event 以 (tx_hash, log_index) 唯一，作为事件幂等的基石。
--   3. ledger_entry 每笔 txn 必须借贷相等，由应用层 + 日终校验保证。
--   4. 账本、审计、对账报告只追加，不修改。
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 商户
-- -----------------------------------------------------------------------------
CREATE TABLE merchant (
    id             UUID PRIMARY KEY,
    code           VARCHAR(32)  NOT NULL UNIQUE,
    name           VARCHAR(128) NOT NULL,
    payout_address VARCHAR(42)  NOT NULL UNIQUE,
    status         VARCHAR(16)  NOT NULL DEFAULT 'ACTIVE',
    created_at     TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT ck_merchant_addr   CHECK (payout_address ~ '^0x[0-9a-fA-F]{40}$'),
    CONSTRAINT ck_merchant_status CHECK (status IN ('ACTIVE', 'SUSPENDED'))
);

COMMENT ON TABLE merchant IS '商户：收款的 B2B 商家，payout_address 对应链上收款地址';

-- -----------------------------------------------------------------------------
-- 收款方注册表投影（链上 PayeeRegistry 的本地镜像）
-- -----------------------------------------------------------------------------
CREATE TABLE payee (
    address         VARCHAR(42)  PRIMARY KEY,
    registered_name VARCHAR(128) NOT NULL,
    merchant_id     UUID REFERENCES merchant(id),
    active          BOOLEAN      NOT NULL DEFAULT TRUE,
    chain_synced_at TIMESTAMPTZ,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT ck_payee_addr CHECK (address ~ '^0x[0-9a-fA-F]{40}$')
);

COMMENT ON TABLE payee IS '链上 PayeeRegistry 的本地投影，用于 CoP 链下匹配';

-- -----------------------------------------------------------------------------
-- 发票
-- -----------------------------------------------------------------------------
CREATE TABLE invoice (
    id               UUID PRIMARY KEY,
    invoice_no       VARCHAR(32)   NOT NULL UNIQUE,
    merchant_id      UUID          NOT NULL REFERENCES merchant(id),
    payer_address    VARCHAR(42),
    amount_due       NUMERIC(38,0) NOT NULL,
    currency         VARCHAR(8)    NOT NULL DEFAULT 'tUSD8',
    status           VARCHAR(16)   NOT NULL,
    chain_invoice_id VARCHAR(66)   NOT NULL UNIQUE,
    open_tx_hash     VARCHAR(66),
    memo             VARCHAR(256),
    due_at           TIMESTAMPTZ,
    created_at       TIMESTAMPTZ   NOT NULL DEFAULT now(),
    updated_at       TIMESTAMPTZ   NOT NULL DEFAULT now(),
    CONSTRAINT ck_invoice_amount CHECK (amount_due > 0),
    CONSTRAINT ck_invoice_status CHECK (status IN ('DRAFT', 'OPEN', 'PAID', 'CANCELLED', 'EXPIRED')),
    CONSTRAINT ck_invoice_chain_id CHECK (chain_invoice_id ~ '^0x[0-9a-fA-F]{64}$')
);

CREATE INDEX idx_invoice_merchant_status ON invoice (merchant_id, status);
CREATE INDEX idx_invoice_created_at      ON invoice (created_at DESC);

COMMENT ON COLUMN invoice.amount_due IS '最小单位金额，tUSD8 6 位小数：125.000000 => 125000000';

-- -----------------------------------------------------------------------------
-- 支付意图
-- -----------------------------------------------------------------------------
CREATE TABLE payment_intent (
    id              UUID PRIMARY KEY,
    invoice_id      UUID          NOT NULL REFERENCES invoice(id),
    payer_address   VARCHAR(42)   NOT NULL,
    amount          NUMERIC(38,0) NOT NULL,
    fee_amount      NUMERIC(38,0) NOT NULL DEFAULT 0,
    status          VARCHAR(20)   NOT NULL,
    idempotency_key VARCHAR(64),
    nonce           BIGINT,
    tx_hash         VARCHAR(66),
    block_number    BIGINT,
    confirmations   INTEGER       NOT NULL DEFAULT 0,
    revert_reason   VARCHAR(256),
    submitted_at    TIMESTAMPTZ,
    confirmed_at    TIMESTAMPTZ,
    created_at      TIMESTAMPTZ   NOT NULL DEFAULT now(),
    CONSTRAINT ck_pi_amount CHECK (amount > 0),
    CONSTRAINT ck_pi_fee    CHECK (fee_amount >= 0 AND fee_amount < amount),
    CONSTRAINT ck_pi_status CHECK (status IN (
        'CREATED', 'PENDING_APPROVAL', 'SUBMITTED', 'CONFIRMED',
        'SETTLED', 'FAILED', 'TIMEOUT', 'REJECTED', 'REORGED', 'REVERSED'
    ))
);

CREATE INDEX idx_pi_invoice ON payment_intent (invoice_id);
CREATE INDEX idx_pi_status  ON payment_intent (status);
CREATE INDEX idx_pi_tx      ON payment_intent (tx_hash);

-- 同一张发票同时只能存在一个"已提交或已确认"的支付意图
CREATE UNIQUE INDEX uq_pi_active_per_invoice
    ON payment_intent (invoice_id)
    WHERE status IN ('SUBMITTED', 'CONFIRMED');

-- API 幂等键
CREATE UNIQUE INDEX uq_pi_idempotency
    ON payment_intent (idempotency_key)
    WHERE idempotency_key IS NOT NULL;

-- -----------------------------------------------------------------------------
-- 链上事件（唯一事实源）
-- -----------------------------------------------------------------------------
CREATE TABLE chain_event (
    id           BIGSERIAL PRIMARY KEY,
    contract     VARCHAR(42) NOT NULL,
    event_name   VARCHAR(32) NOT NULL,
    tx_hash      VARCHAR(66) NOT NULL,
    log_index    INTEGER     NOT NULL,
    block_number BIGINT      NOT NULL,
    block_hash   VARCHAR(66) NOT NULL,
    invoice_id   UUID,
    payload      JSONB       NOT NULL,
    processed_at TIMESTAMPTZ,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_chain_event UNIQUE (tx_hash, log_index)
);

CREATE INDEX idx_ce_block   ON chain_event (block_number);
CREATE INDEX idx_ce_invoice ON chain_event (invoice_id);

COMMENT ON TABLE chain_event IS '链上事件投影，(tx_hash, log_index) 唯一 => 天然幂等';

-- -----------------------------------------------------------------------------
-- 监听游标
-- -----------------------------------------------------------------------------
CREATE TABLE chain_cursor (
    id         VARCHAR(32) PRIMARY KEY,
    last_block BIGINT      NOT NULL DEFAULT 0,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- -----------------------------------------------------------------------------
-- 复式账本
-- -----------------------------------------------------------------------------
CREATE TABLE ledger_txn (
    id              UUID PRIMARY KEY,
    txn_type        VARCHAR(24) NOT NULL,
    ref_type        VARCHAR(24) NOT NULL,
    ref_id          VARCHAR(64) NOT NULL,
    status          VARCHAR(16) NOT NULL DEFAULT 'POSTED',
    reverses_txn_id UUID REFERENCES ledger_txn(id),
    memo            VARCHAR(256),
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT ck_lt_type CHECK (txn_type IN ('PAYMENT', 'FEE', 'SETTLEMENT', 'REVERSAL', 'ADJUSTMENT')),
    CONSTRAINT ck_lt_status CHECK (status IN ('POSTED', 'REVERSED'))
);

CREATE INDEX idx_lt_ref ON ledger_txn (ref_type, ref_id);

CREATE TABLE ledger_entry (
    id         BIGSERIAL PRIMARY KEY,
    txn_id     UUID          NOT NULL REFERENCES ledger_txn(id),
    account    VARCHAR(64)   NOT NULL,
    direction  CHAR(1)       NOT NULL,
    amount     NUMERIC(38,0) NOT NULL,
    asset      VARCHAR(8)    NOT NULL DEFAULT 'tUSD8',
    created_at TIMESTAMPTZ   NOT NULL DEFAULT now(),
    CONSTRAINT ck_le_dir CHECK (direction IN ('D', 'C')),
    CONSTRAINT ck_le_amt CHECK (amount > 0)
);

CREATE INDEX idx_le_txn     ON ledger_entry (txn_id);
CREATE INDEX idx_le_account ON ledger_entry (account, created_at);

COMMENT ON COLUMN ledger_entry.account IS 'ASSET:tUSD8 / MERCHANT:{id} / PLATFORM:FEE';

-- -----------------------------------------------------------------------------
-- 清算批次
-- -----------------------------------------------------------------------------
CREATE TABLE settlement_batch (
    id            UUID PRIMARY KEY,
    merchant_id   UUID          NOT NULL REFERENCES merchant(id),
    period_start  TIMESTAMPTZ   NOT NULL,
    period_end    TIMESTAMPTZ   NOT NULL,
    gross_amount  NUMERIC(38,0) NOT NULL,
    fee_amount    NUMERIC(38,0) NOT NULL,
    net_amount    NUMERIC(38,0) NOT NULL,
    payment_count INTEGER       NOT NULL,
    status        VARCHAR(16)   NOT NULL,
    created_at    TIMESTAMPTZ   NOT NULL DEFAULT now(),
    CONSTRAINT ck_sb_period CHECK (period_end > period_start),
    -- 数据库层强制恒等，任何代码 bug 都会被拦住
    CONSTRAINT ck_sb_identity CHECK (gross_amount = fee_amount + net_amount),
    CONSTRAINT ck_sb_status CHECK (status IN ('DRAFT', 'CONFIRMED')),
    CONSTRAINT uq_sb_period UNIQUE (merchant_id, period_start, period_end)
);

CREATE TABLE settlement_item (
    id         BIGSERIAL PRIMARY KEY,
    batch_id   UUID          NOT NULL REFERENCES settlement_batch(id),
    payment_id UUID          NOT NULL REFERENCES payment_intent(id),
    invoice_id UUID          NOT NULL,
    amount     NUMERIC(38,0) NOT NULL,
    fee_amount NUMERIC(38,0) NOT NULL,
    CONSTRAINT uq_si UNIQUE (batch_id, payment_id)
);

-- -----------------------------------------------------------------------------
-- 对账
-- -----------------------------------------------------------------------------
CREATE TABLE recon_report (
    id            UUID PRIMARY KEY,
    from_block    BIGINT      NOT NULL,
    to_block      BIGINT      NOT NULL,
    matched_count INTEGER     NOT NULL DEFAULT 0,
    diff_count    INTEGER     NOT NULL DEFAULT 0,
    status        VARCHAR(16) NOT NULL DEFAULT 'DONE',
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT ck_rr_status CHECK (status IN ('RUNNING', 'DONE', 'FAILED'))
);

CREATE TABLE recon_item (
    id              BIGSERIAL PRIMARY KEY,
    report_id       UUID          NOT NULL REFERENCES recon_report(id),
    issue           VARCHAR(32)   NOT NULL,
    tx_hash         VARCHAR(66),
    log_index       INTEGER,
    invoice_id      UUID,
    payment_id      UUID,
    expected_amount NUMERIC(38,0),
    actual_amount   NUMERIC(38,0),
    detail          JSONB,
    CONSTRAINT ck_ri_issue CHECK (issue IN (
        'MATCHED', 'AMOUNT_MISMATCH', 'PAYEE_MISMATCH', 'MISSING_IN_LEDGER',
        'MISSING_ON_CHAIN', 'DUPLICATE_LEDGER_ENTRY', 'ORPHAN_EVENT', 'UNBALANCED_TXN'
    ))
);

CREATE INDEX idx_ri_report ON recon_item (report_id, issue);

-- -----------------------------------------------------------------------------
-- 风控
-- -----------------------------------------------------------------------------
CREATE TABLE risk_rule (
    id         UUID PRIMARY KEY,
    code       VARCHAR(32) NOT NULL UNIQUE,
    rule_type  VARCHAR(32) NOT NULL,
    params     JSONB       NOT NULL,
    action     VARCHAR(16) NOT NULL,
    enabled    BOOLEAN     NOT NULL DEFAULT TRUE,
    priority   INTEGER     NOT NULL DEFAULT 100,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT ck_rr_action CHECK (action IN ('PASS', 'REVIEW', 'REJECT'))
);

CREATE TABLE risk_event (
    id         BIGSERIAL PRIMARY KEY,
    rule_code  VARCHAR(32) NOT NULL,
    payment_id UUID,
    invoice_id UUID,
    action     VARCHAR(16) NOT NULL,
    input      JSONB       NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_re_payment ON risk_event (payment_id);

-- -----------------------------------------------------------------------------
-- 审计（只追加）
-- -----------------------------------------------------------------------------
CREATE TABLE audit_log (
    id           BIGSERIAL PRIMARY KEY,
    actor        VARCHAR(64) NOT NULL,
    action       VARCHAR(48) NOT NULL,
    target_type  VARCHAR(32) NOT NULL,
    target_id    VARCHAR(64) NOT NULL,
    before_state JSONB,
    after_state  JSONB,
    request_id   VARCHAR(64),
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_audit_target ON audit_log (target_type, target_id, created_at);

-- -----------------------------------------------------------------------------
-- API 幂等
-- -----------------------------------------------------------------------------
CREATE TABLE api_idempotency (
    idempotency_key VARCHAR(64) PRIMARY KEY,
    request_hash    VARCHAR(64) NOT NULL,
    response_code   INTEGER     NOT NULL,
    response_body   JSONB       NOT NULL,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    expires_at      TIMESTAMPTZ NOT NULL
);

CREATE INDEX idx_idem_expires ON api_idempotency (expires_at);

-- -----------------------------------------------------------------------------
-- updated_at 触发器
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = now();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_invoice_updated_at
    BEFORE UPDATE ON invoice
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

-- -----------------------------------------------------------------------------
-- 初始数据
-- -----------------------------------------------------------------------------

-- 事件监听游标
INSERT INTO chain_cursor (id, last_block) VALUES ('InvoiceRouter', 0);

-- 默认风控规则：单笔 100 tUSD8，日累计 500 tUSD8
INSERT INTO risk_rule (id, code, rule_type, params, action, priority) VALUES
    ('00000000-0000-0000-0000-000000000001', 'SINGLE_PAYMENT_LIMIT', 'AMOUNT_LIMIT',
     '{"limit": "100000000"}', 'REVIEW', 10),
    ('00000000-0000-0000-0000-000000000002', 'DAILY_PAYMENT_LIMIT', 'DAILY_LIMIT',
     '{"limit": "500000000"}', 'REJECT', 20),
    ('00000000-0000-0000-0000-000000000003', 'ADDRESS_BLACKLIST', 'BLACKLIST',
     '{"addresses": []}', 'REJECT', 30),
    ('00000000-0000-0000-0000-000000000004', 'DUPLICATE_PAYMENT', 'DUPLICATE',
     '{}', 'REJECT', 40);
