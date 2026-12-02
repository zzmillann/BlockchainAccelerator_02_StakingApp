# Staking App

A time-based ERC-20 staking protocol built with **Solidity** and **Foundry**.
Users stake tokens, accrue ETH rewards proportionally to the amount staked and the time elapsed, and can withdraw their position once the lock-up period has passed.

> ⚠️ **Educational project — not audited.** Do not use with real funds.

---

## Table of Contents

- [Overview](#overview)
- [Architecture](#architecture)
- [Reward Model](#reward-model)
- [Contract API](#contract-api)
- [Getting Started](#getting-started)
- [Testing](#testing)
- [Deployment](#deployment)
- [Security Considerations](#security-considerations)
- [Roadmap](#roadmap)
- [License](#license)

---

## Overview

| Feature | Description |
|---|---|
| **Staking** | Deposit any amount of the staking token at any time. |
| **Rewards** | Rewards accrue every second and are paid in ETH. |
| **Lock-up period** | Withdrawals are only allowed after a configurable staking period. |
| **Partial withdrawals** | Users can withdraw all or part of their staked balance. |
| **Owner controls** | The owner funds the reward pool, adjusts the staking period and manages contract ETH. |

---

## Architecture

```
src/
├── StakingApp.sol     # Core staking logic: deposits, withdrawals, reward accounting
└── StakingToken.sol   # ERC-20 token used for staking

test/
├── StakingApp.t.sol   # Unit and fuzz tests for the staking logic
└── StakingToken.t.sol # Tests for the ERC-20 token
```

**Dependencies**

- [OpenZeppelin Contracts](https://github.com/OpenZeppelin/openzeppelin-contracts): `ERC20`, `IERC20`, `Ownable`
- [forge-std](https://github.com/foundry-rs/forge-std): testing utilities

Each staker's position is stored in a single struct:

```solidity
struct Staker {
    uint256 balance;         // Tokens currently staked
    uint256 lastDepositTime; // Timestamp of the last reward update
    uint256 rewards;         // Accrued, unclaimed rewards (in wei)
}
```

---

## Reward Model

Rewards are calculated continuously using the following formula:

```
reward = balance × REWARD_PER_TOKEN × elapsedTime / (1e18 × 1 day)
```

- `REWARD_PER_TOKEN` = `0.00001 ether`: reward per staked token per day.
- `balance` is expressed in the token's smallest unit (18 decimals), hence the division by `1e18`.
- All multiplications are performed **before** the division to avoid precision loss from integer truncation.

Rewards are checkpointed through an internal `_updateReward()` call **before every balance change** (deposit, withdrawal, claim). This guarantees that each time interval is rewarded using the balance that was actually staked during it.

### Example

| Action | Time | Staked | Reward for the interval | Accrued |
|---|---|---|---|---|
| Deposit 100 tokens | t = 0 | 100 | 0 | 0 |
| Deposit 100 tokens | t + 5 h | 200 | 100 × 0.00001 × 5/24 = **0.000208333 ETH** | 0.000208333 ETH |
| Claim rewards | t + 35 h | 200 | 200 × 0.00001 × 30/24 = **0.0025 ETH** | **0.002708333 ETH** |

---

## Contract API

### User functions

| Function | Description |
|---|---|
| `depositToken(uint256 amount)` | Stakes `amount` tokens. Requires prior `approve` on the staking token. |
| `withdrawToken(uint256 amount)` | Withdraws `amount` staked tokens once the staking period has elapsed. |
| `claimReward()` | Transfers all accrued ETH rewards to the caller. |

### Owner functions

| Function | Description |
|---|---|
| `changeStakingPeriod(uint256 newPeriod)` | Updates the minimum lock-up period. |
| `receive()` | Funds the contract with ETH to pay rewards. |
| `withdrawBalance(uint256 amount)` | Withdraws ETH from the contract. |

### Events

`DepositTokens` · `WithdrawTokens` · `ClaimReward` · `ChangeStakingPeriod`

---

## Getting Started

### Prerequisites

- [Foundry](https://book.getfoundry.sh/getting-started/installation)

### Installation

```bash
git clone --recursive https://github.com/<your-username>/BlockchainAccelerator_02_StakingApp.git
cd BlockchainAccelerator_02_StakingApp
forge build
```

> If you cloned without `--recursive`, run `git submodule update --init --recursive` to fetch the dependencies.

---

## Testing

The test suite combines **unit tests** and **fuzz tests**, using Foundry cheatcodes such as `vm.warp`, `vm.prank` and `vm.expectRevert` to simulate time and different users.

```bash
forge test            # Run all tests
forge test -vvv       # Verbose output with traces
forge test --gas-report
forge coverage        # Coverage report
```

Covered scenarios include:

- Deposits, full and partial withdrawals
- Reward accrual across multiple deposit intervals
- Lock-up period enforcement
- Access control on owner-only functions
- Expected reverts on invalid inputs

---

## Deployment

| Network | Contract | Address |
|---|---|---|
| Sepolia | StakingToken | `<deployed-address>` |
| Sepolia | StakingApp | `<deployed-address>` |

Constructor parameters for `StakingApp`:

| Parameter | Description |
|---|---|
| `_addressToken` | Address of the ERC-20 staking token |
| `_owner` | Initial owner of the contract |
| `_stakingPeriod` | Lock-up period in seconds (e.g. `86400` for one day) |

---

## Security Considerations

- **Checks-Effects-Interactions:** state is updated before any external call (e.g. rewards are reset before ETH is sent in `claimReward`).
- **Reward checkpointing:** rewards are settled before every balance change to prevent over- or under-payment.
- **Lock-up reset:** every deposit or withdrawal resets the lock-up timer for the entire position. This is a deliberate design choice.
- **Reward solvency:** rewards are paid from the contract's ETH balance, which must be funded by the owner. Claims revert if the balance is insufficient.


---

## License

This project is licensed under the [MIT License](LICENSE).