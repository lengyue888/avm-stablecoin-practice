package io.invoicerail.service;

import java.math.BigDecimal;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.web3j.protocol.core.methods.response.TransactionReceipt;

import io.invoicerail.chain.ChainClient;

/**
 * 支付编排：风控（暂略）→ 链上支付 → 等待回执 → 落支付单 → 记账 → 更新发票 → 审计。
 */
@Service
public class PaymentService {

    private final JdbcTemplate jdbc;
    private final ChainClient chain;
    private final LedgerService ledger;

    public PaymentService(JdbcTemplate jdbc, ChainClient chain, LedgerService ledger) {
        this.jdbc = jdbc;
        this.chain = chain;
        this.ledger = ledger;
    }

    public Map<String, Object> pay(UUID invoiceId) throws Exception {
        List<Map<String, Object>> rows = jdbc.queryForList(
                "SELECT * FROM invoice WHERE id = ?", invoiceId);
        if (rows.isEmpty()) {
            throw new IllegalArgumentException("Invoice not found: " + invoiceId);
        }
        Map<String, Object> invoice = rows.get(0);

        String status = String.valueOf(invoice.get("STATUS"));
        if (!"OPEN".equals(status)) {
            throw new IllegalStateException("Invoice is not OPEN. Current status: " + status);
        }

        long amount = ((BigDecimal) invoice.get("AMOUNT_DUE")).longValue();
        String chainInvoiceId = String.valueOf(invoice.get("CHAIN_INVOICE_ID"));
        String merchantAddress = String.valueOf(invoice.get("MERCHANT_ADDRESS"));

        long feeBps = chain.feeBps();
        long fee = amount * feeBps / 10_000L;
        long merchantAmount = amount - fee;

        String txHash = chain.payInvoice(chainInvoiceId, amount);
        TransactionReceipt receipt = chain.waitForReceipt(txHash, 30_000L);
        if (!receipt.isStatusOK()) {
            throw new IllegalStateException("On-chain payment reverted: " + txHash);
        }

        UUID paymentId = UUID.randomUUID();
        Timestamp now = Timestamp.from(Instant.now());

        jdbc.update("INSERT INTO payment_intent (id, invoice_id, payer_address, amount, fee_amount,"
                        + " status, tx_hash, confirmations, submitted_at, confirmed_at, created_at)"
                        + " VALUES (?,?,?,?,?,?,?,?,?,?,?)",
                paymentId, invoiceId, chain.payerAddress(), amount, fee,
                "CONFIRMED", txHash, 1, now, now, now);

        jdbc.update("UPDATE invoice SET status = 'PAID', payer_address = ?, updated_at = ? WHERE id = ?",
                chain.payerAddress(), now, invoiceId);

        UUID ledgerTxnId = ledger.postPayment(paymentId, invoiceId, amount, fee, merchantAddress);

        jdbc.update("INSERT INTO audit_log (actor, action, target_type, target_id, after_state)"
                        + " VALUES (?,?,?,?,?)",
                "system", "PAYMENT_CONFIRMED", "PAYMENT", paymentId.toString(),
                "{\"txHash\":\"" + txHash + "\",\"amount\":" + amount + ",\"fee\":" + fee + "}");

        Map<String, Object> body = new LinkedHashMap<>();
        body.put("paymentId", paymentId.toString());
        body.put("invoiceId", invoiceId.toString());
        body.put("txHash", txHash);
        body.put("amount", amount);
        body.put("fee", fee);
        body.put("merchantAmount", merchantAmount);
        body.put("ledgerTxnId", ledgerTxnId.toString());
        body.put("status", "CONFIRMED");
        return body;
    }
}
