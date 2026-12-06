package io.invoicerail.api;

import java.math.BigInteger;
import java.util.LinkedHashMap;
import java.util.Map;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.web3j.protocol.Web3j;

/**
 * 健康检查：一眼看出「服务 / 数据库 / 链」三件事是否都通。
 * 这是本地开发时最常用的一个接口。
 */
@RestController
@RequestMapping("/api/v1")
public class HealthController {

    private final Web3j web3j;
    private final JdbcTemplate jdbc;
    private final String rpcUrl;

    public HealthController(Web3j web3j,
                            JdbcTemplate jdbc,
                            @Value("${app.chain.rpc-url}") String rpcUrl) {
        this.web3j = web3j;
        this.jdbc = jdbc;
        this.rpcUrl = rpcUrl;
    }

    @GetMapping("/health")
    public Map<String, Object> health() {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("app", "invoicerail");
        body.put("rpcUrl", rpcUrl);

        try {
            BigInteger chainId = web3j.ethChainId().send().getChainId();
            BigInteger blockNumber = web3j.ethBlockNumber().send().getBlockNumber();
            body.put("chain", "UP");
            body.put("chainId", chainId);
            body.put("blockNumber", blockNumber);
        } catch (Exception e) {
            body.put("chain", "DOWN");
            body.put("chainError", e.getClass().getSimpleName());
        }

        try {
            Integer one = jdbc.queryForObject("SELECT 1", Integer.class);
            body.put("db", (one != null && one == 1) ? "UP" : "DOWN");
        } catch (Exception e) {
            body.put("db", "DOWN");
            body.put("dbError", e.getClass().getSimpleName());
        }

        return body;
    }
}
