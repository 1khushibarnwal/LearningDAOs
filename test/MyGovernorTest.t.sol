// SPDX-License-Identifier: MIT

pragma solidity ^0.8.27;

import {Test, console} from "forge-std/Test.sol";
import {MyGovernor} from "../src/MyGovernor.sol";
import {VotingToken} from "../src/VotingToken.sol";
import {TimeLock} from "../src/TimeLock.sol";
import {Box} from "../src/Box.sol";

contract MyGovernorTest is Test {
    MyGovernor private myGovernor;
    VotingToken private votingToken;
    TimeLock private timeLock;
    Box private box;

    address private user = makeAddr("user");

    uint256 private constant INITIAL_SUPPLY = 100 ether;
    uint256 private constant MIN_DELAY = 3600; // 1 hour

    address[] private proposers;
    address[] private executors;

    uint256[] private values;
    address[] private targets;
    bytes[] private calldatas;

    function setUp() public {
        votingToken = new VotingToken();
        votingToken.mint(user, INITIAL_SUPPLY);

        vm.startPrank(user);
        votingToken.delegate(user);
        timeLock = new TimeLock(MIN_DELAY, proposers, executors);

        myGovernor = new MyGovernor(votingToken, timeLock);
        bytes32 proposerRole = timeLock.PROPOSER_ROLE();
        bytes32 executorRole = timeLock.EXECUTOR_ROLE();
        bytes32 adminRole = timeLock.DEFAULT_ADMIN_ROLE();

        timeLock.grantRole(proposerRole, address(myGovernor));
        timeLock.grantRole(executorRole, address(0));
        timeLock.revokeRole(adminRole, user);
        vm.stopPrank();

        box = new Box();
        box.transferOwnership(address(timeLock));
    }

    function testCanNotUpdateBoxWithoutGovernance() public {
        vm.prank(user);
        vm.expectRevert();
        box.store(42);
    }

    function testGovernanceUpdatesBox() public {
        uint256 valueToStore = 163;

        string memory description = "Store 163 in the Box";
        bytes memory encodedFunctionCall = abi.encodeWithSignature(
            "store(uint256)",
            valueToStore
        );
        values.push(0);
        targets.push(address(box));
        calldatas.push(encodedFunctionCall);

        // 1. Propose to the DAO
        uint256 proposalId = myGovernor.propose(
            targets,
            values,
            calldatas,
            description
        );

        // View the state
        console.log("Proposal id1: ", uint256(myGovernor.state(proposalId)));

        vm.warp(block.timestamp + myGovernor.getVotingDelay() + 1);
        vm.roll(block.number + myGovernor.getVotingDelay() + 1);

        console.log("Proposal id2: ", uint256(myGovernor.state(proposalId)));

        // 2. Vote
        string memory reason = "I wish it to succeed!";

        uint8 voteWay = 1;
        vm.prank(user);
        myGovernor.castVoteWithReason(proposalId, voteWay, reason); // 1 = for

        vm.warp(block.timestamp + myGovernor.getVotingPeriod() + 1);
        vm.roll(block.number + myGovernor.getVotingPeriod() + 1);

        // 3. Queue the tx
        bytes32 descriptionHash = keccak256(abi.encodePacked(description));
        myGovernor.queue(targets, values, calldatas, descriptionHash);

        vm.warp(block.timestamp + MIN_DELAY + 1);
        vm.roll(block.number + MIN_DELAY + 1);

        // 4. Execute the tx
        myGovernor.execute(targets, values, calldatas, descriptionHash);

        // Check the box value -> FINALLY updated!
        uint256 boxValue = box.getNumber();
        assert(boxValue == valueToStore);
    }
}
