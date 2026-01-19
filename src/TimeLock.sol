// SPDX-License-Identifier: MIT

pragma solidity ^0.8.27;

import {TimelockController} from "@openzeppelin/contracts/governance/TimelockController.sol";
import {MyGovernor} from "../src/MyGovernor.sol";

contract TimeLock is TimelockController {
    MyGovernor public myGovernor;

    /**
     *
     * @param minDelay How long you have to wait before executing
     * @param proposers List of addresses of Proposers
     * @param executors List of addresses of Executors
     *
     */
    constructor(uint256 minDelay, address[] memory proposers, address[] memory executors)
        TimelockController(minDelay, proposers, executors, msg.sender)
    {}
}
