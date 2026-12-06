package io.invoicerail.chain;

import java.math.BigInteger;
import java.util.Arrays;
import java.util.Collections;
import java.util.List;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.web3j.abi.FunctionEncoder;
import org.web3j.abi.FunctionReturnDecoder;
import org.web3j.abi.TypeReference;
import org.web3j.abi.datatypes.Address;
import org.web3j.abi.datatypes.Bool;
import org.web3j.abi.datatypes.Function;
import org.web3j.abi.datatypes.Type;
import org.web3j.abi.datatypes.Utf8String;
import org.web3j.abi.datatypes.generated.Bytes32;
import org.web3j.abi.datatypes.generated.Uint256;
import org.web3j.crypto.Credentials;
import org.web3j.crypto.RawTransaction;
import org.web3j.crypto.TransactionEncoder;
import org.web3j.protocol.Web3j;
import org.web3j.protocol.core.DefaultBlockParameterName;
import org.web3j.protocol.core.methods.request.Transaction;
import org.web3j.protocol.core.methods.response.EthCall;
import org.web3j.protocol.core.methods.response.EthSendTransaction;
import org.web3j.utils.Numeric;

/**
 * 链交互层：手工 ABI 编码，不依赖生成的 wrapper，少一层构建复杂度。
 */
@Component
public class ChainClient {

    private static final BigInteger GAS_LIMIT = BigInteger.valueOf(3_000_000L);

    private final Web3j web3j;
    private final Credentials credentials;
    private final long chainId;
    private final String router;
    private final String registry;

    public ChainClient(Web3j web3j,
                       @Value("${app.chain.private-key}") String privateKey,
                       @Value("${app.chain.chain-id}") long chainId,
                       @Value("${app.contracts.invoice-router}") String router,
                       @Value("${app.contracts.payee-registry}") String registry) {
        this.web3j = web3j;
        this.credentials = Credentials.create(privateKey);
        this.chainId = chainId;
        this.router = router;
        this.registry = registry;
    }

    public String signerAddress() {
        return credentials.getAddress();
    }

    public boolean contractsConfigured() {
        return router != null && !router.isBlank() && registry != null && !registry.isBlank();
    }

    private void requireContracts() {
        if (!contractsConfigured()) {
            throw new IllegalStateException(
                    "合约地址未配置。请先运行 scripts/dev-local.sh，再用 backend/run-local.sh 启动");
        }
    }

    // ------------------------------------------------------------------
    // 写操作
    // ------------------------------------------------------------------

    public String openInvoice(String chainInvoiceIdHex, String merchant, long amountDue) throws Exception {
        requireContracts();
        Function fn = new Function(
                "openInvoice",
                Arrays.asList(
                        new Bytes32(Numeric.hexStringToByteArray(chainInvoiceIdHex)),
                        new Address(merchant),
                        new Uint256(BigInteger.valueOf(amountDue))),
                Collections.emptyList());
        return sendTransaction(router, FunctionEncoder.encode(fn));
    }

    public String payInvoice(String chainInvoiceIdHex, long amount) throws Exception {
        requireContracts();
        Function fn = new Function(
                "pay",
                Arrays.asList(
                        new Bytes32(Numeric.hexStringToByteArray(chainInvoiceIdHex)),
                        new Uint256(BigInteger.valueOf(amount))),
                Collections.emptyList());
        return sendTransaction(router, FunctionEncoder.encode(fn));
    }

    public String registerPayee(String payout, String name) throws Exception {
        requireContracts();
        Function fn = new Function(
                "register",
                Arrays.asList(new Address(payout), new Utf8String(name)),
                Collections.emptyList());
        return sendTransaction(registry, FunctionEncoder.encode(fn));
    }

    // ------------------------------------------------------------------
    // 读操作
    // ------------------------------------------------------------------

    public PayeeInfo resolvePayee(String payout) throws Exception {
        requireContracts();
        Function fn = new Function(
                "resolve",
                Collections.singletonList(new Address(payout)),
                Arrays.asList(new TypeReference<Utf8String>() { }, new TypeReference<Bool>() { }));

        String data = FunctionEncoder.encode(fn);
        EthCall call = web3j.ethCall(
                Transaction.createEthCallTransaction(credentials.getAddress(), registry, data),
                DefaultBlockParameterName.LATEST).send();

        if (call.hasError()) {
            throw new IllegalStateException("eth_call 失败: " + call.getError().getMessage());
        }

        List<Type> out = FunctionReturnDecoder.decode(call.getValue(), fn.getOutputParameters());
        String name = out.isEmpty() ? "" : String.valueOf(out.get(0).getValue());
        boolean active = out.size() > 1 && Boolean.TRUE.equals(out.get(1).getValue());
        return new PayeeInfo(name, active);
    }

    public long blockNumber() throws Exception {
        return web3j.ethBlockNumber().send().getBlockNumber().longValue();
    }

    // ------------------------------------------------------------------
    // 内部
    // ------------------------------------------------------------------

    private String sendTransaction(String to, String data) throws Exception {
        BigInteger nonce = web3j
                .ethGetTransactionCount(credentials.getAddress(), DefaultBlockParameterName.PENDING)
                .send().getTransactionCount();
        BigInteger gasPrice = web3j.ethGasPrice().send().getGasPrice();

        RawTransaction raw = RawTransaction.createTransaction(
                nonce, gasPrice, GAS_LIMIT, to, BigInteger.ZERO, data);

        byte[] signed = TransactionEncoder.signMessage(raw, chainId, credentials);
        EthSendTransaction response = web3j.ethSendRawTransaction(Numeric.toHexString(signed)).send();

        if (response.hasError()) {
            throw new IllegalStateException("链上交易被拒绝: " + response.getError().getMessage());
        }
        return response.getTransactionHash();
    }

    /** 链上收款方信息 */
    public record PayeeInfo(String name, boolean active) { }
}
