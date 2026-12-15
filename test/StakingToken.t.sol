// SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;

import "../src/StakingToken.sol";

import "../lib/openzeppelin-contracts/contracts/access/Ownable.sol";
import "../lib/forge-std/src/Test.sol";
import "../lib/openzeppelin-contracts/contracts/token/ERC20/IERC20.sol";

contract StakingTokenTest is Test {
    StakingToken stakingToken;
    address randomAddress = makeAddr("Lucia");

    function setUp() public {
        vm.prank(randomAddress); // randomAddress deploys the token, so it becomes the owner
        stakingToken = new StakingToken("AldiaToken", "ATK");
    }

    function testMintsCorrectly() external {
        vm.startPrank(randomAddress);

        uint256 balanceBefore = IERC20(address(stakingToken)).balanceOf(randomAddress); // Token balance before minting

        uint256 amount = 1 ether; // Amount to mint

        stakingToken.mint(amount); // Mint the tokens to the owner

        uint256 balanceAfter = IERC20(address(stakingToken)).balanceOf(randomAddress); // Token balance after minting

        assert(balanceAfter - balanceBefore == amount); // The balance must have grown exactly by the minted amount

        vm.stopPrank();
    }

    function testFuzzMintsCorrectly(uint256 _amount) external {
        vm.assume(_amount > 0 && _amount < 1000 ether); // Limit the fuzzing range to avoid extreme values

        vm.startPrank(randomAddress);

        uint256 balanceBefore = IERC20(address(stakingToken)).balanceOf(randomAddress); // Token balance before minting

        stakingToken.mint(_amount); // Mint the tokens to the owner

        uint256 balanceAfter = IERC20(address(stakingToken)).balanceOf(randomAddress); // Token balance after minting

        assert(balanceAfter - balanceBefore == _amount); // The balance must have grown exactly by the minted amount

        vm.stopPrank();
    }

    

    function testBurnsCorrectly() external {
        vm.startPrank(randomAddress);

        uint256 amountMinted = 1 ether; // Amount to mint first, so there is something to burn

        stakingToken.mint(amountMinted); // Mint the tokens to the owner

        uint256 balanceBefore = IERC20(address(stakingToken)).balanceOf(randomAddress); // Token balance before burning

        uint256 amountBurned = 0.5 ether; // Amount to burn
        stakingToken.burn(amountBurned); // Burn the tokens from the owner

        uint256 balanceAfter = IERC20(address(stakingToken)).balanceOf(randomAddress); // Token balance after burning

        assert(balanceBefore - amountBurned == balanceAfter); // The balance must have dropped exactly by the burned amount

        vm.stopPrank();
    }


    function testFuzzBurnsCorrectly(uint256 _amountMinted, uint256 _amountBurned) external {
        vm.assume(_amountMinted > 0 && _amountMinted < 1000 ether); // Limit the fuzzing range for minting
        vm.assume(_amountBurned > 0 && _amountBurned <= _amountMinted); // Limit the fuzzing range for burning

        vm.startPrank(randomAddress);

        stakingToken.mint(_amountMinted); // Mint the tokens to the owner

        uint256 balanceBefore = IERC20(address(stakingToken)).balanceOf(randomAddress); // Token balance before burning

        stakingToken.burn(_amountBurned); // Burn the tokens from the owner

        uint256 balanceAfter = IERC20(address(stakingToken)).balanceOf(randomAddress); // Token balance after burning

        assert(balanceBefore - _amountBurned == balanceAfter); // The balance must have dropped exactly by the burned amount

        vm.stopPrank();
    }
}
