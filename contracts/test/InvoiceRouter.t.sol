// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {InvoiceRouter} from "../src/InvoiceRouter.sol";
import {PayeeRegistry} from "../src/PayeeRegistry.sol";

/// @dev 最小 ERC-20，只实现被测合约用到的 transferFrom / approve。
contract MockERC20 {
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    function mint(address to, uint256 amount) external {
        balanceOf[to] += amount;
    }

    function approve(address spender, uint256 amount) external returns (bool) {
        allowance[msg.sender][spender] = amount;
        return true;
    }

    /// @dev 故意用"返回 false"而不是 revert，用来验证 InvoiceRouter 对失败返回值的处理。
    function transferFrom(address from, address to, uint256 amount) external returns (bool) {
        if (balanceOf[from] < amount) return false;
        if (allowance[from][msg.sender] < amount) return false;

        balanceOf[from] -= amount;
        allowance[from][msg.sender] -= amount;
        balanceOf[to] += amount;
        return true;
    }
}

contract InvoiceRouterTest is Test {
    MockERC20 internal token;
    InvoiceRouter internal router;
    PayeeRegistry internal registry;

    address internal treasury = address(0xBEEF);
    address internal merchant = address(0xA11CE);
    address internal payer = address(0xB0B);
    address internal stranger = address(0xBAD);

    bytes32 internal constant INV = keccak256("INV-2026-0012");
    uint256 internal constant AMOUNT = 125_000_000; // 125.000000 tUSD8 (6 decimals)
    uint16 internal constant FEE_BPS = 50;          // 0.5%

    function setUp() public {
        token = new MockERC20();
        router = new InvoiceRouter(address(token), treasury, FEE_BPS);
        registry = new PayeeRegistry();

        token.mint(payer, 1e18);

        vm.prank(payer);
        token.approve(address(router), type(uint256).max);
    }

    // ---------------------------------------------------------------
    // 开票
    // ---------------------------------------------------------------

    function test_OpenInvoice() public {
        _open(INV, AMOUNT);

        InvoiceRouter.Invoice memory inv = router.getInvoice(INV);
        assertEq(inv.merchant, merchant);
        assertEq(inv.amountDue, AMOUNT);
        assertEq(inv.paid, 0);
        assertEq(uint8(inv.status), uint8(InvoiceRouter.Status.Open));
        assertTrue(router.isOpen(INV));
    }

    function test_OpenInvoice_RevertsForStranger() public {
        vm.prank(stranger);
        vm.expectRevert(InvoiceRouter.NotAuthorized.selector);
        router.openInvoice(INV, merchant, AMOUNT);
    }

    function test_OpenInvoice_RevertsOnDuplicate() public {
        _open(INV, AMOUNT);

        vm.prank(merchant);
        vm.expectRevert(InvoiceRouter.InvoiceExists.selector);
        router.openInvoice(INV, merchant, AMOUNT);
    }

    function test_OpenInvoice_RevertsOnZeroAmount() public {
        vm.prank(merchant);
        vm.expectRevert(InvoiceRouter.InvalidAmount.selector);
        router.openInvoice(INV, merchant, 0);
    }

    // ---------------------------------------------------------------
    // 支付
    // ---------------------------------------------------------------

    function test_Pay_SplitsFee() public {
        _open(INV, AMOUNT);
        vm.prank(payer);
        router.pay(INV, AMOUNT);

        uint256 expectedFee = (AMOUNT * FEE_BPS) / 10_000;
        assertEq(token.balanceOf(treasury), expectedFee);
        assertEq(token.balanceOf(merchant), AMOUNT - expectedFee);
        assertEq(uint8(router.getInvoice(INV).status), uint8(InvoiceRouter.Status.Paid));
    }

    /// @notice 核心不变量：手续费向下取整，余数归商户，两边合计精确等于支付额。
    function test_Pay_RoundingRemainderGoesToMerchant() public {
        uint256 odd = 1_000_001;
        bytes32 id = keccak256("ODD");

        _open(id, odd);
        vm.prank(payer);
        router.pay(id, odd);

        uint256 expectedFee = (odd * FEE_BPS) / 10_000; // 5000
        assertEq(token.balanceOf(treasury), expectedFee);
        assertEq(token.balanceOf(merchant), odd - expectedFee);
        assertEq(token.balanceOf(treasury) + token.balanceOf(merchant), odd);
    }

    function test_Pay_RevertsOnPartial() public {
        _open(INV, AMOUNT);

        vm.prank(payer);
        vm.expectRevert(
            abi.encodeWithSelector(InvoiceRouter.AmountMismatch.selector, AMOUNT, AMOUNT - 1)
        );
        router.pay(INV, AMOUNT - 1);
    }

    function test_Pay_RevertsOnOverpay() public {
        _open(INV, AMOUNT);

        vm.prank(payer);
        vm.expectRevert(
            abi.encodeWithSelector(InvoiceRouter.AmountMismatch.selector, AMOUNT, AMOUNT + 1)
        );
        router.pay(INV, AMOUNT + 1);
    }

    function test_Pay_RevertsOnDoublePayment() public {
        _open(INV, AMOUNT);

        vm.prank(payer);
        router.pay(INV, AMOUNT);

        vm.prank(payer);
        vm.expectRevert(InvoiceRouter.InvoiceNotOpen.selector);
        router.pay(INV, AMOUNT);

        // 账本层面：商户只应收到一次
        assertEq(token.balanceOf(merchant), AMOUNT - (AMOUNT * FEE_BPS) / 10_000);
    }

    function test_Pay_RevertsWhenCancelled() public {
        _open(INV, AMOUNT);

        vm.prank(merchant);
        router.cancelInvoice(INV);

        vm.prank(payer);
        vm.expectRevert(InvoiceRouter.InvoiceNotOpen.selector);
        router.pay(INV, AMOUNT);
    }

    function test_Pay_RevertsWhenInvoiceNotFound() public {
        vm.prank(payer);
        vm.expectRevert(InvoiceRouter.InvoiceNotFound.selector);
        router.pay(keccak256("NOPE"), AMOUNT);
    }

    function test_Pay_RevertsOnInsufficientAllowance() public {
        _open(INV, AMOUNT);

        vm.prank(stranger);
        token.approve(address(router), 0);

        vm.prank(stranger);
        token.mint(stranger, AMOUNT);

        vm.prank(stranger);
        vm.expectRevert(InvoiceRouter.TransferFailed.selector);
        router.pay(INV, AMOUNT);
    }

    function test_Pay_WithZeroFee() public {
        vm.prank(address(this));
        router.setFeeBps(0);

        _open(INV, AMOUNT);
        vm.prank(payer);
        router.pay(INV, AMOUNT);

        assertEq(token.balanceOf(treasury), 0);
        assertEq(token.balanceOf(merchant), AMOUNT);
    }

    // ---------------------------------------------------------------
    // 取消
    // ---------------------------------------------------------------

    function test_Cancel_RevertsForStranger() public {
        _open(INV, AMOUNT);

        vm.prank(stranger);
        vm.expectRevert(InvoiceRouter.NotAuthorized.selector);
        router.cancelInvoice(INV);
    }

    // ---------------------------------------------------------------
    // 预览
    // ---------------------------------------------------------------

    function test_PreviewPayment_MatchesActual() public {
        _open(INV, AMOUNT);

        (uint256 fee, uint256 merchantAmount) = router.previewPayment(AMOUNT);
        assertEq(fee + merchantAmount, AMOUNT);

        vm.prank(payer);
        router.pay(INV, AMOUNT);

        assertEq(token.balanceOf(treasury), fee);
        assertEq(token.balanceOf(merchant), merchantAmount);
    }

    // ---------------------------------------------------------------
    // Fuzz：守恒
    // ---------------------------------------------------------------

    function testFuzz_Pay_Conservation(uint256 amount) public {
        amount = bound(amount, 1, 1e15);

        bytes32 id = keccak256(abi.encodePacked("FUZZ", amount));
        _open(id, amount);

        vm.prank(payer);
        router.pay(id, amount);

        uint256 expectedFee = (amount * FEE_BPS) / 10_000;
        assertEq(token.balanceOf(treasury), expectedFee);
        assertEq(token.balanceOf(merchant), amount - expectedFee);
        assertEq(token.balanceOf(treasury) + token.balanceOf(merchant), amount);
    }

    // ---------------------------------------------------------------
    // helper
    // ---------------------------------------------------------------

    function _open(bytes32 id, uint256 amount) internal {
        vm.prank(merchant);
        router.openInvoice(id, merchant, amount);
    }
}

contract PayeeRegistryTest is Test {
    PayeeRegistry internal registry;

    address internal merchant = address(0xA11CE);
    string internal constant NAME = unicode"深圳前海供应链有限公司";

    function setUp() public {
        registry = new PayeeRegistry();
    }

    function test_RegisterAndResolve() public {
        registry.register(merchant, NAME);

        (string memory name, bool active) = registry.resolve(merchant);
        assertEq(name, NAME);
        assertTrue(active);
        assertTrue(registry.isRegistered(merchant));
    }

    function test_Register_RevertsForNonAdmin() public {
        vm.prank(address(0xBAD));
        vm.expectRevert(PayeeRegistry.NotAdmin.selector);
        registry.register(merchant, NAME);
    }

    function test_Register_RevertsOnDuplicateActive() public {
        registry.register(merchant, NAME);

        vm.expectRevert(PayeeRegistry.AlreadyRegistered.selector);
        registry.register(merchant, NAME);
    }

    function test_Deactivate_ThenResolveInactive() public {
        registry.register(merchant, NAME);
        registry.deactivate(merchant);

        (, bool active) = registry.resolve(merchant);
        assertFalse(active);
        assertFalse(registry.isRegistered(merchant));
    }

    function test_RegisterBatch_SkipsExisting() public {
        registry.register(merchant, NAME);

        address[] memory payouts = new address[](2);
        string[] memory names = new string[](2);
        payouts[0] = merchant;
        names[0] = NAME;
        payouts[1] = address(0xCAFE);
        names[1] = unicode"上海某某贸易有限公司";

        registry.registerBatch(payouts, names);

        (, bool active) = registry.resolve(address(0xCAFE));
        assertTrue(active);
        assertEq(registry.getPayee(merchant).name, NAME);
    }

    function test_Update_ChangesName() public {
        registry.register(merchant, NAME);
        registry.update(merchant, unicode"深圳前海供应链股份有限公司");

        (string memory name,) = registry.resolve(merchant);
        assertEq(name, unicode"深圳前海供应链股份有限公司");
    }
}
