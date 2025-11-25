# PadSuccess

A Stacks blockchain smart contract for tracking the success rate of token launchpad operators and issuing corresponding reputation tokens for performance assessment.

## Overview

PadSuccess is a decentralized reputation system designed for the token launchpad ecosystem. It enables launchpad operators to build verifiable track records by recording their launch outcomes on-chain. The system calculates reputation scores based on success rates and issues both non-fungible reputation tokens and fungible reputation points to operators.

## Features

- **Operator Registration**: Launchpad operators can register and receive a unique reputation NFT
- **Launch Tracking**: Create and track individual token launches with target raise amounts
- **Success Rate Calculation**: Automatic calculation of operator success rates with precision
- **Tiered Reputation System**: Five reputation tiers (Unranked, Bronze, Silver, Gold, Platinum)
- **Dual Token System**:
  - Non-fungible reputation tokens (NFT) for operator identity
  - Fungible reputation points for quantifiable performance metrics
- **Admin Controls**: Contract owner can activate/deactivate operators
- **Transparent History**: All launch records are permanently stored on-chain

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Version**: 1.0.0
- **Token Standards**: SIP-009 (NFT), SIP-010 (Fungible Token)

### Reputation Tier Thresholds

| Tier | Success Rate Required |
|------|----------------------|
| Unranked | Below 50% |
| Bronze | 50% or higher |
| Silver | 70% or higher |
| Gold | 85% or higher |
| Platinum | 95% or higher |

### Launch Status Codes

| Status | Code | Description |
|--------|------|-------------|
| Pending | 0 | Launch created but not completed |
| Successful | 1 | Launch met its goals |
| Failed | 2 | Launch did not meet goals |

### Error Codes

| Error | Code | Description |
|-------|------|-------------|
| ERR-NOT-AUTHORIZED | u100 | Caller not authorized for action |
| ERR-OPERATOR-NOT-FOUND | u101 | Operator not registered |
| ERR-LAUNCH-NOT-FOUND | u102 | Launch ID does not exist |
| ERR-INVALID-STATUS | u103 | Invalid launch status for operation |
| ERR-ALREADY-REGISTERED | u104 | Operator already registered |
| ERR-INVALID-PARAMETERS | u105 | Invalid input parameters |
| ERR-LAUNCH-ALREADY-EXISTS | u106 | Launch already exists |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- Node.js v16 or higher (for testing)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd PadSuccess
```

2. Install dependencies:
```bash
cd PadSuccess_contract
npm install
```

3. Check contract syntax:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

Or using npm:
```bash
npm test
```

## Usage Examples

### Register as an Operator

```clarity
(contract-call? .PadSuccess register-operator)
;; Returns: (ok <token-id>)
```

### Create a New Launch

```clarity
(contract-call? .PadSuccess create-launch "MyToken Launch" u1000000)
;; Parameters: launch-name (string-ascii 64), target-raise (uint)
;; Returns: (ok <launch-id>)
```

### Complete a Launch

```clarity
;; Successful launch that met target
(contract-call? .PadSuccess complete-launch u1 u1200000 true)

;; Failed launch
(contract-call? .PadSuccess complete-launch u1 u500000 false)

;; Parameters: launch-id (uint), actual-raise (uint), is-successful (bool)
;; Returns: (ok true)
```

### Query Operator Information

```clarity
;; Get operator profile
(contract-call? .PadSuccess get-operator 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Get success rate (returns percentage * 100)
(contract-call? .PadSuccess get-success-rate 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Example: u8500 = 85%

;; Get reputation tier
(contract-call? .PadSuccess get-reputation-tier 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Returns: "Gold", "Silver", "Bronze", "Platinum", or "Unranked"
```

### Transfer Reputation Points

```clarity
(contract-call? .PadSuccess transfer-reputation-points u50 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG)
;; Parameters: amount (uint), recipient (principal)
```

## Contract Functions

### Public Functions

#### `register-operator`
Registers a new launchpad operator and mints an initial reputation NFT.
- **Returns**: `(ok uint)` - The token ID of the minted reputation NFT
- **Errors**: `ERR-ALREADY-REGISTERED` if operator is already registered

#### `create-launch`
Creates a new launch record for an operator.
- **Parameters**:
  - `launch-name`: `(string-ascii 64)` - Name of the token launch
  - `target-raise`: `uint` - Target amount to raise
- **Returns**: `(ok uint)` - The launch ID
- **Errors**: `ERR-OPERATOR-NOT-FOUND`, `ERR-INVALID-PARAMETERS`, `ERR-NOT-AUTHORIZED`

#### `complete-launch`
Completes a launch and updates operator statistics.
- **Parameters**:
  - `launch-id`: `uint` - ID of the launch to complete
  - `actual-raise`: `uint` - Actual amount raised
  - `is-successful`: `bool` - Whether the launch was successful
- **Returns**: `(ok bool)`
- **Notes**: Mints 100 reputation points if target met, 50 points if successful but below target
- **Errors**: `ERR-LAUNCH-NOT-FOUND`, `ERR-OPERATOR-NOT-FOUND`, `ERR-NOT-AUTHORIZED`, `ERR-INVALID-STATUS`

#### `deactivate-operator`
Admin function to deactivate an operator.
- **Parameters**: `operator`: `principal` - Address of operator to deactivate
- **Returns**: `(ok bool)`
- **Access**: Contract owner only

#### `reactivate-operator`
Admin function to reactivate a deactivated operator.
- **Parameters**: `operator`: `principal` - Address of operator to reactivate
- **Returns**: `(ok bool)`
- **Access**: Contract owner only

#### `transfer-reputation-points`
Transfers reputation points to another account.
- **Parameters**:
  - `amount`: `uint` - Amount to transfer
  - `recipient`: `principal` - Recipient address
- **Returns**: `(ok bool)`

### Read-Only Functions

#### `get-operator`
Returns the complete operator profile.
- **Parameters**: `operator`: `principal`
- **Returns**: Operator data tuple or `none`

#### `get-launch`
Returns launch details.
- **Parameters**: `launch-id`: `uint`
- **Returns**: Launch data tuple or `none`

#### `get-success-rate`
Calculates and returns operator's success rate.
- **Parameters**: `operator`: `principal`
- **Returns**: `(ok uint)` - Success rate as percentage * 100 (e.g., 8500 = 85%)

#### `get-reputation-tier`
Returns the operator's current reputation tier.
- **Parameters**: `operator`: `principal`
- **Returns**: `(ok string)` - "Platinum", "Gold", "Silver", "Bronze", or "Unranked"

#### `get-total-operators`
Returns the total number of registered operators.
- **Returns**: `uint`

#### `get-next-launch-id`
Returns the next available launch ID.
- **Returns**: `uint`

#### `get-operator-launch-id`
Gets a specific launch ID for an operator by index.
- **Parameters**: `operator`: `principal`, `index`: `uint`
- **Returns**: `uint` or `none`

#### `is-operator-registered`
Checks if an address is a registered operator.
- **Parameters**: `operator`: `principal`
- **Returns**: `bool`

#### `get-reputation-points-balance`
Returns the reputation points balance for an account.
- **Parameters**: `account`: `principal`
- **Returns**: `uint`

#### `get-reputation-token-owner`
Returns the owner of a reputation token.
- **Parameters**: `token-id`: `uint`
- **Returns**: `principal` or `none`

## Deployment Guide

### Local Development (Devnet)

1. Start the Clarinet console:
```bash
clarinet console
```

2. Deploy and interact with the contract in the REPL environment.

### Testnet Deployment

1. Configure your deployment in `Clarinet.toml`:
```toml
[project]
name = "PadSuccess"

[[project.requirements]]
contract_id = "SP2PABAF9FTAJYNFZH93XENAJ8FVY99RRM50D2JG9.nft-trait"
```

2. Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Generate mainnet deployment plan:
```bash
clarinet deployments generate --mainnet
```

2. Review the deployment plan carefully.

3. Apply deployment:
```bash
clarinet deployments apply --mainnet
```

**Important**: Ensure you have sufficient STX for deployment fees and that your wallet is properly configured.

## Project Structure

```
PadSuccess/
├── README.md
├── .gitignore
└── PadSuccess_contract/
    ├── Clarinet.toml
    ├── package.json
    ├── tsconfig.json
    ├── vitest.config.js
    ├── contracts/
    │   └── PadSuccess.clar
    ├── tests/
    └── settings/
```

## Security Considerations

### Access Control
- Only the contract owner can deactivate/reactivate operators
- Operators can only complete their own launches
- Operators cannot be registered twice

### Data Integrity
- Launch status can only transition from PENDING to SUCCESSFUL or FAILED
- Completed launches cannot be modified
- Reputation scores are automatically calculated from on-chain data

### Best Practices for Users
- Verify contract address before interacting
- Review operator reputation and launch history before participating in launches
- Note that reputation points are transferable - verify actual launch records, not just point balances

### Limitations
- Operators self-report launch outcomes; consider integrating oracles for verification in production
- No built-in dispute resolution mechanism
- Reputation tokens are non-transferable by default (tied to operator identity)

## Testing

Run the test suite:
```bash
cd PadSuccess_contract
npm test
```

Or with Clarinet directly:
```bash
clarinet test
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Run tests to ensure nothing is broken
5. Submit a pull request

## License

This project is open source. See the LICENSE file for details.

## Support

For questions, issues, or feature requests, please open an issue in the repository.
