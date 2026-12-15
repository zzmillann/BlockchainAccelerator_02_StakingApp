// SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;
import "../lib/openzeppelin-contracts/contracts/token/ERC20/utils/SafeERC20.sol";
import "../lib/openzeppelin-contracts/contracts/access/Ownable.sol";
import "../lib/openzeppelin-contracts/contracts/token/ERC20/ERC20.sol";
import "../lib/openzeppelin-contracts/contracts/token/ERC20/IERC20.sol";

/// @title StakingApp
/// @notice Users stake an ERC20 token and earn ETH rewards proportional to their balance and the time staked.
contract StakingApp is Ownable {

    using SafeERC20 for IERC20;

    // ---------------------------------------------------------------
    // State variables
    // ---------------------------------------------------------------

    uint256 public constant REWARD_PER_TOKEN = 0.00001 ether; // Reward earned per staked token per day

    IERC20 public  immutable addressToken; // ERC20 token accepted for staking
    uint256 public stakingPeriod; // Minimum time tokens must stay staked before they can be withdrawn

    mapping(address => Staker) public stakers; // Staking data of each user

    // ---------------------------------------------------------------
    // Structs
    // ---------------------------------------------------------------

    struct Staker {
        uint256 balance; // Amount of tokens the user has staked
        uint256 lastDepositTime; // Last time the user's rewards were updated (deposit, withdraw or claim)
        uint256 rewards; // Rewards accumulated and not yet claimed
    }

    // ---------------------------------------------------------------
    // Events
    // ---------------------------------------------------------------

    event ChangeStakingPeriod(uint256 NewStakingPeriodAfter);
    event DepositTokens(address indexed from, uint256 amount);
    event WithdrawTokens(address indexed from, uint256 amount);
    event ClaimReward(address indexed from, uint256 amount);

    // ---------------------------------------------------------------
    // Constructor
    // ---------------------------------------------------------------

    constructor(address _addressToken, address _owner, uint256 _stakingPeriod) Ownable(_owner) {
        addressToken = IERC20(_addressToken); // Set the token users will stake
        stakingPeriod = _stakingPeriod; // Set the initial lock period
    }

    // ---------------------------------------------------------------
    // External functions
    // ---------------------------------------------------------------

    /// @notice Stakes `_amount` tokens. The caller must approve this contract first.
    function depositToken(uint256 _amount) external {
        Staker storage s = stakers[msg.sender]; // Load the caller's staking data

        require(_amount > 0, "Deposit amount must be greater than zero"); // Zero deposits are not allowed

        // Settle the rewards earned with the current balance BEFORE adding the new deposit.
        // Example: with 100 tokens staked and a new deposit of 50, the rewards up to now must be
        // calculated on 100 tokens, not on 150. Otherwise the user would earn rewards for time
        // the new tokens were not staked.
        _updateReward();

        s.balance += _amount; // Add the deposit to the user's staked balance
        s.lastDepositTime = block.timestamp; // Restart the timer used for the lock period and rewards

        addressToken.safeTransferFrom(msg.sender, address(this), _amount); // Move the tokens from the user to the contract

        emit DepositTokens(msg.sender, _amount);
    }

    /// @notice Withdraws `_amount` staked tokens once the staking period has passed.
    function withdrawToken(uint256 _amount) external {
        Staker storage s = stakers[msg.sender]; // Load the caller's staking data

        require(block.timestamp - s.lastDepositTime >= stakingPeriod, "Staking period has not ended"); // Tokens are locked until the staking period ends
        require(s.balance >= _amount, "Insufficient staked balance"); // Cannot withdraw more than what is staked
        require(_amount > 0, "Withdrawal amount must be greater than zero"); // Zero withdrawals are not allowed

        // Settle the rewards earned with the current balance BEFORE reducing it.
        // Example: with 100 tokens staked and a withdrawal of 50, the rewards up to now must be
        // calculated on 100 tokens, so the user does not lose what was already earned.
        _updateReward();

        s.balance -= _amount; // Subtract the withdrawn amount from the staked balance

        addressToken.safeTransfer(msg.sender, _amount); // Send the tokens back to the user

        emit WithdrawTokens(msg.sender, _amount);
    }

    /// @notice Pays the caller all accumulated rewards in ETH. Staked tokens stay in the contract.
    function claimReward() external {
        Staker storage s = stakers[msg.sender]; // Load the caller's staking data

        _updateReward(); // Add the rewards earned since the last update before paying out

        require(s.rewards > 0, "No rewards available"); // Nothing to claim

        uint256 rewardAmount = s.rewards; // Cache the amount to pay

        s.rewards = 0; // Reset rewards BEFORE the external call (checks-effects-interactions, prevents reentrancy)

        (bool success,) = msg.sender.call{value: rewardAmount}(""); // Send the rewards in ETH
        require(success, "ETH transfer failed"); // Revert if the receiver rejects the ETH

        emit ClaimReward(msg.sender, rewardAmount);
    }

    /// @notice Lets the owner change the minimum staking period.
    function changeStakingPeriod(uint256 _newStakingPeriod) external onlyOwner {
        stakingPeriod = _newStakingPeriod; // Update the lock period for future withdrawals

        emit ChangeStakingPeriod(_newStakingPeriod);
    }

    /// @notice Lets only the owner fund the contract with ETH to pay rewards.
    receive() external payable onlyOwner {}

    /// @notice Lets the owner withdraw ETH from the contract.
    function withdrawBalance(uint256 _amount) external onlyOwner {
        require(_amount > 0, "Withdrawal amount must be greater than zero"); // Zero withdrawals are not allowed
        require(_amount <= address(this).balance, "Insufficient contract balance"); // Cannot withdraw more ETH than the contract holds

        (bool success,) = msg.sender.call{value: _amount}(""); // Send the ETH to the owner
        require(success, "ETH transfer failed"); // Revert if the receiver rejects the ETH
    }

    // ---------------------------------------------------------------
    // Internal functions
    // ---------------------------------------------------------------

    /// @dev Adds the rewards earned since the last update to the caller's balance of rewards.
    function _updateReward() internal {
        Staker storage s = stakers[msg.sender]; // Load the caller's staking data

        uint256 elapsedTime = block.timestamp - s.lastDepositTime; // Seconds since the last update

        // rewards = balance * reward per token * elapsed days
        // Divided by 1e18 because the balance has 18 decimals, and by 1 days to turn seconds into days.
        s.rewards += s.balance * REWARD_PER_TOKEN * elapsedTime / (1e18 * 1 days);

        s.lastDepositTime = block.timestamp; // Mark rewards as updated up to now
    }
}
