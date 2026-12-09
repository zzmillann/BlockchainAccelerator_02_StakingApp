// SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;

import "../lib/openzeppelin-contracts/contracts/access/Ownable.sol";
import "../lib/forge-std/src/Test.sol";
import "../src/StakingApp.sol";
import "../src/StakingToken.sol";

contract StakingAppTest is Test {
    StakingApp stakingapp;
    StakingToken stakingtoken;

    address owner_ = vm.addr(1);

    function setUp() public {
        stakingtoken = new StakingToken("Alvee", "ALV");
        stakingapp = new StakingApp(address(stakingtoken), owner_, 1 days);
    }

    function test_changeStakingPeriodWithoutAdmin() external {
        uint256 newStakingPeriod = 2;
        vm.expectRevert();
        stakingapp.changeStakingPeriod(newStakingPeriod);
    }

    function test_changeStakingPeriodAdmin() external {
        vm.startPrank(owner_);

        uint256 stakingPeriodBefore = stakingapp.stakingPeriod();
        uint256 newStakingPeriod = 2;
        stakingapp.changeStakingPeriod(newStakingPeriod);

        assert(newStakingPeriod != stakingPeriodBefore);
        assert(stakingapp.stakingPeriod() == newStakingPeriod);
        vm.stopPrank();
    }

    function test_insertBalanceInsideContract() external {
        vm.startPrank(owner_);
        uint256 balanceBefore = address(stakingapp).balance;
        uint256 value_ = 1 ether;
        vm.deal(owner_, value_);
        (bool success,) = address(stakingapp).call{value: value_}("");

        require(success, "failed transaciton");

        uint256 balanceAfter = address(stakingapp).balance;

        assert(balanceAfter - value_ == balanceBefore);

        vm.stopPrank();
    }

    function testDepositTokenLessZero() external {
        vm.startPrank(owner_);
        uint256 amount = 0;

        vm.expectRevert("La cantidad a depositar debe ser mayor que cero");
        stakingapp.depositToken(amount);
        vm.stopPrank();
    }

    function testDepositToken() external {
        vm.startPrank(owner_);

        uint256 _amountDeposited = 5;
        deal(address(stakingtoken), owner_, 200);

        (uint256 balanceBefore,,) = stakingapp.stakers(owner_);

        stakingtoken.approve(address(stakingapp), _amountDeposited);
        stakingapp.depositToken(_amountDeposited);

        (uint256 balanceAfter,,) = stakingapp.stakers(owner_);

        assert(balanceAfter - balanceBefore == _amountDeposited);

        vm.stopPrank();
    }

    function testWithDrawWithNoTime() external {
        vm.startPrank(owner_);

        uint256 _amountDeposited = 5;
        deal(address(stakingtoken), owner_, 200);

        stakingtoken.approve(address(stakingapp), _amountDeposited);
        stakingapp.depositToken(_amountDeposited);

        uint256 timeStampJustDeposited = block.timestamp;

        vm.warp(timeStampJustDeposited + 0.5 days);

        vm.expectRevert("Aun no ha pasado el periodo de staking");
        stakingapp.withdrawToken(_amountDeposited);

        vm.stopPrank();
    }

    function testWithDrawWithNoBalance() external {
        vm.startPrank(owner_);

        uint256 _amountDeposited = 5;
        deal(address(stakingtoken), owner_, 200, true);

        stakingtoken.approve(address(stakingapp), _amountDeposited);
        stakingapp.depositToken(_amountDeposited);

        uint256 timeStampJustDeposited = block.timestamp;

        vm.warp(timeStampJustDeposited + 2 days);

        uint256 amountToWithdraw = 10;

        vm.expectRevert("No tienes suficientes tokens depositados");
        stakingapp.withdrawToken(amountToWithdraw);

        vm.stopPrank();
    }

    function testWithDrawWithBalanceZero() external {
        vm.startPrank(owner_);

        uint256 _amountDeposited = 5;
        deal(address(stakingtoken), owner_, 200, true);

        stakingtoken.approve(address(stakingapp), _amountDeposited);
        stakingapp.depositToken(_amountDeposited);

        uint256 timeStampJustDeposited = block.timestamp;

        vm.warp(timeStampJustDeposited + 2 days);

        uint256 amountToWithdraw = 0;

        vm.expectRevert("No puedes retirar cantidades nulas");
        stakingapp.withdrawToken(amountToWithdraw);

        vm.stopPrank();
    }

    function testWithdrawCorrectly() external {
        vm.startPrank(owner_);

        uint256 _amountDeposited = 5 ether;
        deal(address(stakingtoken), owner_, 200 ether, true);

        stakingtoken.approve(address(stakingapp), _amountDeposited);
        stakingapp.depositToken(_amountDeposited);

        (uint256 balanceBeforeWithdraw,,) = stakingapp.stakers(owner_);

        uint256 timeStampJustDeposited = block.timestamp;

        vm.warp(timeStampJustDeposited + 2 days);

        uint256 amountToWithdraw = 3 ether;

        stakingapp.withdrawToken(amountToWithdraw);

        (uint256 balanceAfterWithdraw,,) = stakingapp.stakers(owner_);

        assert(balanceAfterWithdraw + amountToWithdraw == balanceBeforeWithdraw);

        vm.stopPrank();
    }


    function testClaimRewards () external {

        vm.startPrank(owner_);


        uint256 _amountDeposited = 5 ether;
        deal(address(stakingtoken), owner_, 200 ether, true);
        vm.deal(owner_, 50 ether);

        (bool success , ) = address(stakingapp).call{value : 5 ether}("");
        require(success);

        stakingtoken.approve(address(stakingapp), _amountDeposited);
        stakingapp.depositToken(_amountDeposited);

        (uint256 balanceBeforeWithdraw,,) = stakingapp.stakers(owner_);

        uint256 timeStampJustDeposited = block.timestamp;

        vm.warp(timeStampJustDeposited + 2 days);

        uint256 amountToWithdraw = 3 ether;

        stakingapp.withdrawToken(amountToWithdraw);

        (uint256 balanceAfterWithdraw,,) = stakingapp.stakers(owner_);

        assert(balanceAfterWithdraw + amountToWithdraw == balanceBeforeWithdraw);
 
        (,,uint256 rewards_Before ) = stakingapp.stakers(owner_);

        
        assertEq(rewards_Before, 5 ether * stakingapp.REWARD_PER_TOKEN() * 2 days / (1e18 * 1 days));
        

        uint256 balanceContract = address(stakingapp).balance;
        uint256 balanceUser = address(owner_).balance;
        stakingapp.claimReward();

        (,,uint256 rewards_After ) = stakingapp.stakers(owner_);
        uint256 balanceContractAfter = address(stakingapp).balance;
        uint256 balanceUserAfter = address(owner_).balance;


        assertEq(rewards_After, 0);
        assert(balanceContract - rewards_Before == balanceContractAfter);
        assert(balanceUser + rewards_Before ==  balanceUserAfter );

        vm.stopPrank();

    }
}

