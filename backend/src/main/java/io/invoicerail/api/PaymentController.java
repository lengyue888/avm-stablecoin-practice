package io.invoicerail.api;

import java.util.Map;
import java.util.UUID;

import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import io.invoicerail.service.PaymentService;

/**
 * 支付：后端替付款方签名（演示用），完成后自动记账。
 */
@RestController
@RequestMapping("/api/v1/invoices")
public class PaymentController {

    private final PaymentService payments;

    public PaymentController(PaymentService payments) {
        this.payments = payments;
    }

    @PostMapping("/{id}/pay")
    public Map<String, Object> pay(@PathVariable String id) throws Exception {
        return payments.pay(UUID.fromString(id));
    }
}
