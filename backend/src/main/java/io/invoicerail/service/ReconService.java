package io.invoicerail.service;

import java.math.BigDecimal;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

/**
 * 三方对账：支付单（链上证据）↔ 账本 ↔ 分录。
 *
 * 差异分类：
 *   MISSING_IN_LEDGER  链上有支付，账本没记
 *   MISSING_ON_CHAIN   账本记了，链上查不到（最严重）
 *   AMOUNT_MISMATCH    金额对不上
 */
@Service
public class ReconService {

    private final JdbcTemplate jdbc;

    public ReconService(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public Map<String, Object> run() {
        List<Map<String, Object>> payments = jdbc.queryForList(
                "SELECT * FROM payment_intent WHERE status = 'CONFIRMED'");
        List<Map<String, Object>> ledgerTxns = jdbc.queryForList(
                "SELECT * FROM ledger_txn WHERE txn_type = 'PAYMENT'");

        Map<String, Map<String, Object>> txnByPayment = new HashMap<>();
        for (Map<String, Object> txn : ledgerTxns) {
            txnByPayment.put(String.valueOf(txn.get("REF_ID")), txn);
        }

        List<Map<String, Object>> items = new ArrayList<>();
        Set<String> seenPayments = new HashSet<>();

        for (Map<String, Object> payment : payments) {
            String paymentId = String.valueOf(payment.get("ID"));
            seenPayments.add(paymentId);
            long amount = ((BigDecimal) payment.get("AMOUNT")).longValue();

            Map<String, Object> txn = txnByPayment.get(paymentId);
            if (txn == null) {
                items.add(item("MISSING_IN_LEDGER", paymentId,
                        str(payment.get("INVOICE_ID")), str(payment.get("TX_HASH")),
                        amount, null, "Payment confirmed on-chain, but no ledger entry was recorded"));
                continue;
            }

            BigDecimal debit = jdbc.queryForObject(
                    "SELECT COALESCE(SUM(amount), 0) FROM ledger_entry"
                            + " WHERE txn_id = ? AND direction = 'D'",
                    BigDecimal.class, txn.get("ID"));
            long actual = debit == null ? 0L : debit.longValue();

            if (actual != amount) {
                items.add(item("AMOUNT_MISMATCH", paymentId,
                        str(payment.get("INVOICE_ID")), str(payment.get("TX_HASH")),
                        amount, actual, "On-chain amount does not match the ledger debit total"));
            }
        }

        for (Map<String, Object> txn : ledgerTxns) {
            String refId = String.valueOf(txn.get("REF_ID"));
            if (!seenPayments.contains(refId)) {
                items.add(item("MISSING_ON_CHAIN", null, null, null,
                        null, null, "Ledger entry exists, but no matching on-chain payment (refId=" + refId + ")"));
            }
        }

        long paymentIssues = items.stream()
                .filter(i -> "MISSING_IN_LEDGER".equals(i.get("issue"))
                        || "AMOUNT_MISMATCH".equals(i.get("issue")))
                .count();
        int matched = payments.size() - (int) paymentIssues;
        int diff = items.size();

        UUID reportId = UUID.randomUUID();
        jdbc.update("INSERT INTO recon_report (id, matched_count, diff_count, status, created_at)"
                        + " VALUES (?,?,?,?,?)",
                reportId, matched, diff, "DONE", Timestamp.from(Instant.now()));

        for (Map<String, Object> it : items) {
            jdbc.update("INSERT INTO recon_item (report_id, issue, payment_id, invoice_id, tx_hash,"
                            + " expected_amount, actual_amount, detail) VALUES (?,?,?,?,?,?,?,?)",
                    reportId, it.get("issue"),
                    toUuid(str(it.get("paymentId"))),
                    toUuid(str(it.get("invoiceId"))),
                    it.get("txHash"),
                    it.get("expectedAmount"),
                    it.get("actualAmount"),
                    it.get("detail"));
        }

        Map<String, Object> body = new LinkedHashMap<>();
        body.put("reportId", reportId.toString());
        body.put("paymentCount", payments.size());
        body.put("matched", matched);
        body.put("diff", diff);
        body.put("items", items);
        return body;
    }

    public List<Map<String, Object>> reports() {
        return jdbc.queryForList("SELECT * FROM recon_report ORDER BY created_at DESC LIMIT 20");
    }

    // ------------------------------------------------------------------

    private Map<String, Object> item(String issue, String paymentId, String invoiceId, String txHash,
                                     Long expected, Long actual, String detail) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("issue", issue);
        m.put("paymentId", paymentId);
        m.put("invoiceId", invoiceId);
        m.put("txHash", txHash);
        m.put("expectedAmount", expected);
        m.put("actualAmount", actual);
        m.put("detail", detail);
        return m;
    }

    private String str(Object value) {
        return value == null ? null : String.valueOf(value);
    }

    private UUID toUuid(String value) {
        if (value == null) {
            return null;
        }
        try {
            return UUID.fromString(value);
        } catch (IllegalArgumentException e) {
            return null;
        }
    }
}
