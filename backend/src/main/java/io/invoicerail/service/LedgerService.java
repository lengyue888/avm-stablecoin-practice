package io.invoicerail.service;

import java.math.BigDecimal;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

/**
 * 复式记账：每笔业务动作生成一个 ledger_txn 和若干分录，借贷必须相等。
 */
@Service
public class LedgerService {

    private final JdbcTemplate jdbc;

    public LedgerService(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /**
     * 记一笔支付：
     *   Dr  ASSET:tUSD8              amount
     *   Cr  MERCHANT:{address}       amount - fee
     *   Cr  PLATFORM:FEE             fee
     */
    public UUID postPayment(UUID paymentId, UUID invoiceId, long amount, long fee, String merchantAddress) {
        UUID txnId = UUID.randomUUID();

        jdbc.update("INSERT INTO ledger_txn (id, txn_type, ref_type, ref_id, status, memo)"
                        + " VALUES (?,?,?,?,?,?)",
                txnId, "PAYMENT", "PAYMENT", paymentId.toString(), "POSTED", "invoice=" + invoiceId);

        entry(txnId, "ASSET:tUSD8", "D", amount);
        entry(txnId, "MERCHANT:" + merchantAddress.toLowerCase(), "C", amount - fee);
        if (fee > 0) {
            entry(txnId, "PLATFORM:FEE", "C", fee);
        }
        return txnId;
    }

    private void entry(UUID txnId, String account, String direction, long amount) {
        jdbc.update("INSERT INTO ledger_entry (txn_id, account, direction, amount, asset)"
                        + " VALUES (?,?,?,?,?)",
                txnId, account, direction, amount, "tUSD8");
    }

    /** 试算平衡：全账借方合计 vs 贷方合计 */
    public Map<String, Object> trialBalance() {
        BigDecimal debit = jdbc.queryForObject(
                "SELECT COALESCE(SUM(amount), 0) FROM ledger_entry WHERE direction = 'D'", BigDecimal.class);
        BigDecimal credit = jdbc.queryForObject(
                "SELECT COALESCE(SUM(amount), 0) FROM ledger_entry WHERE direction = 'C'", BigDecimal.class);
        Integer entryCount = jdbc.queryForObject("SELECT COUNT(*) FROM ledger_entry", Integer.class);

        boolean balanced = debit != null && credit != null && debit.compareTo(credit) == 0;

        Map<String, Object> body = new LinkedHashMap<>();
        body.put("debitTotal", debit);
        body.put("creditTotal", credit);
        body.put("balanced", balanced);
        body.put("entryCount", entryCount);
        return body;
    }

    public List<Map<String, Object>> entries(String account) {
        if (account == null || account.isBlank()) {
            return jdbc.queryForList("SELECT * FROM ledger_entry ORDER BY id DESC LIMIT 100");
        }
        return jdbc.queryForList(
                "SELECT * FROM ledger_entry WHERE account = ? ORDER BY id DESC", account);
    }
}
