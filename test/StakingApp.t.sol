// SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;

import "../lib/openzeppelin-contracts/contracts/access/Ownable.sol";
import "../lib/forge-std/src/Test.sol";
import "../src/StakingApp.sol";
import "../src/StakingToken.sol";

contract StakingAppTest is Test {
    StakingApp stakingApp;
    StakingToken stakingToken;

    address owner_ = vm.addr(1); // Owner (admin) of StakingApp
    address random_ = vm.addr(2); // Any user that is not the owner

    function setUp() public {
        stakingToken = new StakingToken("Alvee", "ALV");
        stakingApp = new StakingApp(address(stakingToken), owner_, 1 days); // Staking period of 1 day
    }

    // ---------------------------------------------------------------
    // changeStakingPeriod
    // ---------------------------------------------------------------

    function testChangeStakingPeriodWithoutAdmin() external {
        uint256 newStakingPeriod = 2;
        vm.expectRevert(); // Only the owner can change the period
        stakingApp.changeStakingPeriod(newStakingPeriod);
    }

    function testChangeStakingPeriodAdmin() external {
        vm.startPrank(owner_);

        uint256 stakingPeriodBefore = stakingApp.stakingPeriod(); // Period before the change
        uint256 newStakingPeriod = 2;
        stakingApp.changeStakingPeriod(newStakingPeriod);

        assert(newStakingPeriod != stakingPeriodBefore); // The new value is really different
        assert(stakingApp.stakingPeriod() == newStakingPeriod); // The contract stored the new value
        vm.stopPrank();
    }

    // ---------------------------------------------------------------
    // receive
    // ---------------------------------------------------------------

    function testOwnerFundsContract() external {
        vm.startPrank(owner_);
        uint256 balanceBefore = address(stakingApp).balance; // Contract ETH before funding
        uint256 value_ = 1 ether;
        vm.deal(owner_, value_); // Give the owner ETH to send
        (bool success,) = address(stakingApp).call{value: value_}(""); // Send ETH through receive()

        require(success, "Failed transaction");

        uint256 balanceAfter = address(stakingApp).balance; // Contract ETH after funding

        assert(balanceAfter - value_ == balanceBefore); // The contract received exactly value_

        vm.stopPrank();
    }

    // ---------------------------------------------------------------
    // depositToken
    // ---------------------------------------------------------------

    function testDepositTokenZeroAmount() external {
        vm.startPrank(owner_);
        uint256 amount = 0;

        vm.expectRevert("Deposit amount must be greater than zero"); // Zero deposits must revert
        stakingApp.depositToken(amount);
        vm.stopPrank();
    }

    function testDepositToken() external {
        vm.startPrank(owner_);

        uint256 amountDeposited = 5;
        deal(address(stakingToken), owner_, 200); // Give the user tokens to stake

        (uint256 balanceBefore,,) = stakingApp.stakers(owner_); // Staked balance before the deposit

        stakingToken.approve(address(stakingApp), amountDeposited); // Allow the contract to take the tokens
        stakingApp.depositToken(amountDeposited);

        (uint256 balanceAfter,,) = stakingApp.stakers(owner_); // Staked balance after the deposit

        assert(balanceAfter - balanceBefore == amountDeposited); // The staked balance grew by the deposit

        vm.stopPrank();
    }



    function testFuzzDepositToken(uint256 _amount) external {
        vm.assume( _amount > 0 && _amount < 200); // Limit the fuzzing range to avoid extreme values

        vm.startPrank(owner_);

        deal(address(stakingToken), owner_, 200); // Give the user tokens to stake


        (uint256 balanceBefore,,) = stakingApp.stakers(owner_); // Staked balance before the deposit

        stakingToken.approve(address(stakingApp), _amount); // Allow the contract to take the tokens
        stakingApp.depositToken(_amount);

        (uint256 balanceAfter,,) = stakingApp.stakers(owner_); // Staked balance after the deposit

        assert(balanceAfter - balanceBefore == _amount); // The staked balance grew by the deposit


        vm.stopPrank();
    }

    // ---------------------------------------------------------------
    // withdrawToken
    // ---------------------------------------------------------------

    function testWithdrawBeforeStakingPeriod() external {
        vm.startPrank(owner_);

        uint256 amountDeposited = 5;
        deal(address(stakingToken), owner_, 200);

        stakingToken.approve(address(stakingApp), amountDeposited);
        stakingApp.depositToken(amountDeposited);

        uint256 depositTimestamp = block.timestamp;

        vm.warp(depositTimestamp + 0.5 days); // Only half of the 1 day period has passed

        vm.expectRevert("Staking period has not ended"); // Tokens are still locked
        stakingApp.withdrawToken(amountDeposited);

        vm.stopPrank();
    }

    function testWithdrawMoreThanStaked() external {
        vm.startPrank(owner_);

        uint256 amountDeposited = 5;
        deal(address(stakingToken), owner_, 200, true);

        stakingToken.approve(address(stakingApp), amountDeposited);
        stakingApp.depositToken(amountDeposited);

        uint256 depositTimestamp = block.timestamp;

        vm.warp(depositTimestamp + 2 days); // Staking period already passed

        uint256 amountToWithdraw = 10; // More than the 5 staked

        vm.expectRevert("Insufficient staked balance");
        stakingApp.withdrawToken(amountToWithdraw);

        vm.stopPrank();
    }

    function testWithdrawZeroAmount() external {
        vm.startPrank(owner_);

        uint256 amountDeposited = 5;
        deal(address(stakingToken), owner_, 200, true);

        stakingToken.approve(address(stakingApp), amountDeposited);
        stakingApp.depositToken(amountDeposited);

        uint256 depositTimestamp = block.timestamp;

        vm.warp(depositTimestamp + 2 days); // Staking period already passed

        uint256 amountToWithdraw = 0;

        vm.expectRevert("Withdrawal amount must be greater than zero"); // Zero withdrawals must revert
        stakingApp.withdrawToken(amountToWithdraw);

        vm.stopPrank();
    }

    function testWithdrawCorrectly() external {
        vm.startPrank(owner_);

        uint256 amountDeposited = 5 ether;
        deal(address(stakingToken), owner_, 200 ether, true);

        stakingToken.approve(address(stakingApp), amountDeposited);
        stakingApp.depositToken(amountDeposited);

        (uint256 balanceBeforeWithdraw,,) = stakingApp.stakers(owner_); // Staked balance before withdrawing

        uint256 depositTimestamp = block.timestamp;

        vm.warp(depositTimestamp + 2 days); // Staking period already passed

        uint256 amountToWithdraw = 3 ether;

        stakingApp.withdrawToken(amountToWithdraw);

        (uint256 balanceAfterWithdraw,,) = stakingApp.stakers(owner_); // Staked balance after withdrawing

        assert(balanceAfterWithdraw + amountToWithdraw == balanceBeforeWithdraw); // Balance dropped by the withdrawn amount

        vm.stopPrank();
    }


      function testFuzzWithdrawCorrectly( uint256 _amount) external {
        vm.startPrank(owner_);

        uint256 amountDeposited = 5 ether;
        deal(address(stakingToken), owner_, 200 ether, true);

        stakingToken.approve(address(stakingApp), amountDeposited);
        stakingApp.depositToken(amountDeposited);

        (uint256 balanceBeforeWithdraw,,) = stakingApp.stakers(owner_); // Staked balance before withdrawing

        uint256 depositTimestamp = block.timestamp;

        vm.warp(depositTimestamp + 2 days); // Staking period already passed

        vm.assume(_amount > 0 && _amount <= balanceBeforeWithdraw); // Limit the fuzzing range to avoid extreme values

        uint256 amountToWithdraw = _amount;

        stakingApp.withdrawToken(amountToWithdraw);

        (uint256 balanceAfterWithdraw,,) = stakingApp.stakers(owner_); // Staked balance after withdrawing

        assert(balanceAfterWithdraw + amountToWithdraw == balanceBeforeWithdraw); // Balance dropped by the withdrawn amount

        vm.stopPrank();
    }

    // ---------------------------------------------------------------
    // claimReward
    // ---------------------------------------------------------------

    function testClaimRewards() external {
        vm.startPrank(owner_);

        uint256 amountDeposited = 5 ether;
        deal(address(stakingToken), owner_, 200 ether, true);
        vm.deal(owner_, 50 ether);

        (bool success,) = address(stakingApp).call{value: 5 ether}(""); // Fund the contract to pay rewards
        require(success);

        stakingToken.approve(address(stakingApp), amountDeposited);
        stakingApp.depositToken(amountDeposited);

        (uint256 balanceBeforeWithdraw,,) = stakingApp.stakers(owner_);

        uint256 depositTimestamp = block.timestamp;

        vm.warp(depositTimestamp + 2 days); // Let 2 days of rewards accumulate

        uint256 amountToWithdraw = 3 ether;

        stakingApp.withdrawToken(amountToWithdraw); // Withdrawing also stores the rewards earned so far

        (uint256 balanceAfterWithdraw,,) = stakingApp.stakers(owner_);

        assert(balanceAfterWithdraw + amountToWithdraw == balanceBeforeWithdraw);

        (,, uint256 rewardsBefore) = stakingApp.stakers(owner_); // Rewards stored before claiming

        // 5 tokens staked for 2 days
        assertEq(rewardsBefore, 5 ether * stakingApp.REWARD_PER_TOKEN() * 2 days / (1e18 * 1 days));

        uint256 balanceContract = address(stakingApp).balance; // Contract ETH before claiming
        uint256 balanceUser = address(owner_).balance; // User ETH before claiming
        stakingApp.claimReward();

        (,, uint256 rewardsAfter) = stakingApp.stakers(owner_); // Rewards stored after claiming
        uint256 balanceContractAfter = address(stakingApp).balance;
        uint256 balanceUserAfter = address(owner_).balance;

        assertEq(rewardsAfter, 0); // Rewards were reset
        assert(balanceContract - rewardsBefore == balanceContractAfter); // The contract paid the rewards
        assert(balanceUser + rewardsBefore == balanceUserAfter); // The user received the rewards

        vm.stopPrank();
    }


     function testFuzzClaimRewards(uint256 _amount, uint256 _daysStaked) external {

       _amount = bound(_amount, 1 ether, 200 ether);
    _daysStaked = bound(_daysStaked, 1, 29);

        vm.startPrank(owner_);

        uint256 amountDeposited = _amount;
        deal(address(stakingToken), owner_, 200 ether, true);
        vm.deal(owner_, 50 ether);

        (bool success,) = address(stakingApp).call{value: 5 ether}(""); // Fund the contract to pay rewards
        require(success);

        stakingToken.approve(address(stakingApp), amountDeposited);
        stakingApp.depositToken(amountDeposited);

        (uint256 balanceBeforeWithdraw,,) = stakingApp.stakers(owner_);

        uint256 depositTimestamp = block.timestamp;

        uint256 daysStaked = _daysStaked;
        vm.warp(depositTimestamp + daysStaked * 1 days); // Let rewards accumulate for the specified number of days

        uint256 amountToWithdraw = _amount;

        stakingApp.withdrawToken(amountToWithdraw); // Withdrawing also stores the rewards earned so far

        (uint256 balanceAfterWithdraw,,) = stakingApp.stakers(owner_);

        assert(balanceAfterWithdraw + amountToWithdraw == balanceBeforeWithdraw);

        (,, uint256 rewardsBefore) = stakingApp.stakers(owner_); // Rewards stored before claiming

        // 5 tokens staked for _daysStaked days
        assertEq(rewardsBefore, amountDeposited * stakingApp.REWARD_PER_TOKEN() * daysStaked * 1 days / (1e18 * 1 days));

        uint256 balanceContract = address(stakingApp).balance; // Contract ETH before claiming
        uint256 balanceUser = address(owner_).balance; // User ETH before claiming
        stakingApp.claimReward();

        (,, uint256 rewardsAfter) = stakingApp.stakers(owner_); // Rewards stored after claiming
        uint256 balanceContractAfter = address(stakingApp).balance;
        uint256 balanceUserAfter = address(owner_).balance;

        assertEq(rewardsAfter, 0); // Rewards were reset
        assert(balanceContract - rewardsBefore == balanceContractAfter); // The contract paid the rewards
        assert(balanceUser + rewardsBefore == balanceUserAfter); // The user received the rewards

        vm.stopPrank();
    }

    function testClaimRewardsWithNoRewards() external {
        vm.startPrank(owner_);

        uint256 amountDeposited = 5 ether;
        deal(address(stakingToken), owner_, 200 ether, true);

        vm.deal(owner_, 50 ether);

        (bool success,) = address(stakingApp).call{value: 5 ether}("");
        require(success);

        stakingToken.approve(address(stakingApp), amountDeposited);
        stakingApp.depositToken(amountDeposited);

        // No time has passed since the deposit, so there are no rewards yet
        vm.expectRevert("No rewards available");
        stakingApp.claimReward();

        vm.stopPrank();
    }

    // ---------------------------------------------------------------
    // withdrawBalance
    // ---------------------------------------------------------------

    function testWithdrawBalanceZero() external {
        vm.startPrank(owner_);

        vm.deal(owner_, 200 ether);

        (bool success,) = address(stakingApp).call{value: 5 ether}("");
        require(success);

        vm.expectRevert("Withdrawal amount must be greater than zero"); // Zero withdrawals must revert
        stakingApp.withdrawBalance(0);

        vm.stopPrank();
    }

    function testWithdrawBalanceMoreThanDeposited() external {
        vm.startPrank(owner_);

        vm.deal(owner_, 200 ether);

        (bool success,) = address(stakingApp).call{value: 5 ether}(""); // The contract only holds 5 ETH
        require(success);

        vm.expectRevert("Insufficient contract balance");
        stakingApp.withdrawBalance(340 ether);

        vm.stopPrank();
    }

    function testWithdrawBalanceNoAdmin() external {
        // The owner funds the contract
        vm.deal(owner_, 5 ether);
        vm.prank(owner_);
        (bool success,) = address(stakingApp).call{value: 5 ether}("");
        require(success);

        // A user who is not the owner tries to withdraw it
        vm.prank(random_);
        vm.expectRevert();
        stakingApp.withdrawBalance(1 ether);
    }

    function testWithdrawBalanceExactly() external {
        vm.startPrank(owner_);

        vm.deal(owner_, 200 ether);

        (bool success,) = address(stakingApp).call{value: 5 ether}("");
        require(success);

        uint256 balanceWalletBefore = address(owner_).balance; // Owner ETH before withdrawing
        uint256 balanceContractBefore = address(stakingApp).balance; // Contract ETH before withdrawing
        uint256 amountWithdrawn = 2 ether;

        stakingApp.withdrawBalance(amountWithdrawn);

        uint256 balanceWalletAfter = address(owner_).balance;
        uint256 balanceContractAfter = address(stakingApp).balance;

        assert(balanceWalletBefore + amountWithdrawn == balanceWalletAfter); // The owner received the ETH
        assert(balanceContractBefore - amountWithdrawn == balanceContractAfter); // The contract sent the ETH

        vm.stopPrank();
    }
}
