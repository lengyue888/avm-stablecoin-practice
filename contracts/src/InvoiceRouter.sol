// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IERC20 {
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function balanceOf(address account) external view returns (uint256);
}

/**
 * @title  InvoiceRouter
 * @notice 链上发票与支付路由：开票、全额支付、手续费实时分账、取消。
 * @dev    设计要点：
 *          1. 非托管 —— 资金不经过本合约，付款方直接转给商户与平台。
 *          2. 全额支付 —— 金额不等于 amountDue 直接 revert，杜绝部分付款歧义。
 *          3. 幂等 —— 状态机保证同一 invoiceId 只能付一次。
 *          4. CEI —— 先改状态再外部调用，防重入重复支付。
 */
contract InvoiceRouter {
    enum Status {
        None,
        Open,
        Paid,
        Cancelled
    }

    struct Invoice {
        address merchant;
        uint256 amountDue;
        uint256 paid;
        uint64  openedAt;
        Status  status;
    }

    uint256 public constant BPS_DENOMINATOR = 10_000;
    uint16  public constant MAX_FEE_BPS = 1_000; // 上限 10%

    IERC20  public immutable token;
    address public admin;
    address public treasury;
    uint16  public feeBps;

    mapping(bytes32 => Invoice) private _invoices;

    event InvoiceOpened(bytes32 indexed invoiceId, address indexed merchant, uint256 amountDue);
    event PaymentReceived(
        bytes32 indexed invoiceId,
        address indexed payer,
        address indexed merchant,
        uint256 amount,
        uint256 fee,
        uint256 totalPaid
    );
    event InvoiceCancelled(bytes32 indexed invoiceId);
    event FeeUpdated(uint16 feeBps);
    event TreasuryUpdated(address treasury);
    event AdminTransferred(address indexed previousAdmin, address indexed newAdmin);

    error NotAdmin();
    error NotAuthorized();
    error ZeroAddress();
    error InvalidInvoiceId();
    error InvalidAmount();
    error FeeTooHigh();
    error InvoiceExists();
    error InvoiceNotFound();
    error InvoiceNotOpen();
    error AmountMismatch(uint256 expected, uint256 actual);
    error TransferFailed();

    modifier onlyAdmin() {
        if (msg.sender != admin) revert NotAdmin();
        _;
    }

    constructor(address token_, address treasury_, uint16 feeBps_) {
        if (token_ == address(0)) revert ZeroAddress();
        if (treasury_ == address(0)) revert ZeroAddress();
        if (feeBps_ > MAX_FEE_BPS) revert FeeTooHigh();

        token = IERC20(token_);
        treasury = treasury_;
        feeBps = feeBps_;
        admin = msg.sender;

        emit AdminTransferred(address(0), msg.sender);
        emit TreasuryUpdated(treasury_);
        emit FeeUpdated(feeBps_);
    }

    /**
     * @notice 开票。只有商户本人或平台 admin 可调用。
     * @param  invoiceId 链下生成的唯一 ID，建议 keccak256(invoiceNo, merchantId, createdAt)
     */
    function openInvoice(
        bytes32 invoiceId,
        address merchant,
        uint256 amountDue
    ) external {
        if (invoiceId == bytes32(0)) revert InvalidInvoiceId();
        if (merchant == address(0)) revert ZeroAddress();
        if (amountDue == 0) revert InvalidAmount();
        if (msg.sender != merchant && msg.sender != admin) revert NotAuthorized();
        if (_invoices[invoiceId].status != Status.None) revert InvoiceExists();

        _invoices[invoiceId] = Invoice({
            merchant: merchant,
            amountDue: amountDue,
            paid: 0,
            openedAt: uint64(block.timestamp),
            status: Status.Open
        });

        emit InvoiceOpened(invoiceId, merchant, amountDue);
    }

    /**
     * @notice 全额支付。金额必须等于 amountDue。
     * @dev    手续费向下取整，余数归商户，保证 fee + merchantAmount == amount 恒等。
     */
    function pay(bytes32 invoiceId, uint256 amount) external {
        Invoice storage inv = _invoices[invoiceId];

        if (inv.status == Status.None) revert InvoiceNotFound();
        if (inv.status != Status.Open) revert InvoiceNotOpen();
        if (amount != inv.amountDue) revert AmountMismatch(inv.amountDue, amount);

        uint256 fee = (amount * feeBps) / BPS_DENOMINATOR;
        uint256 merchantAmount = amount - fee;

        // Effects：先落状态，External 调用放到后面（CEI）
        inv.paid = amount;
        inv.status = Status.Paid;

        if (fee > 0) {
            if (!token.transferFrom(msg.sender, treasury, fee)) revert TransferFailed();
        }
        if (merchantAmount > 0) {
            if (!token.transferFrom(msg.sender, inv.merchant, merchantAmount)) revert TransferFailed();
        }

        emit PaymentReceived(invoiceId, msg.sender, inv.merchant, amount, fee, inv.paid);
    }

    /// @notice 取消未支付的发票。已支付不可取消。
    function cancelInvoice(bytes32 invoiceId) external {
        Invoice storage inv = _invoices[invoiceId];

        if (inv.status == Status.None) revert InvoiceNotFound();
        if (inv.status != Status.Open) revert InvoiceNotOpen();
        if (msg.sender != inv.merchant && msg.sender != admin) revert NotAuthorized();

        inv.status = Status.Cancelled;
        emit InvoiceCancelled(invoiceId);
    }

    // ---------------------------------------------------------------
    // Views
    // ---------------------------------------------------------------

    function getInvoice(bytes32 invoiceId) external view returns (Invoice memory) {
        return _invoices[invoiceId];
    }

    function isOpen(bytes32 invoiceId) external view returns (bool) {
        return _invoices[invoiceId].status == Status.Open;
    }

    /// @notice 前端/后端在支付前预览分账结果，避免金额展示不一致。
    function previewPayment(uint256 amount)
        external
        view
        returns (uint256 fee, uint256 merchantAmount)
    {
        fee = (amount * feeBps) / BPS_DENOMINATOR;
        merchantAmount = amount - fee;
    }

    // ---------------------------------------------------------------
    // Admin
    // ---------------------------------------------------------------

    function setFeeBps(uint16 newFeeBps) external onlyAdmin {
        if (newFeeBps > MAX_FEE_BPS) revert FeeTooHigh();
        feeBps = newFeeBps;
        emit FeeUpdated(newFeeBps);
    }

    function setTreasury(address newTreasury) external onlyAdmin {
        if (newTreasury == address(0)) revert ZeroAddress();
        treasury = newTreasury;
        emit TreasuryUpdated(newTreasury);
    }

    function transferAdmin(address newAdmin) external onlyAdmin {
        if (newAdmin == address(0)) revert ZeroAddress();
        address previous = admin;
        admin = newAdmin;
        emit AdminTransferred(previous, newAdmin);
    }
}
