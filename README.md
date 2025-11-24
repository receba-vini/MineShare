# MineShare

An AMM (Automated Market Maker) that tokenizes Bitcoin mining rewards, providing liquidity and derivatives linked to the underlying hashrate and STX.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

MineShare is a decentralized finance (DeFi) protocol built on the Stacks blockchain that bridges Bitcoin mining rewards with the STX ecosystem. The protocol enables users to:

- Trade tokenized hashrate for STX through an AMM
- Provide liquidity and earn fees
- Create and exercise hashrate derivatives (options)
- Receive mining reward distributions

The contract implements a constant product market maker (x * y = k) formula for swaps, similar to Uniswap, with a 0.3% swap fee.

## Features

### Liquidity Pool Management
- Initialize pools with STX and hashrate tokens
- Add and remove liquidity proportionally
- Receive LP tokens representing pool share
- Automatic LP token calculation using square root formula

### Token Swapping
- Swap STX for hashrate tokens
- Swap hashrate tokens for STX
- Slippage protection with minimum output parameters
- 0.3% swap fee (30 basis points)

### Derivatives Trading
- Create call and put options on hashrate
- Customizable strike price and expiry
- Premium calculation based on intrinsic and time value
- Exercise profitable options before expiry

### Mining Rewards Distribution
- Owner-controlled reward distribution
- Track individual user rewards
- Mint hashrate tokens as rewards

### Oracle Integration
- Price oracle for hashrate valuation
- Owner-updatable price feed
- Used for derivative pricing and exercise

## Technical Specifications

| Specification | Value |
|---------------|-------|
| Blockchain | Stacks |
| Language | Clarity 3 |
| Epoch | Latest |
| Swap Fee | 0.3% (30 basis points) |
| Fee Denominator | 10,000 |
| Max Derivatives per User | 20 |

### Token Definitions

| Token | Type | Purpose |
|-------|------|---------|
| `hashrate-token` | Fungible Token | Represents tokenized mining hashrate |
| `lp-token` | Fungible Token | Represents liquidity provider shares |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-owner-only` | Caller is not the contract owner |
| u101 | `err-insufficient-balance` | Insufficient token balance |
| u102 | `err-invalid-amount` | Invalid amount (zero or negative) |
| u103 | `err-pool-empty` | Pool has no liquidity |
| u104 | `err-slippage-exceeded` | Output below minimum specified |
| u105 | `err-zero-liquidity` | LP supply is zero |
| u106 | `err-transfer-failed` | Token transfer failed |
| u107 | `err-already-initialized` | Pool already initialized |
| u108 | `err-not-initialized` | Pool not yet initialized |
| u109 | `err-invalid-oracle` | Invalid oracle data |
| u110 | `err-derivative-expired` | Derivative has expired |
| u111 | `err-derivative-not-found` | Derivative ID not found |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Stacks Wallet](https://www.hiro.so/wallet)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-username/MineShare.git
cd MineShare
```

2. Install Clarinet dependencies:
```bash
cd MineShare_contract
clarinet install
```

3. Run tests:
```bash
clarinet test
```

4. Start local development console:
```bash
clarinet console
```

## Usage Examples

### Initialize the Pool (Owner Only)

Initialize the AMM pool with initial liquidity:

```clarity
(contract-call? .MineShare initialize-pool u1000000000 u1000000)
;; Initializes pool with 1000 STX and 1,000,000 hashrate tokens
```

### Add Liquidity

Add liquidity to the pool and receive LP tokens:

```clarity
(contract-call? .MineShare add-liquidity u100000000)
;; Adds 100 STX worth of liquidity
;; Returns: number of LP tokens minted
```

### Remove Liquidity

Withdraw your liquidity by burning LP tokens:

```clarity
(contract-call? .MineShare remove-liquidity u50000)
;; Burns 50,000 LP tokens
;; Returns: {stx: uint, hashrate: uint} amounts withdrawn
```

### Swap STX for Hashrate

Trade STX for hashrate tokens with slippage protection:

```clarity
(contract-call? .MineShare swap-stx-for-hashrate u10000000 u9000)
;; Swaps 10 STX for hashrate tokens
;; Minimum output: 9,000 hashrate tokens
;; Returns: actual hashrate tokens received
```

### Swap Hashrate for STX

Trade hashrate tokens for STX:

```clarity
(contract-call? .MineShare swap-hashrate-for-stx u10000 u9000000)
;; Swaps 10,000 hashrate tokens for STX
;; Minimum output: 9 STX
;; Returns: actual STX received
```

### Create a Derivative

Create a call or put option on hashrate:

```clarity
(contract-call? .MineShare create-derivative u1000 u1200000 u1440 true)
;; Creates a call option for 1,000 hashrate units
;; Strike price: 1,200,000 micro-STX
;; Expiry: 1,440 blocks (~10 days)
;; is-call: true (call option)
;; Returns: derivative ID
```

### Exercise a Derivative

Exercise a profitable option:

```clarity
(contract-call? .MineShare exercise-derivative u0)
;; Exercises derivative with ID 0
;; Returns: profit amount in STX (u0 if not profitable)
```

### Query Pool Information

```clarity
(contract-call? .MineShare get-pool-info)
;; Returns: {stx-balance, hashrate-balance, lp-supply, is-initialized}

(contract-call? .MineShare get-exchange-rate)
;; Returns: STX per hashrate token (scaled by 1,000,000)

(contract-call? .MineShare get-lp-balance 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Returns: LP token balance for the specified user
```

## Contract Functions

### Public Functions

#### Pool Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `initialize-pool` | `stx-amount: uint, hashrate-amount: uint` | Initialize pool with initial liquidity (owner only) |
| `add-liquidity` | `stx-amount: uint` | Add liquidity and receive LP tokens |
| `remove-liquidity` | `lp-amount: uint` | Burn LP tokens and withdraw liquidity |

#### Swapping

| Function | Parameters | Description |
|----------|------------|-------------|
| `swap-stx-for-hashrate` | `stx-amount: uint, min-hashrate-out: uint` | Swap STX for hashrate tokens |
| `swap-hashrate-for-stx` | `hashrate-amount: uint, min-stx-out: uint` | Swap hashrate tokens for STX |

#### Derivatives

| Function | Parameters | Description |
|----------|------------|-------------|
| `create-derivative` | `hashrate-amount: uint, strike-price: uint, blocks-until-expiry: uint, is-call: bool` | Create a call or put option |
| `exercise-derivative` | `derivative-id: uint` | Exercise a derivative for profit |

#### Admin Functions (Owner Only)

| Function | Parameters | Description |
|----------|------------|-------------|
| `deposit-mining-rewards` | `recipient: principal, amount: uint` | Distribute mining rewards to users |
| `update-oracle-price` | `new-price: uint` | Update hashrate price oracle |
| `withdraw-protocol-fees` | None | Withdraw accumulated protocol fees |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-pool-info` | None | Pool state tuple |
| `get-exchange-rate` | None | STX per hashrate (scaled) |
| `get-lp-balance` | `user: principal` | LP token balance |
| `get-mining-rewards` | `user: principal` | Accumulated rewards |
| `get-derivative` | `derivative-id: uint` | Derivative details |
| `get-user-derivatives` | `user: principal` | List of user's derivative IDs |
| `get-oracle-price` | None | Current oracle price |
| `get-protocol-fees` | None | Accumulated protocol fees |
| `get-swap-stx-to-hashrate-output` | `stx-amount: uint` | Preview swap output |
| `get-swap-hashrate-to-stx-output` | `hashrate-amount: uint` | Preview swap output |

## Deployment Guide

### Testnet Deployment

1. Configure your Stacks wallet with testnet STX from the [faucet](https://explorer.stacks.co/sandbox/faucet)

2. Update `Clarinet.toml` if needed:
```toml
[project]
name = 'MineShare_contract'

[contracts.MineShare]
path = 'contracts/MineShare.clar'
clarity_version = 3
epoch = 'latest'
```

3. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

4. Or deploy via Stacks Explorer:
   - Navigate to [Stacks Explorer Sandbox](https://explorer.stacks.co/sandbox/deploy)
   - Connect your wallet
   - Paste the contract code
   - Deploy to testnet

### Mainnet Deployment

1. Ensure thorough testing on testnet

2. Generate mainnet deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Review the deployment plan carefully

4. Apply deployment:
```bash
clarinet deployments apply --mainnet
```

### Post-Deployment Setup

1. Initialize the pool with initial liquidity:
```clarity
(contract-call? .MineShare initialize-pool u<initial-stx> u<initial-hashrate>)
```

2. Set the initial oracle price:
```clarity
(contract-call? .MineShare update-oracle-price u<price-in-micro-stx>)
```

3. Verify pool state:
```clarity
(contract-call? .MineShare get-pool-info)
```

## Security Notes

### Access Control

- **Owner Functions**: `initialize-pool`, `deposit-mining-rewards`, `update-oracle-price`, and `withdraw-protocol-fees` are restricted to the contract owner (deployer)
- The contract owner is set at deployment time and cannot be changed

### Slippage Protection

- All swap functions include minimum output parameters to protect against front-running and price manipulation
- Always specify reasonable slippage tolerance in production

### Derivative Risks

- Derivatives can only be exercised by their owner
- Options expire after the specified block height
- Users are limited to 20 active derivatives
- Expired derivatives cannot be exercised

### Oracle Dependency

- The hashrate price oracle is centrally controlled by the contract owner
- Derivative pricing and exercise depend on accurate oracle data
- Consider implementing a decentralized oracle solution for production

### Liquidity Risks

- Removing all liquidity may result in rounding losses
- Low liquidity pools have higher slippage
- LP tokens represent proportional ownership, not fixed amounts

### Smart Contract Risks

- This contract has not been audited
- Test thoroughly on testnet before mainnet deployment
- Consider professional security audit for production use

### Best Practices

1. **For Liquidity Providers**:
   - Monitor impermanent loss
   - Diversify across multiple pools
   - Understand the constant product formula

2. **For Traders**:
   - Always use slippage protection
   - Check pool liquidity before large trades
   - Preview swap outputs before executing

3. **For Derivative Users**:
   - Understand option mechanics (calls vs puts)
   - Monitor expiry blocks
   - Calculate break-even prices including premium

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Disclaimer

This software is provided "as is" without warranty of any kind. Use at your own risk. The authors are not responsible for any financial losses incurred through the use of this protocol.
