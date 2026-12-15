<div align="center">

# Staking App

**Stake ERC-20 tokens. Earn ETH every second.**

[![CI](https://github.com/zzmillann/BlockchainAccelerator_02_StakingApp/actions/workflows/test.yml/badge.svg)](https://github.com/zzmillann/BlockchainAccelerator_02_StakingApp/actions/workflows/test.yml)
![Coverage](https://img.shields.io/badge/line%20coverage-100%25-3fb950)
![Solidity](https://img.shields.io/badge/Solidity-%5E0.8.20-363636?logo=solidity)
![Foundry](https://img.shields.io/badge/Built%20with-Foundry-FFDB1C)
![OpenZeppelin](https://img.shields.io/badge/OpenZeppelin-v5.7.0-4E5EE4?logo=openzeppelin&logoColor=white)
[![License](https://img.shields.io/badge/License-MIT-blue)](LICENSE)

[How it works](#how-it-works) · [Vulnerability fixed](#vulnerability-found-and-fixed) · [Design decisions](#design-decisions) · [Reward model](#reward-model) · [Getting started](#getting-started) · [Security](#security-notes)

</div>

A staking protocol with time-weighted rewards, a configurable lock-up and an ETH reward pool. It is written in Solidity, fuzz tested with Foundry and reviewed with Slither.

| 23 / 23 | 1,280 | 100% | 89% |
|:---:|:---:|:---:|:---:|
| tests passing | randomized fuzz runs | line and function coverage | branch coverage |

> Built as a learning project. It has not been audited and should not hold real funds.

## How it works

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/how-it-works-dark.svg">
  <img alt="Users deposit tokens into StakingApp, accrue ETH every second, withdraw after the lock-up and claim ETH from a reward pool funded by the owner" src="assets/how-it-works-light.svg">
</picture>

1. **Deposit.** The user approves the contract and stakes their tokens.
2. **Accrue.** Rewards grow every second, in proportion to the stake.
3. **Withdraw.** All or part of the stake can leave once the lock-up has passed.
4. **Claim.** Accrued rewards are paid in ETH from the pool funded by the owner.

| Contract | Responsibility |
|---|---|
| [`StakingApp.sol`](src/StakingApp.sol) | Deposits, withdrawals, reward accounting and the ETH reward pool |
| [`StakingToken.sol`](src/StakingToken.sol) | ERC-20 token whose supply is minted and burned by its owner |

## Vulnerability found and fixed

An earlier version had 22 passing tests and 100% line coverage, and it could still be drained when used with certain ERC-20 tokens.

| | |
|---|---|
| **Cause** | `depositToken` ignored the result of `transferFrom`. Some ERC-20 tokens return `false` on failure instead of reverting. |
| **Impact** | With such a token, an attacker could record a deposit without paying, wait for the lock-up and withdraw tokens that belonged to other users. |
| **Found with** | Slither (`unchecked-transfer`), then confirmed with a working exploit in Foundry. |
| **Fix** | OpenZeppelin's `SafeERC20`, which reverts when a transfer fails. |
| **Regression test** | [`StakingAttack.t.sol`](test/StakingAttack.t.sol) fails if the fix is removed. |

The bundled `StakingToken` was never affected, because OpenZeppelin's ERC-20 reverts on failure. Coverage shows which lines were executed, not whether they are safe.

## Design decisions

| Decision | Why it matters |
|---|---|
| **Lazy reward accounting** | Rewards are calculated only when a user interacts. There are no loops or scheduled jobs, so the cost of a call does not grow with the number of stakers. |
| **Settle, then change the balance** | Each interval is paid on the balance that was staked during it. Depositing late cannot earn rewards for the past. |
| **Stakes and rewards in different assets** | Stakes are tokens and rewards are ETH. An empty reward pool never blocks a withdrawal. |
| **Effects before interactions** | Stored rewards are zeroed before ETH is sent, so a reentrant claim finds nothing left to take. |
| **Checked token transfers** | `SafeERC20` supports tokens that return `false`, and tokens that return nothing. |
| **Multiply before dividing** | Integer division truncates, so it is done once, at the end. |

### Gas

Highest cost seen in the test suite, from `forge test --gas-report` with the default compiler settings:

| `depositToken` | `withdrawToken` | `claimReward` |
|:---:|:---:|:---:|
| 106,004 | 83,396 | 36,129 |

## Reward model

```
reward = balance × REWARD_PER_TOKEN × elapsedSeconds / (1e18 × 1 day)
```

`REWARD_PER_TOKEN` is `0.00001 ether`: each whole token earns 0.00001 ETH per day. The formula assumes a token with 18 decimals, and it multiplies before dividing to limit truncation.

Rewards are settled by `_updateReward()` **before** any balance change. Without that step, a new deposit would also earn rewards for the time before it was made.

| Time | Action | Balance after | Earned since last action | Total accrued |
|---|---|---|---|---|
| 0 h | Deposit 100 tokens | 100 | 0 | 0 |
| 5 h | Deposit 100 tokens | 200 | 100 × 0.00001 × 5/24 = 0.000208 ETH | 0.000208 ETH |
| 35 h | Claim | 200 | 200 × 0.00001 × 30/24 = 0.0025 ETH | **0.002708 ETH** |

## Contract interface

| Function | Access | Description |
|---|---|---|
| `depositToken(uint256 amount)` | Anyone | Stakes tokens. Requires a prior `approve`. |
| `withdrawToken(uint256 amount)` | Stakers | Returns all or part of the stake after the lock-up. |
| `claimReward()` | Stakers | Pays all accrued rewards in ETH. |
| `stakers(address)` | View | Returns the balance, the last update time and the stored rewards. |
| `changeStakingPeriod(uint256 period)` | Owner | Sets the lock-up period, in seconds. |
| `withdrawBalance(uint256 amount)` | Owner | Withdraws ETH from the reward pool. |
| `receive()` | Owner | Funds the reward pool. |

Events: `DepositTokens`, `WithdrawTokens`, `ClaimReward`, `ChangeStakingPeriod`.

## Getting started

You need [Foundry](https://getfoundry.sh).

```bash
git clone --recursive https://github.com/zzmillann/BlockchainAccelerator_02_StakingApp.git
cd BlockchainAccelerator_02_StakingApp
forge build
forge test
```

### Run the full flow locally

Start a local chain with `anvil`, then run the following in a second Bash terminal:

```bash
export ETH_RPC_URL=http://127.0.0.1:8545
export ME=0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266   # first Anvil account

# Deploy both contracts, with a lock-up of one day
forge create src/StakingToken.sol:StakingToken --broadcast --unlocked --from $ME \
  --constructor-args "Staking Token" STK
export TOKEN=<address printed above>

forge create src/StakingApp.sol:StakingApp --broadcast --unlocked --from $ME \
  --constructor-args $TOKEN $ME 86400
export APP=<address printed above>

# Fund the reward pool, then stake 100 tokens
cast send --unlocked --from $ME $APP --value 1ether
cast send --unlocked --from $ME $TOKEN "mint(uint256)" 100ether
cast send --unlocked --from $ME $TOKEN "approve(address,uint256)" $APP 100ether
cast send --unlocked --from $ME $APP "depositToken(uint256)" 100ether

# Move one day forward, then withdraw and claim
cast rpc evm_increaseTime 86400 && cast rpc evm_mine
cast send --unlocked --from $ME $APP "withdrawToken(uint256)" 100ether
cast send --unlocked --from $ME $APP "claimReward()"

cast balance $APP --ether   # about 0.999: 0.001 ETH was paid out as rewards
```

## Testing

```bash
forge test -vvv            # with traces
forge test --gas-report    # gas per function
forge coverage             # coverage report
```

| Type | Tests | What it checks |
|---|:---:|---|
| **Unit** | 17 | Deposits, withdrawals, claims, access control and reverts on invalid input |
| **Fuzz** | 5 | Deposits, withdrawals, rewards, minting and burning, with 256 random inputs each |
| **Regression** | 1 | A deposit that was not paid for is rejected |

The reward fuzz test varies both the amount and the number of days staked, and compares the result with the formula.

GitHub Actions checks formatting, builds the contracts and runs the tests on every push.

## Security notes

**What the design protects against**

- **Reentrancy on claims:** stored rewards are set to zero before ETH is sent (checks-effects-interactions).
- **Over- and underpaid rewards:** rewards are settled before every balance change.
- **Unpaid deposits:** token transfers go through `SafeERC20`.
- **Unauthorized access:** admin functions use OpenZeppelin's `Ownable`.

**Static analysis**

Slither went from 17 findings to 9 after the fixes. The remaining ones were reviewed and accepted:

| Finding | Why it is accepted |
|---|---|
| `reentrancy-events` | Only the event is emitted after the external call. Rewards are already zeroed. |
| `timestamp` | Validators can shift a timestamp by seconds, which is not significant for a lock-up measured in days. |
| `low-level-calls` | `call` is the recommended way to send ETH, and its result is checked. |
| `naming-convention` | Parameters use a leading underscore as a matter of style. |

**Known limitations**

- **The owner is trusted.** They can withdraw the reward pool, and a change to the staking period also applies to existing stakes.
- **Rewards are not guaranteed.** Claims revert if the pool does not hold enough ETH.
- **The lock-up timer is shared.** Deposits, partial withdrawals and claims all restart it for the whole position, because the same timestamp tracks rewards and the lock-up.
- **Fee-on-transfer tokens are not supported.** The contract would record more tokens than it receives.

## Next steps

- [ ] Track the lock-up and the reward checkpoint with separate timestamps
- [ ] Add invariant tests for the token and reward accounting
- [ ] Cover the two remaining branches: failed ETH transfers
- [ ] Replace revert strings with custom errors
- [ ] Add a deployment script and a verified testnet deployment

## License

Released under the [MIT License](LICENSE).
