# Staking App

![Solidity](https://img.shields.io/badge/Solidity-%5E0.8.20-363636?logo=solidity)
![Foundry](https://img.shields.io/badge/Built%20with-Foundry-FFDB1C)
![OpenZeppelin](https://img.shields.io/badge/OpenZeppelin-v5.7.0-4E5EE4?logo=openzeppelin&logoColor=white)

A time-based staking protocol written in Solidity. Users lock an ERC-20 token and earn **ETH**, accrued per second in proportion to their stake.

- **Time-weighted rewards.** Every interval is paid on the balance that was actually staked during it.
- **Lock-up period.** Withdrawals open once a configurable staking period has passed.
- **Principal kept separate from rewards.** Stakes are held in tokens and rewards are paid in ETH, so an empty reward pool never blocks a withdrawal.
- **Tested.** 17 unit tests, covering 100% of lines and functions and 89% of branches.

> This is a learning project. It has not been audited and should not hold real funds.

## How it works

```mermaid
sequenceDiagram
    actor Owner
    actor User
    participant App as StakingApp
    participant Token as StakingToken (ERC-20)

    Owner->>App: Send ETH (fund the reward pool)
    User->>Token: approve(StakingApp, amount)
    User->>App: depositToken(amount)
    App->>Token: transferFrom(user, StakingApp, amount)
    Note over User,App: Rewards accrue every second
    User->>App: withdrawToken(amount), after the lock-up
    App->>Token: transfer(user, amount)
    User->>App: claimReward()
    App-->>User: ETH rewards
```

| Contract | Responsibility |
|---|---|
| [`StakingApp.sol`](src/StakingApp.sol) | Deposits, withdrawals, reward accounting and the ETH reward pool |
| [`StakingToken.sol`](src/StakingToken.sol) | ERC-20 token whose supply is minted and burned by its owner |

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

The suite uses Foundry cheatcodes to control time (`vm.warp`), callers (`vm.prank`) and balances (`deal`). It covers:

- deposits, and withdrawals before and after the lock-up
- the exact reward amount, and the ETH moved by a claim
- access control on owner functions
- reverts on zero amounts, on amounts above the balance, and on claims with nothing to pay

GitHub Actions checks formatting, builds the contracts and runs the tests on every push.

## Security notes

**What the design protects against**

- **Reentrancy on claims:** stored rewards are set to zero before ETH is sent (checks-effects-interactions).
- **Over- and underpaid rewards:** rewards are settled before every balance change.
- **Unauthorized access:** admin functions use OpenZeppelin's `Ownable`.

**Known limitations**

- **The owner is trusted.** They can withdraw the reward pool, and a change to the staking period also applies to existing stakes.
- **Rewards are not guaranteed.** Claims revert if the pool does not hold enough ETH.
- **The lock-up timer is shared.** Deposits, partial withdrawals and claims all restart it for the whole position, because the same timestamp tracks rewards and the lock-up.
- **Only standard ERC-20 tokens are supported.** Transfer return values are not checked, and fee-on-transfer tokens would break the accounting.

## Next steps

- [ ] Use `SafeERC20` for token transfers
- [ ] Track the lock-up and the reward checkpoint with separate timestamps
- [ ] Add fuzz and invariant tests for the reward accounting
- [ ] Replace revert strings with custom errors
- [ ] Add a deployment script and a verified testnet deployment

## License

Released under the [MIT License](LICENSE).
