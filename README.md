# L2Shield

Pooled protection for L2 users against rollup contract failures, sequencer exploits, and withdrawal processing vulnerabilities.

## Overview

L2Shield is a decentralized insurance protocol built on the Stacks blockchain using Clarity smart contracts. It provides pooled protection coverage for Layer 2 users who face risks from rollup contract failures, sequencer exploits, and withdrawal processing vulnerabilities. The protocol operates through a community-driven claims approval system where pool contributors vote on submitted claims.

## Features

- **Pooled Insurance Model**: Contributors pool STX tokens to provide coverage for L2 users
- **Risk-Based Premium Calculation**: Premiums are calculated based on coverage amount, L2 protocol risk level, and coverage duration
- **Decentralized Claims Processing**: Pool contributors vote on claims with voting weight proportional to their stake
- **Multi-L2 Support**: Covers multiple Layer 2 protocols with configurable risk levels
- **Flexible Coverage Periods**: Users can purchase coverage for custom durations (minimum 1 week)
- **Transparent On-Chain Operations**: All policies, claims, and votes are recorded on-chain
- **Emergency Pause Mechanism**: Contract owner can pause operations in case of emergencies

## Technical Specifications

### Smart Contract Details

- **Language**: Clarity (Version 3)
- **Blockchain**: Stacks
- **Contract Name**: L2Shield
- **Version**: 1.0.0

### Key Parameters

- **Minimum Coverage Period**: 1,008 blocks (approximately 1 week)
- **Claim Voting Period**: 432 blocks (approximately 3 days)
- **Minimum Pool Contribution**: 1,000,000 micro-STX (1 STX)
- **Risk Levels**: 1-10 scale (higher number indicates higher risk)
- **Base Premium Rate**: 1% of coverage amount

### Data Structures

#### Policies
Stores coverage information for insured users:
- `coverage-amount`: Maximum claimable amount
- `premium-paid`: Total premium paid for coverage
- `coverage-start`: Block height when coverage begins
- `coverage-end`: Block height when coverage expires
- `active`: Coverage status

#### Pool Contributors
Tracks liquidity providers:
- `amount`: Total STX contributed
- `join-height`: Block height of first contribution
- `rewards-claimed`: Total rewards claimed from premiums

#### Claims
Records submitted insurance claims:
- `claimant`: Principal submitting the claim
- `amount`: Claimed amount
- `reason`: Description of the incident (max 256 characters)
- `l2-identifier`: Affected L2 protocol identifier
- `submission-height`: Block height of submission
- `status`: Current status (pending/approved/rejected/paid)
- `votes-for`: Total voting weight in favor
- `votes-against`: Total voting weight against

#### Covered L2s
Maintains list of supported L2 protocols:
- `active`: Whether the L2 is currently covered
- `risk-level`: Risk rating (1-10)
- `total-coverage`: Total coverage amount across all policies

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js (for testing and deployment scripts)
- Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd L2Shield
```

2. Navigate to the contract directory:
```bash
cd L2Shield_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
clarinet test
```

5. Check contract syntax:
```bash
clarinet check
```

## Usage Examples

### For Pool Contributors

#### Contributing to the Pool

Pool contributors provide liquidity and earn premiums from coverage purchases. Contributors also have voting rights on claims.

```clarity
;; Contribute 100 STX to the protection pool
(contract-call? .L2Shield contribute-to-pool u100000000)
```

#### Withdrawing from the Pool

```clarity
;; Withdraw 50 STX from the pool
(contract-call? .L2Shield withdraw-from-pool u50000000)
```

#### Voting on Claims

```clarity
;; Vote to approve claim #1 (true = approve, false = reject)
(contract-call? .L2Shield vote-on-claim u1 true)
```

### For Coverage Buyers

#### Purchasing Coverage

Users purchase coverage by paying a premium calculated based on coverage amount, L2 risk level, and duration.

```clarity
;; Purchase 1000 STX coverage for "optimism-rollup" L2 for 2016 blocks (~2 weeks)
(contract-call? .L2Shield purchase-coverage u1000000000 "optimism-rollup" u2016)
```

#### Submitting a Claim

If an incident occurs, covered users can submit claims during their coverage period.

```clarity
;; Submit a claim for 500 STX due to rollup failure
(contract-call? .L2Shield submit-claim
    u500000000
    "Withdrawal stuck due to rollup state validation failure on block 12345"
    "optimism-rollup")
```

### Read-Only Functions

#### Query Pool Balance

```clarity
(contract-call? .L2Shield get-pool-balance)
```

#### Check Your Policy

```clarity
(contract-call? .L2Shield get-policy tx-sender)
```

#### View Claim Details

```clarity
(contract-call? .L2Shield get-claim u1)
```

#### Check L2 Information

```clarity
(contract-call? .L2Shield get-l2-info "optimism-rollup")
```

#### View Your Contribution

```clarity
(contract-call? .L2Shield get-contributor-info tx-sender)
```

### For Contract Owner

#### Adding a New L2 Protocol

```clarity
;; Add "arbitrum-rollup" with risk level 5
(contract-call? .L2Shield add-covered-l2 "arbitrum-rollup" u5)
```

#### Updating L2 Status

```clarity
;; Disable coverage for a specific L2
(contract-call? .L2Shield update-l2-status "optimism-rollup" false)
```

#### Processing Claims

After the voting period ends, the owner processes claims based on vote results.

```clarity
;; Process claim #1 after voting period
(contract-call? .L2Shield process-claim u1)
```

#### Emergency Pause

```clarity
;; Toggle pause state (pauses/unpauses the contract)
(contract-call? .L2Shield toggle-pause)
```

## Contract Functions Documentation

### Public Functions

#### `add-covered-l2`
**Access**: Owner only
**Parameters**: `l2-id` (string-ascii 128), `risk-level` (uint 1-10)
**Description**: Adds a new L2 protocol to the list of covered protocols with specified risk level.

#### `update-l2-status`
**Access**: Owner only
**Parameters**: `l2-id` (string-ascii 128), `active` (bool)
**Description**: Activates or deactivates coverage for a specific L2 protocol.

#### `contribute-to-pool`
**Access**: Public
**Parameters**: `amount` (uint, minimum 1 STX)
**Description**: Contributes STX to the protection pool. Contributors earn premiums and can vote on claims.

#### `withdraw-from-pool`
**Access**: Public (contributors only)
**Parameters**: `amount` (uint)
**Description**: Withdraws contributed STX from the pool.

#### `purchase-coverage`
**Access**: Public
**Parameters**: `coverage-amount` (uint), `l2-id` (string-ascii 128), `duration-blocks` (uint)
**Returns**: Premium amount (uint)
**Description**: Purchases insurance coverage for specified amount and duration. Premium is automatically calculated.

#### `submit-claim`
**Access**: Public (policyholders only)
**Parameters**: `amount` (uint), `reason` (string-ascii 256), `l2-id` (string-ascii 128)
**Returns**: Claim ID (uint)
**Description**: Submits a claim during active coverage period. Must not exceed coverage amount.

#### `vote-on-claim`
**Access**: Public (contributors only)
**Parameters**: `claim-id` (uint), `approve` (bool)
**Description**: Votes on a pending claim. Voting weight is proportional to pool contribution.

#### `process-claim`
**Access**: Owner only
**Parameters**: `claim-id` (uint)
**Returns**: Status ("paid" or "rejected")
**Description**: Processes a claim after voting period. Pays out if votes-for > votes-against.

#### `toggle-pause`
**Access**: Owner only
**Description**: Toggles the contract pause state. When paused, contributions and coverage purchases are disabled.

### Read-Only Functions

#### `get-pool-balance`
**Returns**: Total pool balance (uint)

#### `get-total-claims-paid`
**Returns**: Total amount paid in claims (uint)

#### `get-policy`
**Parameters**: `user` (principal)
**Returns**: Policy details or none

#### `get-contributor-info`
**Parameters**: `contributor` (principal)
**Returns**: Contributor details or none

#### `get-claim`
**Parameters**: `claim-id` (uint)
**Returns**: Claim details or none

#### `get-l2-info`
**Parameters**: `l2-id` (string-ascii 128)
**Returns**: L2 protocol details or none

#### `is-paused`
**Returns**: Pause status (bool)

#### `get-claim-vote`
**Parameters**: `claim-id` (uint), `voter` (principal)
**Returns**: Vote value (bool) or none

## Deployment Guide

### Local Development (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy and interact with the contract in the REPL.

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`:
```toml
[network]
name = "testnet"

[accounts.deployer]
mnemonic = "your testnet mnemonic here"
```

2. Deploy to testnet:
```bash
clarinet deployments apply -p testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`:
```toml
[network]
name = "mainnet"

[accounts.deployer]
mnemonic = "your mainnet mnemonic here"
```

2. Verify contract thoroughly on testnet before mainnet deployment.

3. Deploy to mainnet:
```bash
clarinet deployments apply -p mainnet
```

4. After deployment, initialize the contract:
   - Add supported L2 protocols using `add-covered-l2`
   - Announce contract address to potential users and contributors
   - Monitor initial operations closely

## Premium Calculation

The premium calculation formula:

```
premium = (coverage_amount × base_rate × risk_level × duration_blocks) / 100,000,000
```

Where:
- `base_rate` = 100 (representing 1%)
- `risk_level` = 1-10 (assigned per L2 protocol)
- `duration_blocks` = coverage period in blocks

**Example**:
- Coverage: 1,000 STX (1,000,000,000 micro-STX)
- Risk level: 5
- Duration: 1,008 blocks (1 week)

```
Premium = (1,000,000,000 × 100 × 5 × 1,008) / 100,000,000
        = 504,000,000,000,000 / 100,000,000
        = 5,040,000 micro-STX
        = 5.04 STX
```

## Claims Process

1. **Submission**: Policyholder submits claim with incident details
2. **Voting Period**: 432 blocks (~3 days) for pool contributors to vote
3. **Vote Counting**: Votes weighted by contributor stake amount
4. **Processing**: Owner processes claim after voting period
5. **Payout**: If approved (votes-for > votes-against), funds transferred automatically
6. **Status Update**: Claim marked as "paid" or "rejected"

## Security Considerations

### Auditing
- This contract has not been audited. Use at your own risk.
- Conduct thorough security audits before mainnet deployment.
- Consider formal verification for critical functions.

### Known Considerations

1. **Centralization Risk**: Contract owner has significant control (pause, process claims, add L2s). Consider implementing a DAO or multisig governance.

2. **Oracle Dependency**: Contract does not verify actual L2 failures. Claims rely on community voting and owner processing.

3. **Pool Solvency**: No hard limit on total coverage vs pool size. Monitor coverage ratio to prevent insolvency.

4. **Withdrawal Attacks**: Contributors can withdraw during voting periods. Consider adding lock-up periods for active voters.

5. **Premium Model**: Simple linear premium calculation may not accurately reflect true risk. Consider dynamic pricing based on pool utilization.

6. **Vote Manipulation**: Large contributors control voting outcomes. Implement quadratic voting or reputation systems for better governance.

7. **Front-Running**: Premium calculations are deterministic and visible before transactions. Consider using commit-reveal schemes for large purchases.

### Best Practices

- Start with conservative risk levels for new L2 protocols
- Maintain healthy pool-to-coverage ratios (recommended 2:1 minimum)
- Regularly review and adjust L2 risk levels based on performance
- Implement monitoring for unusual claim patterns
- Consider implementing withdrawal delays or vesting periods
- Use multisig for contract owner operations
- Keep detailed documentation of all claims and resolutions

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Function restricted to contract owner |
| u101 | err-not-found | Requested entity not found |
| u102 | err-already-exists | Entity already exists |
| u103 | err-insufficient-funds | Insufficient balance for operation |
| u104 | err-invalid-amount | Invalid amount parameter |
| u105 | err-claim-expired | Claim or coverage period expired |
| u106 | err-claim-already-processed | Claim already processed |
| u107 | err-not-covered | L2 protocol not covered or inactive |
| u108 | err-invalid-status | Invalid status for operation |
| u109 | err-voting-period-active | Voting period still active |
| u110 | err-already-voted | User already voted on this claim |

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with detailed description

## License

This project is licensed under the MIT License. See LICENSE file for details.

## Disclaimer

This software is provided "as is" without warranty of any kind. The protocol involves financial risk. Users should:

- Understand smart contract risks
- Only invest what they can afford to lose
- Conduct their own due diligence
- Seek professional advice for large amounts
- Be aware that coverage is subject to community voting

The developers are not responsible for any losses incurred through use of this protocol.

## Support

For questions, issues, or feature requests:

- Open an issue on GitHub
- Review existing documentation
- Check the Clarity documentation: https://docs.stacks.co/clarity

## Roadmap

Potential future enhancements:

- DAO governance implementation
- Oracle integration for automated claim verification
- Dynamic premium pricing based on utilization
- Reputation system for claim voters
- Reward distribution mechanism for contributors
- Multi-asset support beyond STX
- Cross-chain bridge monitoring integration
- Automated risk assessment for L2 protocols
- NFT-based policy certificates
- Reinsurance pool for large claims
