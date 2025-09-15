# Smart Traffic Violation Fines Contract

A Clarity smart contract for managing traffic violations and fine payments on the Stacks blockchain. This contract enables authorized traffic officers to issue violations, track driver records, and process fine payments with automated penalty calculations for overdue fines.

## Features

- **Officer Authorization**: Only authorized traffic officers can issue violations
- **Multiple Violation Types**: Support for different types of traffic violations with configurable fines
- **Driver Records**: Track violation history and payment records for each license plate
- **Automatic Penalties**: Late payment penalties calculated based on blocks overdue
- **Fine Expiration**: Violations expire after a specified number of blocks
- **Emergency Controls**: Contract owner can pause/resume operations
- **Fund Management**: Secure withdrawal of collected fines by contract owner

## Contract Architecture

### Data Structures

#### Violations Map
Stores individual violation records with the following fields:
- `officer-id`: Principal of the issuing officer
- `license-plate`: Vehicle license plate (3-10 characters)
- `violation-type`: Type of violation (max 50 characters)
- `fine-amount`: Base fine amount in microSTX
- `location`: Location where violation occurred (max 100 characters)
- `timestamp`: Unix timestamp when violation was issued
- `is-paid`: Payment status boolean
- `payment-timestamp`: Optional timestamp of payment
- `block-height`: Block height when violation was issued

#### Authorized Officers Map
Manages traffic officer permissions:
- `is-active`: Officer authorization status
- `badge-number`: Officer badge identifier (max 20 characters)
- `department`: Department affiliation (max 50 characters)

#### Violation Types Map
Defines available violation categories:
- `base-fine`: Default fine amount for this violation type
- `is-active`: Whether this violation type is currently valid
- `description`: Description of the violation (max 200 characters)

#### Driver Records Map
Tracks per-license-plate statistics:
- `total-violations`: Total number of violations issued
- `total-fines-paid`: Total amount paid in fines
- `last-violation-block`: Block height of most recent violation

## Installation and Deployment

### Prerequisites
- Clarinet CLI installed
- Stacks wallet with STX for deployment
- Node.js and npm (for testing utilities)

## Usage

### Initial Setup

1. **Add Authorized Officers**
```clarity
(contract-call? .traffic-violations add-authorized-officer 
  'SP1ABCDEF... "BADGE123" "Highway Patrol")
```

2. **Configure Violation Types** (Optional - defaults are pre-loaded)
```clarity
(contract-call? .traffic-violations add-violation-type 
  "dui" u15000000 "Driving under the influence")
```

### Issuing Violations

Only authorized officers can issue violations:
```clarity
(contract-call? .traffic-violations issue-violation 
  "ABC123" "speeding" "Highway 101, Mile 25")
```

### Paying Fines

Any user can pay a violation fine:
```clarity
(contract-call? .traffic-violations pay-violation u1)
```

### Checking Violation Status

```clarity
(contract-call? .traffic-violations get-violation u1)
```

## API Reference

### Read-Only Functions

#### `get-violation (violation-id uint)`
Returns violation details for the specified ID.

#### `get-officer-info (officer-id principal)`
Returns officer information and authorization status.

#### `get-violation-type (type-name (string-ascii 50))`
Returns violation type configuration.

#### `get-driver-record (license-plate (string-ascii 10))`
Returns driving record for specified license plate.

#### `get-violation-counter`
Returns the current violation counter (total violations issued).

#### `get-total-fines-collected`
Returns total amount of fines collected by the contract.

#### `is-contract-active`
Returns whether the contract is currently active.

#### `is-violation-expired (violation-id uint)`
Checks if a violation has passed its expiration period.

#### `calculate-fine-with-penalty (violation-id uint)`
Calculates the fine amount including any late payment penalties.

### Public Functions

#### Administrative Functions

##### `add-authorized-officer (officer-id principal) (badge-number (string-ascii 20)) (department (string-ascii 50))`
Adds a new authorized officer (contract owner only).

##### `deactivate-officer (officer-id principal)`
Deactivates an officer's authorization (contract owner only).

##### `add-violation-type (type-name (string-ascii 50)) (base-fine uint) (description (string-ascii 200))`
Adds a new violation type (contract owner only).

##### `deactivate-violation-type (type-name (string-ascii 50))`
Deactivates a violation type (contract owner only).

#### Core Functions

##### `issue-violation (license-plate (string-ascii 10)) (violation-type (string-ascii 50)) (location (string-ascii 100))`
Issues a new traffic violation (authorized officers only).

##### `pay-violation (violation-id uint)`
Pays the fine for a specific violation.

#### Emergency Functions

##### `emergency-pause`
Pauses all contract operations (contract owner only).

##### `emergency-resume`
Resumes contract operations (contract owner only).

##### `withdraw-funds (amount uint) (recipient principal)`
Withdraws collected funds from the contract (contract owner only).

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u1001 | ERR-UNAUTHORIZED-ACCESS | Unauthorized access attempt |
| u1002 | ERR-VIOLATION-NOT-FOUND | Violation ID does not exist |
| u1003 | ERR-INVALID-AMOUNT | Fine amount outside valid range |
| u1004 | ERR-PAYMENT-FAILED | Payment transaction failed |
| u1005 | ERR-ALREADY-PAID | Violation already paid |
| u1006 | ERR-INVALID-VIOLATION-TYPE | Invalid or inactive violation type |
| u1007 | ERR-OFFICER-NOT-AUTHORIZED | Officer not authorized |
| u1008 | ERR-INVALID-LICENSE-PLATE | License plate format invalid |
| u1009 | ERR-FINE-EXPIRED | Fine has expired |
| u1010 | ERR-INSUFFICIENT-BALANCE | Insufficient STX balance |

## Constants

### Validation Constants
- `MIN-FINE-AMOUNT`: 1,000,000 microSTX (1 STX minimum fine)
- `MAX-FINE-AMOUNT`: 100,000,000 microSTX (100 STX maximum fine)
- `FINE-EXPIRY-BLOCKS`: 144,000 blocks (approximately 100 days)
- `MIN-LICENSE-LENGTH`: 3 characters minimum
- `MAX-LICENSE-LENGTH`: 10 characters maximum

### Pre-loaded Violation Types
- **speeding**: 5 STX base fine
- **parking**: 2.5 STX base fine
- **red-light**: 7.5 STX base fine
- **stop-sign**: 6 STX base fine

## Security Considerations

### Access Control
- Only the contract owner can manage officers and violation types
- Only authorized officers can issue violations
- Emergency pause functionality for critical situations

### Validation
- License plate format validation (3-10 characters)
- Fine amount bounds checking
- Officer authorization verification
- Payment amount verification

### Financial Security
- Balance checks before STX transfers
- Protected fund withdrawal (owner only)
- Automatic penalty calculation for overdue fines

### Best Practices
1. Regularly audit officer authorizations
2. Monitor for unusual violation patterns
3. Keep violation types and fines updated
4. Use emergency pause in case of security issues
5. Implement proper key management for contract owner