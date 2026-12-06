package io.invoicerail;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.context.annotation.Bean;
import org.web3j.protocol.Web3j;
import org.web3j.protocol.http.HttpService;

@SpringBootApplication
public class InvoiceRailApplication {

    public static void main(String[] args) {
        SpringApplication.run(InvoiceRailApplication.class, args);
    }

    @Bean
    public Web3j web3j(@Value("${app.chain.rpc-url}") String rpcUrl) {
        return Web3j.build(new HttpService(rpcUrl));
    }
}
