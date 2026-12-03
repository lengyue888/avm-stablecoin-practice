// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/**
 * @title  PayeeRegistry
 * @notice 链上收款方注册表：地址 -> 权威名称。
 * @dev    Confirmation of Payee 的事实源。模糊匹配与置信度计算在链下完成，
 *         链上只保存"谁的名字是什么"，保证不可篡改、可审计。
 *         仅 admin（平台）可登记，对应现实中"完成 KYC 的商户才会被收录"。
 */
contract PayeeRegistry {
    struct Payee {
        string name;
        bool   active;
        uint64 updatedAt;
    }

    uint256 public constant MAX_NAME_LENGTH = 128;

    address public admin;

    mapping(address => Payee) private _payees;

    event PayeeRegistered(address indexed payout, string name);
    event PayeeUpdated(address indexed payout, string name);
    event PayeeDeactivated(address indexed payout);
    event PayeeReactivated(address indexed payout);
    event AdminTransferred(address indexed previousAdmin, address indexed newAdmin);

    error NotAdmin();
    error ZeroAddress();
    error EmptyName();
    error NameTooLong();
    error AlreadyRegistered();
    error NotRegistered();
    error AlreadyActive();
    error AlreadyInactive();
    error LengthMismatch();
    error InvalidEntry(uint256 index);

    modifier onlyAdmin() {
        if (msg.sender != admin) revert NotAdmin();
        _;
    }

    constructor() {
        admin = msg.sender;
        emit AdminTransferred(address(0), msg.sender);
    }

    /// @notice 登记一个收款方。已停用的地址可被重新登记。
    function register(address payout, string calldata name) external onlyAdmin {
        _validate(payout, name);
        if (_payees[payout].active) revert AlreadyRegistered();
        _payees[payout] = Payee({
            name: name,
            active: true,
            updatedAt: uint64(block.timestamp)
        });
        emit PayeeRegistered(payout, name);
    }

    /// @notice 批量登记，用于初始化与演示造数。已激活的条目会被跳过（幂等友好）。
    function registerBatch(
        address[] calldata payouts,
        string[] calldata names
    ) external onlyAdmin {
        if (payouts.length != names.length) revert LengthMismatch();

        for (uint256 i = 0; i < payouts.length; ++i) {
            address payout = payouts[i];
            string calldata name = names[i];

            if (payout == address(0)) revert InvalidEntry(i);
            if (bytes(name).length == 0) revert InvalidEntry(i);
            if (bytes(name).length > MAX_NAME_LENGTH) revert InvalidEntry(i);
            if (_payees[payout].active) continue;

            _payees[payout] = Payee({
                name: name,
                active: true,
                updatedAt: uint64(block.timestamp)
            });
            emit PayeeRegistered(payout, name);
        }
    }

    /// @notice 更新已登记收款方的名称（例如企业更名）。
    function update(address payout, string calldata name) external onlyAdmin {
        Payee storage p = _payees[payout];
        if (!p.active) revert NotRegistered();
        if (bytes(name).length == 0) revert EmptyName();
        if (bytes(name).length > MAX_NAME_LENGTH) revert NameTooLong();

        p.name = name;
        p.updatedAt = uint64(block.timestamp);
        emit PayeeUpdated(payout, name);
    }

    /// @notice 停用（例如商户被风控冻结）。历史记录保留，仅标记失效。
    function deactivate(address payout) external onlyAdmin {
        Payee storage p = _payees[payout];
        if (!p.active) revert AlreadyInactive();
        p.active = false;
        p.updatedAt = uint64(block.timestamp);
        emit PayeeDeactivated(payout);
    }

    function reactivate(address payout) external onlyAdmin {
        Payee storage p = _payees[payout];
        if (p.active) revert AlreadyActive();
        if (bytes(p.name).length == 0) revert NotRegistered();
        p.active = true;
        p.updatedAt = uint64(block.timestamp);
        emit PayeeReactivated(payout);
    }

    /// @notice CoP 核验的链上入口：返回权威名称与是否有效。
    function resolve(address payout)
        external
        view
        returns (string memory name, bool active)
    {
        Payee storage p = _payees[payout];
        return (p.name, p.active);
    }

    function getPayee(address payout) external view returns (Payee memory) {
        return _payees[payout];
    }

    function isRegistered(address payout) external view returns (bool) {
        return _payees[payout].active && bytes(_payees[payout].name).length > 0;
    }

    function transferAdmin(address newAdmin) external onlyAdmin {
        if (newAdmin == address(0)) revert ZeroAddress();
        address previous = admin;
        admin = newAdmin;
        emit AdminTransferred(previous, newAdmin);
    }

    function _validate(address payout, string calldata name) private pure {
        if (payout == address(0)) revert ZeroAddress();
        if (bytes(name).length == 0) revert EmptyName();
        if (bytes(name).length > MAX_NAME_LENGTH) revert NameTooLong();
    }
}
