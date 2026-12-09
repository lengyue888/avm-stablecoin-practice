package io.invoicerail.chain;

import java.math.BigInteger;
import java.util.Arrays;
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
import org.web3j.protocol.core.methods.response.EthGetTransactionReceipt;
import org.web3j.protocol.core.methods.response.EthSendTransaction;
import org.web3j.protocol.core.methods.response.TransactionReceipt;
import org.web3j.utils.Numeric;

/**
 * 链交互层：手工 ABI 编码，不依赖生成的 wrapper。
 *
 * 两个签名身份：
 *   admin —— 开票、注册收款方（合约要求 merchant 或 admin）
 *   payer —— 付款（需要有 tUSD8 余额和对 router 的授权）
 */
@Component
public class ChainClient {

    private static final BigInteger GAS_LIMIT = BigInteger.valueOf(3_000_000L);

    private final Web3j web3j;
    private final Credentials admin;
    private final Credentials payer;
    private final long chainId;
    private final long gasPriceWei;
    private final String router;
    private final String registry;

    public ChainClient(Web3j web3j,
                       @Value("${app.chain.admin-private-key}") String adminKey,
                       @Value("${app.chain.payer-private-key}") String payerKey,
                       @Value("${app.chain.chain-id}") long chainId,
                       @Value("${app.chain.gas-price-wei:0}") long gasPriceWei,
                       @Value("${app.contracts.invoice-router}") String router,
                       @Value("${app.contracts.payee-registry}") String registry) {
        this.web3j = web3j;
        this.admin = Credentials.create(adminKey);
        this.payer = Credentials.create(payerKey);
        this.chainId = chainId;
        this.gasPriceWei = gasPriceWei;
        this.router = router;
        this.registry = registry;
    }

    public String adminAddress() {
        return admin.getAddress();
    }

    public String payerAddress() {
        return payer.getAddress();
    }

    public boolean contractsConfigured() {
        return router != null && !router.isBlank() && registry != null && !registry.isBlank();
    }

    private void requireContracts() {
        if (!contractsConfigured()) {
            throw new IllegalStateException(
                    "Contract addresses are not configured."
                            + " Run scripts/dev-local.sh or scripts/deploy-aevum.sh first.");
        }
    }

    // ------------------------------------------------------------------
    // 写操作
    // ------------------------------------------------------------------

    public String openInvoice(String chainInvoiceIdHex, String merchant, long amountDue) throws Exception {
        requireContracts();
        Function fn = new Function(
                "openInvoice",
                List.of(
                        new Bytes32(Numeric.hexStringToByteArray(chainInvoiceIdHex)),
                        new Address(merchant),
                        new Uint256(BigInteger.valueOf(amountDue))),
                List.of());
        return sendTransaction(admin, router, FunctionEncoder.encode(fn));
    }

    public String payInvoice(String chainInvoiceIdHex, long amount) throws Exception {
        requireContracts();
        Function fn = new Function(
                "pay",
                List.of(
                        new Bytes32(Numeric.hexStringToByteArray(chainInvoiceIdHex)),
                        new Uint256(BigInteger.valueOf(amount))),
                List.of());
        return sendTransaction(payer, router, FunctionEncoder.encode(fn));
    }

    public String registerPayee(String payout, String name) throws Exception {
        requireContracts();
        Function fn = new Function(
                "register",
                List.of(new Address(payout), new Utf8String(name)),
                List.of());
        return sendTransaction(admin, registry, FunctionEncoder.encode(fn));
    }

    // ------------------------------------------------------------------
    // 读操作
    // ------------------------------------------------------------------

    public PayeeInfo resolvePayee(String payout) throws Exception {
        requireContracts();
        Function fn = new Function(
                "resolve",
                List.of(new Address(payout)),
                List.of(new TypeReference<Utf8String>() { }, new TypeReference<Bool>() { }));

        List<Type> out = call(registry, fn);
        String name = out.isEmpty() ? "" : String.valueOf(out.get(0).getValue());
        boolean active = out.size() > 1 && Boolean.TRUE.equals(out.get(1).getValue());
        return new PayeeInfo(name, active);
    }

    public long feeBps() throws Exception {
        requireContracts();
        Function fn = new Function(
                "feeBps",
                List.of(),
                List.of(new TypeReference<Uint256>() { }));
        List<Type> out = call(router, fn);
        return ((BigInteger) out.get(0).getValue()).longValue();
    }

    public long blockNumber() throws Exception {
        return web3j.ethBlockNumber().send().getBlockNumber().longValue();
    }

    public TransactionReceipt waitForReceipt(String txHash, long timeoutMillis) throws Exception {
        long deadline = System.currentTimeMillis() + timeoutMillis;
        while (System.currentTimeMillis() < deadline) {
            EthGetTransactionReceipt response = web3j.ethGetTransactionReceipt(txHash).send();
            if (response.getTransactionReceipt().isPresent()) {
                return response.getTransactionReceipt().get();
            }
            Thread.sleep(300L);
        }
        throw new IllegalStateException("Timed out waiting for receipt: " + txHash);
    }

    // ------------------------------------------------------------------
    // 内部
    // ------------------------------------------------------------------

    private List<Type> call(String to, Function fn) throws Exception {
        String data = FunctionEncoder.encode(fn);
        EthCall call = web3j.ethCall(
                Transaction.createEthCallTransaction(admin.getAddress(), to, data),
                DefaultBlockParameterName.LATEST).send();

        if (call.hasError()) {
            throw new IllegalStateException("eth_call failed: " + call.getError().getMessage());
        }
        return FunctionReturnDecoder.decode(call.getValue(), fn.getOutputParameters());
    }

    private String sendTransaction(Credentials signer, String to, String data) throws Exception {
        BigInteger nonce = web3j
                .ethGetTransactionCount(signer.getAddress(), DefaultBlockParameterName.PENDING)
                .send().getTransactionCount();
        BigInteger gasPrice = gasPriceWei > 0
                ? BigInteger.valueOf(gasPriceWei)
                : web3j.ethGasPrice().send().getGasPrice();
        BigInteger gasLimit = GAS_LIMIT;

        RawTransaction raw = RawTransaction.createTransaction(
                nonce, gasPrice, GAS_LIMIT, to, BigInteger.ZERO, data);

        byte[] signed = TransactionEncoder.signMessage(raw, chainId, signer);
        EthSendTransaction response = web3j.ethSendRawTransaction(Numeric.toHexString(signed)).send();

        if (response.hasError()) {
            throw new IllegalStateException("Transaction rejected: " + response.getError().getMessage());
        }
        return response.getTransactionHash();
    }

    /** 链上收款方信息 */
    public record PayeeInfo(String name, boolean active) { }
}
