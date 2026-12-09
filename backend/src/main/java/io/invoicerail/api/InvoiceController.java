package io.invoicerail.api;

import java.nio.charset.StandardCharsets;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.web3j.crypto.Hash;
import org.web3j.utils.Numeric;

import io.invoicerail.chain.ChainClient;

/**
 * 发票：创建时同步在链上 openInvoice，链上是事实源，本地是投影。
 */
@RestController
@RequestMapping("/api/v1/invoices")
public class InvoiceController {

    private final ChainClient chain;
    private final JdbcTemplate jdbc;

    public InvoiceController(ChainClient chain, JdbcTemplate jdbc) {
        this.chain = chain;
        this.jdbc = jdbc;
    }

    public record CreateRequest(String merchantAddress, long amountDue, String memo) { }

    @PostMapping
    public Map<String, Object> create(@RequestBody CreateRequest req) throws Exception {
        if (req.merchantAddress() == null || !req.merchantAddress().startsWith("0x")) {
            throw new IllegalArgumentException("merchantAddress must be a 0x address");
        }
        if (req.amountDue() <= 0) {
            throw new IllegalArgumentException("amountDue must be greater than 0");
        }

        UUID id = UUID.randomUUID();
        String invoiceNo = "INV-" + id.toString().substring(0, 8).toUpperCase();

        byte[] hash = Hash.sha3((invoiceNo + req.merchantAddress()).getBytes(StandardCharsets.UTF_8));
        String chainInvoiceId = Numeric.toHexString(hash);
        UUID merchantId = UUID.nameUUIDFromBytes(
                req.merchantAddress().toLowerCase().getBytes(StandardCharsets.UTF_8));

        String txHash = chain.openInvoice(chainInvoiceId, req.merchantAddress(), req.amountDue());

        Timestamp now = Timestamp.from(Instant.now());
        jdbc.update("INSERT INTO invoice (id, invoice_no, merchant_id, merchant_address, amount_due,"
                        + " currency, status, chain_invoice_id, open_tx_hash, memo, created_at, updated_at)"
                        + " VALUES (?,?,?,?,?,?,?,?,?,?,?,?)",
                id, invoiceNo, merchantId, req.merchantAddress().toLowerCase(), req.amountDue(),
                "tUSD8", "OPEN", chainInvoiceId, txHash, req.memo(), now, now);

        Map<String, Object> body = new LinkedHashMap<>();
        body.put("invoiceId", id.toString());
        body.put("invoiceNo", invoiceNo);
        body.put("chainInvoiceId", chainInvoiceId);
        body.put("openTxHash", txHash);
        body.put("amountDue", req.amountDue());
        body.put("status", "OPEN");
        return body;
    }

    @GetMapping("/{id}")
    public Map<String, Object> get(@PathVariable String id) {
        List<Map<String, Object>> rows = jdbc.queryForList(
                "SELECT * FROM invoice WHERE id = ?", UUID.fromString(id));
        if (rows.isEmpty()) {
            throw new IllegalArgumentException("Invoice not found: " + id);
        }
        return rows.get(0);
    }

    @GetMapping
    public List<Map<String, Object>> list() {
        return jdbc.queryForList("SELECT * FROM invoice ORDER BY created_at DESC");
    }
}
