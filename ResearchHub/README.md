# ResearchHub Smart Contract

A decentralized scientific research funding platform built on the Stacks blockchain using Clarity smart contracts.

## Overview

ResearchHub enables a transparent, decentralized approach to scientific research funding. Sponsors can contribute to a shared endowment pool, researchers can submit funding proposals, and a contract director validates and approves studies before funds are disbursed.

## Features

- **Decentralized Funding Pool**: Community-driven endowment for research funding
- **Research Proposal System**: Submit and track research studies
- **Validation Workflow**: Director-approved validation process
- **Transparent Tracking**: All submissions, validations, and disbursements on-chain
- **Sponsor Management**: Flexible sponsorship with withdrawal capabilities

## Architecture

### Data Structures

#### Data Variables
- `endowment-pool`: Total STX available for funding
- `total-sponsors`: Number of unique sponsors
- `total-studies-submitted`: Total research proposals submitted
- `total-studies-funded`: Total studies that received funding
- `study-id-nonce`: Counter for generating unique study IDs

#### Maps
- `sponsors`: Tracks contribution amounts per sponsor address
- `research-studies`: Stores study details (researcher, title, field, budget, stage, timestamps)
- `study-validations`: Tracks validation status and validator information

### Study Lifecycle

```
Pending → Validated → Funded
   ↓
 Denied
```

1. **Pending**: Initial state when submitted
2. **Validated**: Approved by contract director
3. **Funded**: Researcher has received disbursement
4. **Denied**: Rejected by contract director

## Functions

### Read-Only Functions

#### `get-endowment-pool`
Returns the current total in the endowment pool.

**Returns**: `(ok uint)`

#### `get-sponsor-amount (sponsor principal)`
Returns the total amount contributed by a specific sponsor.

**Parameters**:
- `sponsor`: Principal address of the sponsor

**Returns**: `(ok uint)`

#### `get-total-sponsors`
Returns the total number of unique sponsors.

**Returns**: `(ok uint)`

#### `get-total-studies-submitted`
Returns the total number of research studies submitted.

**Returns**: `(ok uint)`

#### `get-total-studies-funded`
Returns the total number of studies that received funding.

**Returns**: `(ok uint)`

#### `get-research-study (study-id uint)`
Returns details of a specific research study.

**Parameters**:
- `study-id`: Unique identifier for the study

**Returns**: `(ok (optional study-object))`

#### `get-study-validation (study-id uint)`
Returns validation status for a specific study.

**Parameters**:
- `study-id`: Unique identifier for the study

**Returns**: `(ok (optional validation-object))`

#### `is-contract-director (address principal)`
Checks if an address is the contract director.

**Parameters**:
- `address`: Principal address to check

**Returns**: `(ok bool)`

### Public Functions

#### `sponsor-research (amount uint)`
Contribute STX to the research endowment pool.

**Parameters**:
- `amount`: Amount of STX to contribute (must be > 0)

**Returns**: `(ok uint)` - Amount contributed

**Errors**:
- `err-invalid-amount`: Amount must be greater than 0

**Example**:
```clarity
(contract-call? .research-hub sponsor-research u1000000)
```

#### `submit-research-study (study-title (string-ascii 100)) (field (string-ascii 20)) (budget-request uint)`
Submit a new research proposal for funding.

**Parameters**:
- `study-title`: Title of the research study (max 100 characters)
- `field`: Research field (max 20 characters)
- `budget-request`: Amount of STX requested (must be > 0 and ≤ endowment pool)

**Returns**: `(ok uint)` - New study ID

**Errors**:
- `err-invalid-amount`: Budget request must be greater than 0
- `err-insufficient-endowment`: Budget request exceeds available pool

**Example**:
```clarity
(contract-call? .research-hub submit-research-study 
  "Neural Network Optimization" 
  "Computer Science" 
  u500000)
```

#### `validate-research-study (study-id uint)`
Validate a pending research study (director only).

**Parameters**:
- `study-id`: ID of the study to validate

**Returns**: `(ok bool)`

**Errors**:
- `err-director-only`: Only contract director can validate
- `err-not-found`: Study ID does not exist
- `err-already-distributed`: Study already validated or in non-pending state

**Example**:
```clarity
(contract-call? .research-hub validate-research-study u1)
```

#### `disburse-funding (study-id uint)`
Disburse approved funding to researcher (researcher only).

**Parameters**:
- `study-id`: ID of the validated study

**Returns**: `(ok uint)` - Amount disbursed

**Errors**:
- `err-unauthorized`: Only the researcher can request disbursement
- `err-not-found`: Study ID does not exist
- `err-not-validated`: Study has not been validated
- `err-insufficient-endowment`: Pool has insufficient funds

**Example**:
```clarity
(contract-call? .research-hub disburse-funding u1)
```

#### `deny-research-study (study-id uint)`
Deny a pending research study (director only).

**Parameters**:
- `study-id`: ID of the study to deny

**Returns**: `(ok bool)`

**Errors**:
- `err-director-only`: Only contract director can deny
- `err-not-found`: Study ID does not exist
- `err-already-distributed`: Study not in pending state

**Example**:
```clarity
(contract-call? .research-hub deny-research-study u1)
```

#### `withdraw-sponsorship (amount uint)`
Withdraw uncommitted funds from the endowment pool.

**Parameters**:
- `amount`: Amount of STX to withdraw (must be > 0)

**Returns**: `(ok uint)` - Amount withdrawn

**Errors**:
- `err-invalid-amount`: Amount must be greater than 0
- `err-insufficient-endowment`: Insufficient sponsor balance or pool balance

**Example**:
```clarity
(contract-call? .research-hub withdraw-sponsorship u100000)
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-director-only` | Action restricted to contract director |
| u101 | `err-not-found` | Study ID not found |
| u102 | `err-already-exists` | Resource already exists |
| u103 | `err-insufficient-endowment` | Insufficient funds in pool or sponsor balance |
| u104 | `err-invalid-amount` | Invalid amount (must be > 0) |
| u105 | `err-already-distributed` | Study already processed |
| u106 | `err-not-validated` | Study not validated |
| u107 | `err-unauthorized` | Caller not authorized |

## Usage Examples

### Complete Workflow

```clarity
;; 1. Sponsor contributes to endowment
(contract-call? .research-hub sponsor-research u10000000)

;; 2. Researcher submits study proposal
(contract-call? .research-hub submit-research-study 
  "AI Safety Research" 
  "Artificial Intel" 
  u5000000)

;; 3. Director validates the study
(contract-call? .research-hub validate-research-study u1)

;; 4. Researcher requests disbursement
(contract-call? .research-hub disburse-funding u1)

;; 5. Check pool status
(contract-call? .research-hub get-endowment-pool)
```

## Security Considerations

1. **Contract Director**: The deployer becomes the permanent contract director with validation/denial powers
2. **Fund Safety**: Funds are held in contract until disbursed to validated studies
3. **Withdrawal Limits**: Sponsors can only withdraw uncommitted funds
4. **Authorization**: Only researchers can trigger disbursement of their validated studies

## Deployment

The contract director is set to `tx-sender` at deployment time and cannot be changed. Ensure the deploying address is the intended permanent director.