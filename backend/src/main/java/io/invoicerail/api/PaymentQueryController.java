package io.invoicerail.api;

import java.util.List;
import java.util.Map;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 支付记录查询：给 README 取证和演示讲解用。
 * 返回的 TX_HASH 就是链上真实交易。
 */
@RestController
@RequestMapping("/api/v1/payments")
public class PaymentQueryController {

    private final JdbcTemplate jdbc;

    public PaymentQueryController(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @GetMapping
    public List<Map<String, Object>> list() {
        return jdbc.queryForList("SELECT * FROM payment_intent ORDER BY created_at DESC");
    }
}
