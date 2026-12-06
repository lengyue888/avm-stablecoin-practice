package io.invoicerail.api;

import java.util.List;
import java.util.Map;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import io.invoicerail.service.LedgerService;

@RestController
@RequestMapping("/api/v1/ledger")
public class LedgerController {

    private final LedgerService ledger;

    public LedgerController(LedgerService ledger) {
        this.ledger = ledger;
    }

    /** 试算平衡：借方合计与贷方合计必须相等 */
    @GetMapping("/trial-balance")
    public Map<String, Object> trialBalance() {
        return ledger.trialBalance();
    }

    @GetMapping("/entries")
    public List<Map<String, Object>> entries(@RequestParam(required = false) String account) {
        return ledger.entries(account);
    }
}
