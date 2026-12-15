// SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;

import "../lib/forge-std/src/Test.sol";
import "../src/StakingApp.sol";

// A token that answers "false" instead of reverting when a payment fails
contract QuietToken {
    function transferFrom(address, address, uint256) external pure returns (bool) {
        return false;
    }
}

contract StakingAttackTest is Test {
    function testCannotStakeWithoutPaying() external {
        QuietToken token = new QuietToken();
        StakingApp app = new StakingApp(address(token), address(this), 1 days);
        address thief = makeAddr("thief");

        vm.prank(thief);
        vm.expectRevert(abi.encodeWithSelector(SafeERC20.SafeERC20FailedOperation.selector, address(token)));
        app.depositToken(100 ether); // The thief has no tokens

        (uint256 staked,,) = app.stakers(thief);
        assertEq(staked, 0); // Nothing was written down
    }
}
