package io.invoicerail.api;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 演示辅助：故意制造一条数据不一致，用来展示对账能抓出来。
 * 仅用于本地 demo，不要在生产环境暴露。
 */
@RestController
@RequestMapping("/api/v1/demo")
public class DemoController {

    private final JdbcTemplate jdbc;

    public DemoController(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** 删掉最近一笔支付对应的账本记录（链上仍然存在） */
    @PostMapping("/drop-last-ledger")
    public Map<String, Object> dropLastLedger() {
        List<Map<String, Object>> rows = jdbc.queryForList(
                "SELECT id FROM ledger_txn WHERE txn_type = 'PAYMENT'"
                        + " ORDER BY created_at DESC LIMIT 1");
        if (rows.isEmpty()) {
            throw new IllegalStateException("还没有可删除的账本记录，先跑一笔支付");
        }

        UUID txnId = (UUID) rows.get(0).get("ID");
        int entries = jdbc.update("DELETE FROM ledger_entry WHERE txn_id = ?", txnId);
        jdbc.update("DELETE FROM ledger_txn WHERE id = ?", txnId);

        Map<String, Object> body = new LinkedHashMap<>();
        body.put("deletedTxnId", txnId.toString());
        body.put("deletedEntries", entries);
        body.put("note", "账本记录已删除，链上支付仍然存在。现在跑对账应该报 MISSING_IN_LEDGER");
        return body;
    }
}
