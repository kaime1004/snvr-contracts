// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface ISnvrToken {
    function transfer(address to, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
}

/// SNVR Privacy Routing V6 = V5 with the ticket amount kept private
/// - Same as V5: deposit(commitment, amount); only depositor claims; payout to hash-bound recipient
/// - commitment = keccak256(abi.encodePacked(nullifier, recipient))
/// - Fee 1% = 0.5% burn + 0.5% ops at deposit; ticket holds claimable 99%
/// - Within cancelWindow (owner-settable), depositor may cancel and reclaim the 99% (fee not refunded)
/// - cancelUntil is frozen on the ticket at deposit (owner later changing window does not shrink old tickets)
/// - NEW: ticketStatus and Cancelled keep the V5 layout but always report amount 0
contract SnvrRoutingV6 {
    ISnvrToken public immutable snvr;
    address public immutable ops;
    address public owner;
    address public constant BURN = 0x000000000000000000000000000000000000dEaD;

    uint256 public constant FEE_BPS = 10_000;
    uint256 public constant ROUTING_FEE_BPS = 100;
    uint256 public constant BURN_SHARE_BPS = 50;

    /// Seconds after deposit during which depositor may cancel. Owner can change for future deposits.
    uint256 public cancelWindow;

    struct Ticket {
        uint256 amount;
        uint256 depositedAt;
        uint256 cancelUntil;
        address depositor;
        bool claimed;
        bool cancelled;
        bool exists;
    }

    mapping(bytes32 => Ticket) private tickets;
    mapping(bytes32 => bool) private nullifierUsed;

    event Deposited(bytes32 indexed commitment, uint256 cancelUntil);
    event Claimed(bytes32 indexed commitment, address indexed depositor, address indexed recipient);
    /// @dev amount is always 0; the field only preserves the V5 event layout.
    event Cancelled(bytes32 indexed commitment, address indexed depositor, uint256 amount);
    event CancelWindowSet(uint256 window);
    event OwnershipTransferred(address indexed previousOwner, address indexed nextOwner);

    error BadTicket();
    error AlreadyClaimed();
    error AlreadyCancelled();
    error AlreadyExists();
    error NullifierUsed();
    error NotDepositor();
    error CancelClosed();
    error NotOwner();
    error BadWindow();

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    /// @param cancelWindow_ initial cancel window in seconds (e.g. 3600 = 1h, 86400 = 24h). 0 = cancel disabled.
    constructor(address snvr_, address ops_, uint256 cancelWindow_) {
        require(snvr_ != address(0) && ops_ != address(0), "zero");
        if (cancelWindow_ > 365 days) revert BadWindow();
        snvr = ISnvrToken(snvr_);
        ops = ops_;
        owner = msg.sender;
        cancelWindow = cancelWindow_;
        emit CancelWindowSet(cancelWindow_);
        emit OwnershipTransferred(address(0), msg.sender);
    }

    function transferOwnership(address nextOwner) external onlyOwner {
        require(nextOwner != address(0), "zero");
        emit OwnershipTransferred(owner, nextOwner);
        owner = nextOwner;
    }

    /// Owner sets cancel window for *future* deposits only (1h, 24h, …). Max 365 days. 0 disables cancel.
    function setCancelWindow(uint256 window_) external onlyOwner {
        if (window_ > 365 days) revert BadWindow();
        cancelWindow = window_;
        emit CancelWindowSet(window_);
    }

    /// @param commitment keccak256(abi.encodePacked(nullifier, recipient)) — recipient not on calldata
    function deposit(bytes32 commitment, uint256 amount) external {
        require(commitment != bytes32(0) && amount > 0, "zero");
        if (tickets[commitment].exists) revert AlreadyExists();
        require(snvr.transferFrom(msg.sender, address(this), amount), "snvr in");
        uint256 fee = (amount * ROUTING_FEE_BPS) / FEE_BPS;
        uint256 burnAmt = (amount * BURN_SHARE_BPS) / FEE_BPS;
        uint256 opsAmt = fee - burnAmt;
        uint256 claimable = amount - fee;
        if (burnAmt > 0) require(snvr.transfer(BURN, burnAmt), "burn");
        if (opsAmt > 0) require(snvr.transfer(ops, opsAmt), "ops");
        uint256 until = cancelWindow == 0 ? 0 : block.timestamp + cancelWindow;
        tickets[commitment] = Ticket({
            amount: claimable,
            depositedAt: block.timestamp,
            cancelUntil: until,
            depositor: msg.sender,
            claimed: false,
            cancelled: false,
            exists: true
        });
        emit Deposited(commitment, until);
    }

    /// Depositor approves payout to the recipient bound in the commitment hash.
    function claim(bytes32 nullifier, address recipient) external {
        require(nullifier != bytes32(0), "zero");
        require(recipient != address(0), "zero recipient");
        if (nullifierUsed[nullifier]) revert NullifierUsed();
        bytes32 commitment = keccak256(abi.encodePacked(nullifier, recipient));
        Ticket storage t = tickets[commitment];
        if (!t.exists) revert BadTicket();
        if (t.claimed) revert AlreadyClaimed();
        if (t.cancelled) revert AlreadyCancelled();
        if (msg.sender != t.depositor) revert NotDepositor();
        nullifierUsed[nullifier] = true;
        t.claimed = true;
        require(snvr.transfer(recipient, t.amount), "snvr out");
        emit Claimed(commitment, msg.sender, recipient);
    }

    /// Depositor cancels before claim and before cancelUntil; refunds claimable 99% to depositor (fee kept).
    function cancel(bytes32 commitment) external {
        Ticket storage t = tickets[commitment];
        if (!t.exists) revert BadTicket();
        if (t.claimed) revert AlreadyClaimed();
        if (t.cancelled) revert AlreadyCancelled();
        if (msg.sender != t.depositor) revert NotDepositor();
        if (t.cancelUntil == 0 || block.timestamp > t.cancelUntil) revert CancelClosed();
        t.cancelled = true;
        uint256 amt = t.amount;
        require(snvr.transfer(msg.sender, amt), "snvr refund");
        emit Cancelled(commitment, msg.sender, 0);
    }

    /// @dev amount is always 0; the field only preserves the V5 return layout.
    function ticketStatus(bytes32 commitment)
        external
        view
        returns (
            uint256 amount,
            uint256 depositedAt,
            uint256 cancelUntil,
            bool claimed,
            bool cancelled,
            bool exists
        )
    {
        Ticket storage t = tickets[commitment];
        return (0, t.depositedAt, t.cancelUntil, t.claimed, t.cancelled, t.exists);
    }

    function ticketDepositor(bytes32 commitment) external view returns (address) {
        return tickets[commitment].depositor;
    }

    function isNullifierUsed(bytes32 nullifier) external view returns (bool) {
        return nullifierUsed[nullifier];
    }

    /// True if depositor can still cancel this ticket right now.
    function canCancel(bytes32 commitment) external view returns (bool) {
        Ticket storage t = tickets[commitment];
        if (!t.exists || t.claimed || t.cancelled) return false;
        if (t.cancelUntil == 0) return false;
        return block.timestamp <= t.cancelUntil;
    }
}
