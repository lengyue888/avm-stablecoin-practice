package io.invoicerail.api;

import java.util.LinkedHashMap;
import java.util.Map;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import io.invoicerail.chain.ChainClient;
import io.invoicerail.service.CoPMatcher;

/**
 * Confirmation of Payee：付款前核验收款方名称与地址是否匹配。
 */
@RestController
@RequestMapping("/api/v1/payees")
public class PayeeController {

    private final ChainClient chain;
    private final JdbcTemplate jdbc;

    public PayeeController(ChainClient chain, JdbcTemplate jdbc) {
        this.chain = chain;
        this.jdbc = jdbc;
    }

    public record RegisterRequest(String payout, String name) { }

    public record VerifyRequest(String address, String expectedName) { }

    public record VerifyResponse(String address,
                                 String registeredName,
                                 String match,
                                 double confidence,
                                 boolean onChainActive,
                                 String advice) { }

    /** 登记收款方：写链上注册表 + 本地投影 */
    @PostMapping
    public Map<String, Object> register(@RequestBody RegisterRequest req) throws Exception {
        if (req.payout() == null || !req.payout().startsWith("0x")) {
            throw new IllegalArgumentException("payout must be a 0x address");
        }
        if (req.name() == null || req.name().isBlank()) {
            throw new IllegalArgumentException("name must not be empty");
        }

        // 链上已登记就不重复写，避免 revert（AlreadyRegistered）
        ChainClient.PayeeInfo existing = chain.resolvePayee(req.payout());
        String txHash = existing.active()
                ? "already-registered"
                : chain.registerPayee(req.payout(), req.name());

        jdbc.update("MERGE INTO payee (address, registered_name, active) KEY(address) VALUES (?, ?, TRUE)",
                req.payout().toLowerCase(), req.name());

        Map<String, Object> body = new LinkedHashMap<>();
        body.put("address", req.payout());
        body.put("registeredName", req.name());
        body.put("txHash", txHash);
        return body;
    }

    @GetMapping("/{address}")
    public Map<String, Object> get(@PathVariable String address) throws Exception {
        ChainClient.PayeeInfo info = chain.resolvePayee(address);
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("address", address);
        body.put("registeredName", info.name());
        body.put("active", info.active());
        return body;
    }

    /** 核验：名称像不像，差异有多大 */
    @PostMapping("/verify")
    public VerifyResponse verify(@RequestBody VerifyRequest req) throws Exception {
        ChainClient.PayeeInfo info = chain.resolvePayee(req.address());

        double similarity = CoPMatcher.similarity(req.expectedName(), info.name());
        String level = info.active() ? CoPMatcher.level(similarity) : "NONE";
        double rounded = Math.round(similarity * 1000.0) / 1000.0;

        return new VerifyResponse(
                req.address(),
                info.name(),
                level,
                rounded,
                info.active(),
                CoPMatcher.advice(level));
    }
}
