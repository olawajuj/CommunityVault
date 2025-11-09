# CommunityVault Smart Contract

A decentralized community improvement funding system built on the Stacks blockchain using Clarity smart contracts.

## Overview

CommunityVault is a transparent, blockchain-based platform that enables communities to pool resources and fund local improvement initiatives. Community members can contribute funds to a shared vault, propose initiatives, and collectively decide which projects receive funding through a coordinator-endorsed approval process.

## Features

- **Community Funding Pool**: Members can contribute STX tokens to a shared community vault
- **Initiative Proposals**: Any community member can propose initiatives for funding
- **Endorsement System**: A designated coordinator reviews and endorses worthy initiatives
- **Transparent Tracking**: All proposals, endorsements, and fund releases are recorded on-chain
- **Flexible Withdrawals**: Backers can withdraw unallocated funds from the vault
- **Complete Audit Trail**: Track total backers, proposed initiatives, and completed projects

## Contract Architecture

### Constants

- `contract-coordinator`: The address that deployed the contract (has special privileges)
- Error codes: `u100-u107` for various validation failures

### Data Variables

- `vault-balance`: Total STX currently in the community vault
- `total-backers`: Number of unique contributors to the vault
- `total-initiatives-proposed`: Count of all proposed initiatives
- `total-initiatives-completed`: Count of successfully completed initiatives
- `initiative-id-nonce`: Counter for generating unique initiative IDs

### Data Maps

- `backers`: Maps principal addresses to their total contribution amount
- `community-initiatives`: Stores all initiative details including proposer, title, impact level, funding amount, and status
- `initiative-endorsements`: Tracks endorsement status for each initiative

## Functions

### Read-Only Functions

#### `get-vault-balance`
Returns the current balance of the community vault.

```clarity
(get-vault-balance)
```

#### `get-backer-amount`
Returns the total amount contributed by a specific backer.

```clarity
(get-backer-amount principal)
```

#### `get-total-backers`
Returns the total number of unique backers.

```clarity
(get-total-backers)
```

#### `get-total-initiatives-proposed`
Returns the count of all proposed initiatives.

```clarity
(get-total-initiatives-proposed)
```

#### `get-total-initiatives-completed`
Returns the count of completed initiatives.

```clarity
(get-total-initiatives-completed)
```

#### `get-community-initiative`
Returns details of a specific initiative by ID.

```clarity
(get-community-initiative uint)
```

#### `get-initiative-endorsement`
Returns endorsement status of a specific initiative.

```clarity
(get-initiative-endorsement uint)
```

#### `is-contract-coordinator`
Checks if an address is the contract coordinator.

```clarity
(is-contract-coordinator principal)
```

### Public Functions

#### `back-vault`
Contribute STX tokens to the community vault.

```clarity
(back-vault amount)
```

**Parameters:**
- `amount` (uint): Amount of STX to contribute (must be > 0)

**Returns:** The amount contributed

**Effects:**
- Transfers STX from caller to contract
- Updates backer's total contribution
- Increments total backers count if first-time contributor

#### `propose-initiative`
Submit a new initiative proposal for funding.

```clarity
(propose-initiative title impact-level funding-amount)
```

**Parameters:**
- `title` (string-ascii 100): Initiative title/description
- `impact-level` (string-ascii 20): Expected impact ("low", "medium", "high")
- `funding-amount` (uint): Requested funding in STX

**Returns:** The new initiative ID

**Requirements:**
- Funding amount must be > 0
- Funding amount cannot exceed current vault balance

**Effects:**
- Creates new initiative with "pending" status
- Initializes endorsement record
- Increments proposal counter

#### `endorse-initiative`
Approve an initiative for funding (coordinator only).

```clarity
(endorse-initiative initiative-id)
```

**Parameters:**
- `initiative-id` (uint): ID of the initiative to endorse

**Returns:** `true` on success

**Requirements:**
- Caller must be contract coordinator
- Initiative must exist and be in "pending" status
- Initiative must not already be endorsed

**Effects:**
- Updates endorsement status to `true`
- Changes initiative progress to "endorsed"
- Records endorser and block height

#### `release-funding`
Claim funding for an endorsed initiative (proposer only).

```clarity
(release-funding initiative-id)
```

**Parameters:**
- `initiative-id` (uint): ID of the initiative

**Returns:** The amount of funding released

**Requirements:**
- Caller must be the initiative proposer
- Initiative must be endorsed
- Initiative must be in "endorsed" status
- Vault must have sufficient balance

**Effects:**
- Transfers funding to proposer
- Reduces vault balance
- Updates initiative status to "completed"
- Increments completed initiatives counter

#### `veto-initiative`
Reject a pending initiative (coordinator only).

```clarity
(veto-initiative initiative-id)
```

**Parameters:**
- `initiative-id` (uint): ID of the initiative to veto

**Returns:** `true` on success

**Requirements:**
- Caller must be contract coordinator
- Initiative must be in "pending" status

**Effects:**
- Changes initiative progress to "vetoed"

#### `withdraw-backing`
Withdraw contributed funds from the vault.

```clarity
(withdraw-backing amount)
```

**Parameters:**
- `amount` (uint): Amount of STX to withdraw

**Returns:** The amount withdrawn

**Requirements:**
- Amount must be > 0
- Caller must have sufficient contribution balance
- Vault must have sufficient unallocated funds

**Effects:**
- Transfers STX back to backer
- Reduces backer's contribution balance
- Reduces vault balance

## Initiative Lifecycle

1. **Proposal**: Community member proposes an initiative with `propose-initiative`
   - Status: `pending`
   
2. **Review**: Coordinator reviews the proposal
   - Option A: Coordinator calls `endorse-initiative` → Status: `endorsed`
   - Option B: Coordinator calls `veto-initiative` → Status: `vetoed`
   
3. **Funding Release**: Proposer claims funding with `release-funding`
   - Status: `completed`
   - Funds transferred to proposer
   - Completion counter incremented

## Security Considerations

- **Coordinator Authority**: The contract coordinator has significant power (endorsement and veto). Ensure this address is controlled by a trusted entity or multi-sig wallet.
- **Withdrawal Limits**: Backers can only withdraw funds they've contributed, preventing theft of community funds.
- **State Validation**: All state-changing functions include comprehensive validation to prevent invalid operations.
- **No Re-entrancy**: The contract uses proper transfer patterns to prevent re-entrancy attacks.

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-coordinator-only | Caller is not the contract coordinator |
| u101 | err-not-found | Initiative or record not found |
| u102 | err-already-exists | Resource already exists |
| u103 | err-insufficient-vault | Insufficient funds in vault |
| u104 | err-invalid-amount | Invalid amount (must be > 0) |
| u105 | err-already-executed | Action already performed |
| u106 | err-not-endorsed | Initiative not endorsed |
| u107 | err-unauthorized | Caller not authorized for action |

## Usage Example

```clarity
;; 1. Back the vault
(contract-call? .community-vault back-vault u1000000) ;; 1 STX

;; 2. Propose an initiative
(contract-call? .community-vault propose-initiative 
  "Community Park Renovation" 
  "high" 
  u500000)

;; 3. Coordinator endorses (assuming coordinator address)
(contract-call? .community-vault endorse-initiative u1)

;; 4. Proposer releases funding
(contract-call? .community-vault release-funding u1)

;; 5. Check vault balance
(contract-call? .community-vault get-vault-balance)
```

## Deployment

1. Deploy the contract to Stacks blockchain
2. The deploying address becomes the `contract-coordinator`
3. Community members can immediately start backing the vault
4. Coordinator should establish clear guidelines for initiative approval

## Future Enhancements

- Multi-signature coordinator role
- Voting mechanism for initiative approval
- Milestone-based funding releases
- Category-based initiative tracking
- Reputation system for proposers
- Time-locked proposals