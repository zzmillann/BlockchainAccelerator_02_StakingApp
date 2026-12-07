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

    function  test_insertBalanceInsideContract () external {

        vm.startPrank(owner_);
        uint256 balanceBefore = address(stakingapp).balance;
        uint256 value_ = 1 ether;
        vm.deal(owner_ , value_);
        (bool success , ) = address(stakingapp).call{value : value_ } ("");
        

        require(success, "failed transaciton");

        uint256 balanceAfter = address(stakingapp).balance;


        assert(balanceAfter - value_ == balanceBefore);

        vm.stopPrank();
    }



    function testDepositTokenLessZero () external {

        uint256 amount = 0;

        vm.expectRevert("La cantidad a depositar debe ser mayor que cero");
        stakingapp.depositToken(amount);

    } 


    function testDepositToken () external {

        vm.startPrank(owner_);

        uint256 _amountDeposited = 5;
        deal(address(stakingtoken), owner_ , 200  );


        (uint256 balanceBefore , ,) = stakingapp.stakers(owner_);

        stakingtoken.approve(address(stakingapp), _amountDeposited);
        stakingapp.depositToken(_amountDeposited);

        (uint256 balanceAfter , ,) = stakingapp.stakers(owner_);

        assert(balanceAfter - balanceBefore == _amountDeposited);


        vm.stopPrank();
    }
}


