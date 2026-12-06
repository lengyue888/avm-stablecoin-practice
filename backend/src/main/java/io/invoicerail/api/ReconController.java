package io.invoicerail.api;

import java.util.List;
import java.util.Map;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import io.invoicerail.service.ReconService;

@RestController
@RequestMapping("/api/v1/recon")
public class ReconController {

    private final ReconService recon;

    public ReconController(ReconService recon) {
        this.recon = recon;
    }

    /** 跑一次对账，返回差异明细 */
    @PostMapping("/run")
    public Map<String, Object> run() {
        return recon.run();
    }

    @GetMapping("/reports")
    public List<Map<String, Object>> reports() {
        return recon.reports();
    }
}
