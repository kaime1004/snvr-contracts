// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {SiweAuth} from "@oasisprotocol/sapphire-contracts/contracts/auth/SiweAuth.sol";

/// SNVR confidential token on Oasis Sapphire.
/// Balances are private. Amounts are not in events.
/// Fixed supply: minted once in the constructor. No further minting (matches Secret SNVR enable_mint: false).
/// Read access: the owner's wallet signs (SIWE). SNVR does not create or hold keys.
/// Optional viewer: the owner calls setViewer from their own wallet.
contract SnvrToken is SiweAuth {
    string public constant name = "SNVR";
    string public constant symbol = "SNVR";
    uint8 public constant decimals = 9;

    uint256 private _totalSupply;
    mapping(address => uint256) private _balances;
    mapping(address => mapping(address => uint256)) private _allowances;
    mapping(address => mapping(address => bool)) private _viewers;

    error Unauthorized();
    error InsufficientBalance();
    error InsufficientAllowance();

    event Transfer(address indexed from, address indexed to);
    event Approval(address indexed owner, address indexed spender);
    event ViewerUpdated(address indexed owner, address indexed viewer, bool allowed);

    /// @param domain SIWE domain for messenger login (e.g. app.snvr.org)
    /// @param initialSupply Full fixed supply minted to deployer (raw units, decimals 9)
    constructor(string memory domain, uint256 initialSupply) SiweAuth(domain) {
        require(initialSupply > 0, "zero supply");
        _mint(msg.sender, initialSupply);
    }

    function totalSupply() external view returns (uint256) {
        return _totalSupply;
    }

    function _reader(bytes memory token) internal view returns (address) {
        if (msg.sender != address(0)) {
            return msg.sender;
        }
        return authMsgSender(token);
    }

    function canView(address account, bytes memory token) public view returns (bool) {
        address reader = _reader(token);
        if (reader == address(0)) {
            return false;
        }
        if (reader == account) {
            return true;
        }
        return _viewers[account][reader];
    }

    function balanceOf(address account, bytes memory token) external view returns (uint256) {
        if (!canView(account, token)) {
            revert Unauthorized();
        }
        return _balances[account];
    }

    /// Owner's wallet grants/revokes a viewer. The project never generates this.
    function setViewer(address viewer, bool allowed) external {
        require(viewer != address(0) && viewer != msg.sender, "bad viewer");
        _viewers[msg.sender][viewer] = allowed;
        emit ViewerUpdated(msg.sender, viewer, allowed);
    }

    function isViewer(address account, address viewer) external view returns (bool) {
        return _viewers[account][viewer];
    }

    function transfer(address to, uint256 amount) external returns (bool) {
        _transfer(msg.sender, to, amount);
        return true;
    }

    function approve(address spender, uint256 amount) external returns (bool) {
        _allowances[msg.sender][spender] = amount;
        emit Approval(msg.sender, spender);
        return true;
    }

    function allowance(address owner_, address spender, bytes memory token) external view returns (uint256) {
        address reader = _reader(token);
        if (reader != owner_ && reader != spender && !_viewers[owner_][reader]) {
            revert Unauthorized();
        }
        return _allowances[owner_][spender];
    }

    function transferFrom(address from, address to, uint256 amount) external returns (bool) {
        uint256 allowed = _allowances[from][msg.sender];
        if (allowed < amount) {
            revert InsufficientAllowance();
        }
        if (allowed != type(uint256).max) {
            _allowances[from][msg.sender] = allowed - amount;
        }
        _transfer(from, to, amount);
        return true;
    }

    function _mint(address to, uint256 amount) internal {
        require(to != address(0), "zero");
        _totalSupply += amount;
        _balances[to] += amount;
        emit Transfer(address(0), to);
    }

    function _transfer(address from, address to, uint256 amount) internal {
        require(to != address(0), "zero");
        uint256 bal = _balances[from];
        if (bal < amount) {
            revert InsufficientBalance();
        }
        _balances[from] = bal - amount;
        _balances[to] += amount;
        emit Transfer(from, to);
    }
}
