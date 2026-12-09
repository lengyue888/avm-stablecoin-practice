package io.invoicerail.api;

import java.util.LinkedHashMap;
import java.util.Map;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 前端启动时读取的运行配置：合约地址、链 ID、演示用商户地址。
 * 这样界面不需要硬编码任何地址。
 */
@RestController
@RequestMapping("/api/v1/config")
public class ConfigController {

    private final String chainId;
    private final String router;
    private final String registry;
    private final String merchantAddress;

    public ConfigController(@Value("${app.chain.chain-id}") String chainId,
                            @Value("${app.contracts.invoice-router}") String router,
                            @Value("${app.contracts.payee-registry}") String registry,
                            @Value("${app.merchant-address:}") String merchantAddress) {
        this.chainId = chainId;
        this.router = router;
        this.registry = registry;
        this.merchantAddress = merchantAddress;
    }

    @GetMapping
    public Map<String, Object> config() {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("chainId", chainId);
        body.put("invoiceRouter", router);
        body.put("payeeRegistry", registry);
        body.put("merchantAddress", merchantAddress);
        return body;
    }
}
