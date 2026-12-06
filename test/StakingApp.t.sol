// SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;

import "../lib/openzeppelin-contracts/contracts/access/Ownable.sol";
import "../lib/forge-std/src/Test.sol";
import "../src/StakingApp.sol";
import "../src/StakingToken.sol";

contract StakingAppTest is Test {
    StakingApp stakingapp;
    StakingToken stakingtoken;

    address  owner_ = vm.addr(1);

    function setUp() public {
        
        stakingtoken = new StakingToken("Alvee","ALV");
        stakingapp = new StakingApp(address(stakingtoken), owner_ , 1 days);
    }


    function test_changeStakingPeriodWithoutAdmin () external {


        uint256 newStakingPeriod = 2;
        vm.expectRevert();
        stakingapp.changeStakingPeriod(newStakingPeriod);

    }


        function test_changeStakingPeriodAdmin () external  {

        vm.startPrank(owner_);

        uint256 stakingPeriodBefore = stakingapp.stakingPeriod();
        uint256 newStakingPeriod = 2;
        stakingapp.changeStakingPeriod(newStakingPeriod);

        assert(newStakingPeriod != stakingPeriodBefore   );
        assert(stakingapp.stakingPeriod() == newStakingPeriod);
        vm.stopPrank();

    }
}
