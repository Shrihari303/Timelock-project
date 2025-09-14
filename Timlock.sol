// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

contract Timelock is ReentrancyGuard {
    address public owner;
    uint256 public defaultTimelocker;

    enum Status{Pending, Approved, Denied, Cancelled}

    struct Pending{
        address proposer;
        address to;
        uint256 amount;
        uint createdat;
        uint256 expiredat;
        Status status;
    }

    uint256 public pendingcount;
    mapping(uint256 => Pending) public pendings;

    event Deposit(address indexed from, uint256 amount);
    event Pendingcreated(uint256 indexed id, address indexed proposer, address to, uint256 amount, uint256 expireat);
    event Pendingapproved(uint256 indexed id, address indexed approver);
    event Pendingdenied(uint256 indexed id, address indexed approver);
    event Pendingcancelled(uint256 indexed id, address indexed cancelledby);
    event Withdraw(address indexed to, uint256 amount);

    modifier onlyowner(){
        require(msg.sender ==owner,"you are not the owner");
        _;
    }

    constructor(uint256 _defaultimelock){
        owner = msg.sender;
        defaultTimelocker = _defaultimelock;
        }
    
    receive() external payable {
        emit Deposit(msg.sender, msg.value);
    }

    function createpending(address _to) external payable returns(uint256 id){
        require(msg.value>0,"amount must me greater than 0");
        id = ++pendingcount;
        pendings[id] = Pending({
            proposer: msg.sender,
            to: _to,
            amount: msg.value,
            createdat: block.timestamp,
            expiredat: block.timestamp + defaultTimelocker,
            status: Status.Pending
        });
        emit Pendingcreated(id, msg.sender, _to, msg.value, block.timestamp + defaultTimelocker);
    }

    function approvepending(uint256 _id) external onlyowner nonReentrant {
        Pending storage pending = pendings[_id];
        require(pending.status == Status.Pending, "Pending is not active");
        require(block.timestamp <= pending.expiredat, "Pending has expired");
        pending.status = Status.Approved;
        (bool ok, ) = pending.to.call{value: pending.amount}("");
        require(ok, "eth transfer failed");
        emit Pendingapproved(_id, msg.sender);
        emit Withdraw(pending.to, pending.amount);
    }

    function denyPending(uint256 _id) external onlyowner nonReentrant {
        Pending storage pending = pendings[_id];
        require(pending.status == Status.Pending, "Pending is not active");
        require(block.timestamp <= pending.expiredat, "Pending has expired");
        pending.status = Status.Denied;
        (bool ok, ) = pending.proposer.call{value: pending.amount}("");
        require(ok, "eth transfer failed");
        emit Pendingdenied(_id, msg.sender);
        emit Withdraw(pending.proposer, pending.amount);
    }

    function cancelpending(uint256 _id) external nonReentrant {
        Pending storage pending = pendings[_id];
        require(pending.status == Status.Pending, "Pending is not active");
        require(msg.sender == pending.proposer, "you are not the proposer");
        pending.status = Status.Cancelled;
        (bool ok, ) = pending.proposer.call{value: pending.amount}("");
        require(ok, "eth transfer failed");
        emit Pendingcancelled(_id, msg.sender);
        emit Withdraw(pending.proposer, pending.amount);
    }

    function sweepexpired(uint256 _id) external onlyowner nonReentrant {
        Pending storage pending = pendings[_id];
        require(pending.status == Status.Pending, "Pending is not active");
        require(block.timestamp > pending.expiredat, "Pending has not expired yet");
        pending.status = Status.Cancelled;
        (bool ok, ) = pending.proposer.call{value: pending.amount}("");
        require(ok, "eth transfer failed");
        emit Pendingcancelled(_id, msg.sender);
        emit Withdraw(pending.proposer, pending.amount);
    }

    function getpending(uint256 _id) external view returns(Pending memory){
        return pendings[_id];
    }
         
}