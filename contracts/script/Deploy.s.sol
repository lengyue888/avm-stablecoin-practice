// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {PayeeRegistry} from "../src/PayeeRegistry.sol";
import {InvoiceRouter} from "../src/InvoiceRouter.sol";

/**
 * 部署到 Aevum Testnet：
 *
 *   export PRIVATE_KEY=0x...
 *   export TREASURY=0x...          # 可选，默认 = 部署者
 *   export FEE_BPS=50              # 可选，默认 50 = 0.5%
 *
 *   forge script script/Deploy.s.sol:Deploy \
 *     --rpc-url https://rpc-test.qday.info \
 *     --broadcast
 */
contract Deploy is Script {
    // Aevum Testnet 上的 tUSD8（ERC-20, 6 decimals）。
    // 可通过环境变量 TUSD8 覆盖，用于本地 anvil 或其它链。
    address internal constant DEFAULT_TUSD8 = 0x456569838f1d43009A91ebA4263147Afd7233483;

    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(pk);
        address treasury = vm.envOr("TREASURY", deployer);
        uint16 feeBps = uint16(vm.envOr("FEE_BPS", uint256(50)));
        address token = vm.envOr("TUSD8", DEFAULT_TUSD8);

        vm.startBroadcast(pk);

        PayeeRegistry registry = new PayeeRegistry();
        InvoiceRouter router = new InvoiceRouter(token, treasury, feeBps);

        vm.stopBroadcast();

        console.log("chainId       :", block.chainid);
        console.log("deployer      :", deployer);
        console.log("treasury      :", treasury);
        console.log("feeBps        :", feeBps);
        console.log("token         :", token);
        console.log("PayeeRegistry :", address(registry));
        console.log("InvoiceRouter :", address(router));
    }
}
