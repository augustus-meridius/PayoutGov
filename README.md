# PayoutGov

A decentralized shareholder voting protocol for dividend policy decisions and capital distribution strategies on the Stacks blockchain. PayoutGov features oracle-fed yield optimization and automated payout mechanisms, enabling transparent and democratic governance of treasury funds.

## Overview

PayoutGov is a Clarity smart contract that allows shareholders to participate in governance decisions regarding dividend distributions and capital allocations. The protocol implements a robust voting system with quorum requirements, automated dividend calculations based on yield rates, and oracle integration for real-time yield optimization.

## Features

- **Shareholder Registry**: Manage shareholder accounts with share allocation tracking
- **Proposal-Based Governance**: Create and vote on dividend and treasury transfer proposals
- **Democratic Voting System**: 50% quorum requirement and 66% approval threshold
- **Automated Dividend Calculations**: Time-based dividend accrual using configurable yield rates
- **Oracle Integration**: Support for external oracle feeds to optimize yield rates
- **Treasury Management**: Secure fund deposits and automated distribution mechanisms
- **Vote Tracking**: Transparent vote recording with share-weighted voting power
- **Dividend Claims**: Individual shareholder dividend claiming functionality
- **Distribution History**: Track historical dividend distributions and yield rates
- **Auto-Distribution Toggle**: Optional automated distribution features

## Technical Specifications

### Blockchain Details

- **Blockchain**: Stacks
- **Language**: Clarity
- **Contract Version**: 1.0.0
- **Clarity Version**: 3
- **Epoch**: Latest

### Key Parameters

- **Voting Period**: 1,440 blocks (~10 days, assuming 10-minute blocks)
- **Quorum Percentage**: 50% of total shares must participate
- **Approval Threshold**: 66% of votes must be in favor
- **Default Yield Rate**: 500 basis points (5% annual yield)
- **Blocks Per Year**: 52,560 (based on 10-minute block times)

### Contract Constants

```clarity
voting-period: 1440 blocks
quorum-percentage: 50%
approval-threshold: 66%
current-yield-rate: 500 basis points (5%)
```

### Error Codes

- `u100`: Owner-only operation
- `u101`: Not a registered shareholder
- `u102`: Already voted on proposal
- `u103`: Proposal not found
- `u104`: Proposal voting period expired
- `u105`: Proposal did not pass
- `u106`: Insufficient treasury balance
- `u107`: Invalid amount
- `u108`: Proposal still active
- `u109`: Not authorized
- `u110`: Proposal already executed

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity runtime packaged as a CLI
- [Node.js](https://nodejs.org/) (v14 or higher)
- [Stacks Wallet](https://www.hiro.so/wallet) for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd PayoutGov
```

2. Navigate to the contract directory:
```bash
cd PayoutGov_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify contract syntax:
```bash
clarinet check
```

5. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Registering Shareholders

Only the contract owner can register shareholders with their initial share allocation:

```clarity
(contract-call? .PayoutGov register-shareholder 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 u1000)
```

### Creating a Proposal

Any shareholder can create a proposal for dividend distribution or treasury transfers:

```clarity
;; Dividend distribution proposal
(contract-call? .PayoutGov create-proposal
  "dividend"
  u50000
  none
  u"Quarterly dividend distribution for Q4 2024")

;; Treasury transfer proposal
(contract-call? .PayoutGov create-proposal
  "transfer"
  u25000
  (some 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
  u"Strategic partnership funding")
```

### Voting on Proposals

Shareholders vote using their share-weighted voting power:

```clarity
;; Vote in favor of proposal 0
(contract-call? .PayoutGov vote-on-proposal u0 true)

;; Vote against proposal 0
(contract-call? .PayoutGov vote-on-proposal u0 false)
```

### Finalizing and Executing Proposals

After the voting period ends, proposals must be finalized and executed:

```clarity
;; Finalize proposal after voting period
(contract-call? .PayoutGov finalize-proposal u0)

;; Execute passed proposal
(contract-call? .PayoutGov execute-proposal u0)
```

### Depositing to Treasury

Anyone can deposit STX tokens to the treasury:

```clarity
(contract-call? .PayoutGov deposit-to-treasury u100000)
```

### Claiming Dividends

Shareholders can claim accumulated dividends based on their shares and elapsed time:

```clarity
(contract-call? .PayoutGov claim-dividends)
```

### Oracle Integration

Set oracle address and update yield rates:

```clarity
;; Set oracle address (owner only)
(contract-call? .PayoutGov set-oracle 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Update yield rate (oracle only)
(contract-call? .PayoutGov update-yield-rate u600) ;; 6% yield
```

### Query Functions

Check shareholder information and proposal status:

```clarity
;; Get shareholder details
(contract-call? .PayoutGov get-shareholder 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Get proposal details
(contract-call? .PayoutGov get-proposal u0)

;; Get pending dividends
(contract-call? .PayoutGov get-pending-dividends 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Get voting status
(contract-call? .PayoutGov get-voting-status u0)

;; Get treasury balance
(contract-call? .PayoutGov get-treasury-balance)
```

## Contract Functions Documentation

### Public Functions

#### register-shareholder
```clarity
(define-public (register-shareholder (shareholder principal) (shares uint)))
```
Register a new shareholder or add shares to an existing shareholder. Owner-only function.

**Parameters:**
- `shareholder`: Principal address of the shareholder
- `shares`: Number of shares to allocate

**Returns:** `(ok true)` on success

---

#### create-proposal
```clarity
(define-public (create-proposal (proposal-type (string-ascii 20)) (amount uint) (recipient (optional principal)) (description (string-utf8 256))))
```
Create a new governance proposal. Only shareholders can create proposals.

**Parameters:**
- `proposal-type`: Type of proposal ("dividend" or "transfer")
- `amount`: Amount of STX tokens involved
- `recipient`: Optional recipient address (required for transfers)
- `description`: UTF-8 description of the proposal (max 256 characters)

**Returns:** `(ok proposal-id)` with the new proposal ID

---

#### vote-on-proposal
```clarity
(define-public (vote-on-proposal (proposal-id uint) (vote-for bool)))
```
Vote on an active proposal using share-weighted voting power.

**Parameters:**
- `proposal-id`: ID of the proposal to vote on
- `vote-for`: `true` for yes, `false` for no

**Returns:** `(ok true)` on success

---

#### finalize-proposal
```clarity
(define-public (finalize-proposal (proposal-id uint)))
```
Finalize a proposal after the voting period ends. Determines if quorum and approval thresholds are met.

**Parameters:**
- `proposal-id`: ID of the proposal to finalize

**Returns:** `(ok passed)` where `passed` is `true` if the proposal passed

---

#### execute-proposal
```clarity
(define-public (execute-proposal (proposal-id uint)))
```
Execute a passed proposal, distributing dividends or transferring funds.

**Parameters:**
- `proposal-id`: ID of the proposal to execute

**Returns:** `(ok true)` on success

---

#### deposit-to-treasury
```clarity
(define-public (deposit-to-treasury (amount uint)))
```
Deposit STX tokens to the treasury. Anyone can call this function.

**Parameters:**
- `amount`: Amount of STX to deposit (in microSTX)

**Returns:** `(ok true)` on success

---

#### claim-dividends
```clarity
(define-public (claim-dividends))
```
Claim accumulated dividends based on shares held and time elapsed since last claim.

**Returns:** `(ok dividend-amount)` with the amount claimed

---

#### set-oracle
```clarity
(define-public (set-oracle (oracle principal)))
```
Set the oracle address for yield rate updates. Owner-only function.

**Parameters:**
- `oracle`: Principal address of the oracle

**Returns:** `(ok true)` on success

---

#### update-yield-rate
```clarity
(define-public (update-yield-rate (new-rate uint)))
```
Update the yield rate used for dividend calculations. Oracle-only function.

**Parameters:**
- `new-rate`: New yield rate in basis points (e.g., 500 = 5%)

**Returns:** `(ok true)` on success

---

#### toggle-auto-distribution
```clarity
(define-public (toggle-auto-distribution (enabled bool)))
```
Enable or disable automatic distribution features. Owner-only function.

**Parameters:**
- `enabled`: `true` to enable, `false` to disable

**Returns:** `(ok true)` on success

---

### Read-Only Functions

#### get-shareholder
```clarity
(define-read-only (get-shareholder (shareholder principal)))
```
Retrieve shareholder information including shares, last claim block, and total claimed amount.

---

#### get-proposal
```clarity
(define-read-only (get-proposal (proposal-id uint)))
```
Get complete proposal details including votes, status, and metadata.

---

#### get-vote
```clarity
(define-read-only (get-vote (proposal-id uint) (voter principal)))
```
Get vote information for a specific voter on a specific proposal.

---

#### get-treasury-balance
```clarity
(define-read-only (get-treasury-balance))
```
Get the current treasury balance in microSTX.

---

#### get-total-shares
```clarity
(define-read-only (get-total-shares))
```
Get the total number of shares allocated across all shareholders.

---

#### get-current-yield-rate
```clarity
(define-read-only (get-current-yield-rate))
```
Get the current yield rate in basis points.

---

#### get-pending-dividends
```clarity
(define-read-only (get-pending-dividends (shareholder principal)))
```
Calculate pending unclaimed dividends for a shareholder.

---

#### has-proposal-passed
```clarity
(define-read-only (has-proposal-passed (proposal-id uint)))
```
Check if a proposal has passed the voting requirements.

---

#### get-voting-status
```clarity
(define-read-only (get-voting-status (proposal-id uint)))
```
Get comprehensive voting statistics including quorum and approval status.

---

## Deployment Guide

### Local Development (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy and interact with the contract in the REPL:
```clarity
(contract-call? .PayoutGov register-shareholder tx-sender u1000)
```

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deploy --testnet
```

3. Verify deployment on [Stacks Explorer](https://explorer.stacks.co/?chain=testnet)

### Mainnet Deployment

1. Review and update `settings/Mainnet.toml`

2. Ensure you have sufficient STX for deployment fees

3. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

4. Verify on [Stacks Explorer](https://explorer.stacks.co/?chain=mainnet)

### Post-Deployment Steps

1. Register initial shareholders
2. Set oracle address for yield optimization
3. Fund the treasury with initial capital
4. Configure auto-distribution settings if needed
5. Announce deployment to shareholders with contract address

## Security Notes

### Access Control

- **Owner-only functions**: `register-shareholder`, `set-oracle`, `toggle-auto-distribution`
- **Oracle-only functions**: `update-yield-rate`
- **Shareholder-only functions**: `create-proposal`, `vote-on-proposal`, `claim-dividends`

### Security Considerations

1. **Voting Integrity**: Each shareholder can only vote once per proposal with share-weighted power
2. **Proposal Execution**: Proposals can only be executed after passing quorum and approval thresholds
3. **Fund Security**: Treasury funds are secured through contract control and can only be released via passed proposals or dividend claims
4. **Oracle Trust**: The oracle has privileged access to update yield rates; ensure the oracle address is trustworthy
5. **Double Execution Prevention**: Proposals cannot be executed multiple times
6. **Balance Validation**: All transfers validate sufficient treasury balance before execution

### Best Practices

- Regularly audit shareholder registrations and share allocations
- Monitor oracle behavior and yield rate updates
- Implement multi-signature control for the owner address
- Conduct thorough testing before mainnet deployment
- Set reasonable voting periods to allow adequate shareholder participation
- Maintain adequate treasury reserves for dividend obligations
- Document all proposals clearly to ensure informed voting

### Known Limitations

- Share transfers between shareholders are not implemented (requires manual re-registration)
- Dividend distribution via proposals does not automatically credit individual accounts (use `claim-dividends`)
- No built-in mechanism to reduce shareholder shares (only additions supported)
- Oracle updates are not validated against reasonable bounds
- No emergency pause mechanism implemented

### Audit Recommendations

Before production deployment, consider:
- Professional smart contract security audit
- Formal verification of critical functions
- Stress testing with various edge cases
- Simulation of governance attacks
- Review of dividend calculation formula for overflow conditions

## License

This project is provided as-is for educational and development purposes. Review and modify according to your specific requirements and legal considerations.

## Contributing

Contributions are welcome. Please ensure all changes pass Clarinet checks and include appropriate test coverage.

## Support

For issues, questions, or contributions, please open an issue in the project repository.
