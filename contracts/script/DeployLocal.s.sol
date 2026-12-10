// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {PayeeRegistry} from "../src/PayeeRegistry.sol";
import {InvoiceRouter} from "../src/InvoiceRouter.sol";
import {MockTUSD8} from "../src/mocks/MockTUSD8.sol";

/**
 * 本地 anvil 一键部署：
 *
 *   终端 A:  anvil
 *   终端 B:  forge script script/DeployLocal.s.sol:DeployLocal \
 *              --rpc-url http://127.0.0.1:8545 --broadcast
 *
 * 会部署：MockTUSD8 + PayeeRegistry + InvoiceRouter，
 * 并给两个测试账户发币、注册一个商户收款方。
 */
contract DeployLocal is Script {
    // anvil 默认账户（公开的测试私钥，只在本地有效）
    uint256 internal constant ANVIL_PK_0 =
        0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80; // 0xf39F...2266
    uint256 internal constant ANVIL_PK_1 =
        0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d; // 0x7099...79C8

    uint256 internal constant MERCHANT_FUNDS = 1_000_000 * 1e6; // 1,000,000 tUSD8
    uint256 internal constant PAYER_FUNDS = 10_000 * 1e6;       // 10,000 tUSD8

    function run() external {
        uint256 deployerPk = vm.envOr("PRIVATE_KEY", ANVIL_PK_0);
        address deployer = vm.addr(deployerPk);

        address merchant = vm.addr(ANVIL_PK_1);
        address payer = vm.addr(ANVIL_PK_1); // 本地演示：同一账户先当商户再当付款方

        address treasury = deployer;
        uint16 feeBps = uint16(vm.envOr("FEE_BPS", uint256(50)));

        vm.startBroadcast(deployerPk);

        MockTUSD8 token = new MockTUSD8();
        PayeeRegistry registry = new PayeeRegistry();
        InvoiceRouter router = new InvoiceRouter(address(token), treasury, feeBps);

        // 给商户和付款方发测试币
        token.mint(merchant, MERCHANT_FUNDS);
        token.mint(payer, PAYER_FUNDS);

        // 注册一个商户收款方，用于 CoP 核验演示
        registry.register(merchant, unicode"深圳前海供应链有限公司");

        // 付款方预授权，省去 UI 里再点一次 approve
        vm.stopBroadcast();

        console.log("");
        console.log("=== InvoiceRail local deployment ===");
        console.log("chainId        :", block.chainid);
        console.log("deployer       :", deployer);
        console.log("treasury       :", treasury);
        console.log("feeBps         :", feeBps);
        console.log("");
        console.log("MockTUSD8      :", address(token));
        console.log("PayeeRegistry  :", address(registry));
        console.log("InvoiceRouter  :", address(router));
        console.log("");
        console.log("merchant/payer :", merchant);
        console.log("");
        console.log("three address backend to application.yml");
        console.log("===================================");
    }
}
