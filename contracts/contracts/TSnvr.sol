// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// Public 1:1 wrapper for confidential SNVR.
/// Starts at supply 0. wrap() locks SNVR and mints tSNVR. unwrap() burns tSNVR and returns SNVR.
/// Exchange scanners can read balances and Transfer amounts. Messenger keeps using private SNVR.
interface ISnvrLike {
    function transfer(address to, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function balanceOf(address account, bytes calldata token) external view returns (uint256);
}

contract TSnvr {
    string public constant name = "Transparent SNVR";
    string public constant symbol = "tSNVR";
    uint8 public constant decimals = 9;

    ISnvrLike public immutable snvr;

    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    event Transfer(address indexed from, address indexed to, uint256 amount);
    event Approval(address indexed owner, address indexed spender, uint256 amount);
    event Wrapped(address indexed account, uint256 amount);
    event Unwrapped(address indexed account, uint256 amount);

    error ZeroAmount();
    error InsufficientBalance();
    error InsufficientAllowance();
    error BackingShort();

    constructor(address snvr_) {
        require(snvr_ != address(0), "snvr");
        snvr = ISnvrLike(snvr_);
    }

    /// Confidential SNVR locked in this contract. Uses the wrapper as reader of its own balance.
    function lockedSnvr() public view returns (uint256) {
        return snvr.balanceOf(address(this), "");
    }

    function wrap(uint256 amount) external {
        if (amount == 0) revert ZeroAmount();
        require(snvr.transferFrom(msg.sender, address(this), amount), "pull");
        _mint(msg.sender, amount);
        _assertBacked();
        emit Wrapped(msg.sender, amount);
    }

    function unwrap(uint256 amount) external {
        if (amount == 0) revert ZeroAmount();
        _burn(msg.sender, amount);
        require(snvr.transfer(msg.sender, amount), "push");
        _assertBacked();
        emit Unwrapped(msg.sender, amount);
    }

    function approve(address spender, uint256 amount) external returns (bool) {
        allowance[msg.sender][spender] = amount;
        emit Approval(msg.sender, spender, amount);
        return true;
    }

    function transfer(address to, uint256 amount) external returns (bool) {
        _transfer(msg.sender, to, amount);
        return true;
    }

    function transferFrom(address from, address to, uint256 amount) external returns (bool) {
        uint256 allowed = allowance[from][msg.sender];
        if (allowed < amount) revert InsufficientAllowance();
        if (allowed != type(uint256).max) {
            allowance[from][msg.sender] = allowed - amount;
        }
        _transfer(from, to, amount);
        return true;
    }

    function _assertBacked() internal view {
        if (lockedSnvr() < totalSupply) revert BackingShort();
    }

    function _mint(address to, uint256 amount) internal {
        totalSupply += amount;
        balanceOf[to] += amount;
        emit Transfer(address(0), to, amount);
    }

    function _burn(address from, uint256 amount) internal {
        uint256 bal = balanceOf[from];
        if (bal < amount) revert InsufficientBalance();
        balanceOf[from] = bal - amount;
        totalSupply -= amount;
        emit Transfer(from, address(0), amount);
    }

    function _transfer(address from, address to, uint256 amount) internal {
        require(to != address(0), "zero");
        uint256 bal = balanceOf[from];
        if (bal < amount) revert InsufficientBalance();
        balanceOf[from] = bal - amount;
        balanceOf[to] += amount;
        emit Transfer(from, to, amount);
    }
}
