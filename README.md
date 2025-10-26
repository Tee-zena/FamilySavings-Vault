# College Fund Guardian Smart Contract

## Overview

College Fund Guardian is a Clarity smart contract built on the Stacks blockchain that enables families to create and manage education savings funds with multi-party approval mechanisms. The contract ensures that withdrawals from education funds require approval from designated guardians (parents and/or trustees), providing security and oversight for student beneficiaries.

## Features

### Core Functionality

- **Multi-Guardian Approval System**: Requires approval from all assigned guardians before funds can be withdrawn
- **Flexible Guardian Structure**: Support for up to two parents and one trustee
- **Secure Fund Management**: Funds are held in the contract until proper approvals are obtained
- **Maturity-Based Access**: Beneficiaries can withdraw funds automatically after the maturity date
- **Transparent Request System**: All withdrawal requests are tracked and auditable
- **Deposit Flexibility**: Anyone can contribute to a fund

### Security Features

- Balance tracking and validation
- Fund activation/deactivation controls
- Comprehensive error handling
- Request execution tracking to prevent double-spending
- Amount validation checks

## Contract Architecture

### Data Structures

#### Funds Map
Stores information about each education fund:
- `fund-id`: Unique identifier
- `beneficiary`: Student who will receive the funds
- `parent-1`: Primary guardian (required)
- `parent-2`: Secondary guardian (optional)
- `trustee`: Additional oversight party (optional)
- `balance`: Current fund balance in microSTX
- `target-amount`: Goal amount for the fund
- `maturity-block`: Block height when beneficiary gains full access
- `is-active`: Fund status flag

#### Withdrawal Requests Map
Tracks all withdrawal requests:
- `fund-id` + `request-id`: Composite key
- `amount`: Requested withdrawal amount
- `reason`: Educational purpose description
- `requester`: Who initiated the request
- `parent-1-approved`: Parent 1 approval status
- `parent-2-approved`: Parent 2 approval status
- `trustee-approved`: Trustee approval status
- `is-executed`: Whether request has been completed
- `created-at`: Block height of request creation

## Public Functions

### create-fund

Creates a new education fund.

**Parameters:**
- `beneficiary` (principal): Student who will receive funds
- `parent-2-opt` (optional principal): Second parent
- `trustee-opt` (optional principal): Trustee
- `target-amount` (uint): Funding goal
- `maturity-block` (uint): Block height for automatic access

**Returns:** `(ok uint)` with new fund ID

**Example:**
```clarity
(contract-call? .college-fund-guardian create-fund 
  'ST1STUDENT123 
  (some 'ST1PARENT2) 
  (some 'ST1TRUSTEE) 
  u100000000 
  u50000)
```

### deposit

Deposits STX tokens into a fund.

**Parameters:**
- `fund-id` (uint): Target fund identifier
- `amount` (uint): Amount in microSTX

**Returns:** `(ok true)`

**Example:**
```clarity
(contract-call? .college-fund-guardian deposit u1 u10000000)
```

### request-withdrawal

Creates a withdrawal request that requires guardian approval.

**Parameters:**
- `fund-id` (uint): Fund to withdraw from
- `amount` (uint): Amount in microSTX
- `reason` (string-ascii 256): Purpose of withdrawal

**Returns:** `(ok uint)` with request ID

**Authorization:** Beneficiary or any guardian

**Example:**
```clarity
(contract-call? .college-fund-guardian request-withdrawal 
  u1 
  u5000000 
  "Tuition payment for Fall semester")
```

### approve-withdrawal

Approves a pending withdrawal request.

**Parameters:**
- `fund-id` (uint): Fund identifier
- `request-id` (uint): Request to approve

**Returns:** `(ok true)`

**Authorization:** Any assigned guardian (parent-1, parent-2, or trustee)

**Example:**
```clarity
(contract-call? .college-fund-guardian approve-withdrawal u1 u1)
```

### execute-withdrawal

Executes an approved withdrawal request.

**Parameters:**
- `fund-id` (uint): Fund identifier
- `request-id` (uint): Request to execute

**Returns:** `(ok true)`

**Requirements:** All assigned guardians must have approved

**Example:**
```clarity
(contract-call? .college-fund-guardian execute-withdrawal u1 u1)
```

### emergency-withdraw

Allows beneficiary to withdraw all funds after maturity block without approval.

**Parameters:**
- `fund-id` (uint): Fund identifier

**Returns:** `(ok true)`

**Authorization:** Beneficiary only, after maturity-block

**Example:**
```clarity
(contract-call? .college-fund-guardian emergency-withdraw u1)
```

### deactivate-fund

Deactivates a fund, preventing new deposits and withdrawals.

**Parameters:**
- `fund-id` (uint): Fund identifier

**Returns:** `(ok true)`

**Authorization:** Parent 1 only

**Example:**
```clarity
(contract-call? .college-fund-guardian deactivate-fund u1)
```

## Read-Only Functions

### get-fund

Retrieves complete fund information.

**Parameters:**
- `fund-id` (uint): Fund identifier

**Returns:** Fund details or none

### get-withdrawal-request

Retrieves withdrawal request details.

**Parameters:**
- `fund-id` (uint): Fund identifier
- `request-id` (uint): Request identifier

**Returns:** Request details or none

### get-fund-balance

Returns current balance of a fund.

**Parameters:**
- `fund-id` (uint): Fund identifier

**Returns:** `(ok uint)` with balance in microSTX

### is-guardian

Checks if an address is a guardian of a fund.

**Parameters:**
- `fund-id` (uint): Fund identifier
- `user` (principal): Address to check

**Returns:** `(ok bool)`

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Action restricted to contract owner |
| u101 | err-not-authorized | User not authorized for this action |
| u102 | err-insufficient-balance | Fund balance too low |
| u103 | err-fund-not-found | Fund ID does not exist |
| u104 | err-already-approved | Request already approved or executed |
| u105 | err-not-approved | Request lacks required approvals |
| u106 | err-invalid-amount | Amount is zero or invalid |
| u107 | err-beneficiary-too-young | Reserved for future use |

## Workflow Examples

### Basic Workflow

1. **Create Fund**
   - Parent 1 creates fund with beneficiary, optional parent 2, and optional trustee
   - Sets target amount and maturity block

2. **Deposit Funds**
   - Parents, relatives, or anyone deposits STX to the fund
   - Funds accumulate over time

3. **Request Withdrawal**
   - Beneficiary or guardian requests withdrawal for educational expenses
   - Provides amount and reason

4. **Approve Request**
   - Each assigned guardian reviews and approves the request
   - Parent 1 approval required
   - Parent 2 approval required (if assigned)
   - Trustee approval required (if assigned)

5. **Execute Withdrawal**
   - Once all approvals obtained, anyone can execute
   - Funds transferred to beneficiary
   - Balance updated

### Emergency Access

After the maturity block:
- Beneficiary can call `emergency-withdraw`
- All remaining funds transferred immediately
- No guardian approval required
- Fund deactivated

## Deployment Instructions

### Prerequisites

- Clarinet CLI installed
- Stacks wallet with STX for deployment

### Steps

1. Clone or create project:
   ```bash
   clarinet new college-fund-project
   cd college-fund-project
   ```

2. Add contract file:
   ```bash
   cp college-fund-guardian.clar contracts/
   ```

3. Verify contract:
   ```bash
   clarinet check
   ```

4. Test locally:
   ```bash
   clarinet console
   ```

5. Deploy to testnet:
   ```bash
   clarinet deploy --testnet
   ```

6. Deploy to mainnet:
   ```bash
   clarinet deploy --mainnet
   ```

## Testing

### Unit Test Example

Create `tests/college-fund-guardian_test.ts`:

```typescript
import { describe, expect, it } from "vitest";

describe("College Fund Guardian", () => {
  it("creates a new fund", () => {
    const { result } = simnet.callPublicFn(
      "college-fund-guardian",
      "create-fund",
      [beneficiary, none(), none(), amount, maturity],
      deployer
    );
    expect(result).toBeOk(Cl.uint(1));
  });

  it("requires all guardians to approve withdrawal", () => {
    // Test approval logic
  });
});
```

Run tests:
```bash
npm test
```

## Security Considerations

1. **Guardian Trust**: Guardians have significant control; choose trustees carefully
2. **Maturity Block**: Set appropriate maturity dates based on expected education timeline
3. **Amount Limits**: No withdrawal limits enforced; guardians must validate amounts
4. **Contract Upgrades**: This contract is immutable once deployed
5. **Fund Recovery**: Only beneficiary can access funds after maturity; plan accordingly

## Use Cases

- **College Savings**: Parents saving for child's university education
- **Trust Fund Management**: Family trusts with oversight requirements
- **Scholarship Funds**: Organizations managing educational grants
- **Custodial Accounts**: Managed accounts with beneficiary access at maturity
- **Educational Grants**: Multi-party approval for research or study funding

## Best Practices

1. **Set Realistic Maturity Blocks**: Calculate approximate block heights for target dates
2. **Document Withdrawal Reasons**: Use clear descriptions for audit trails
3. **Regular Deposits**: Encourage consistent contributions to reach target amounts
4. **Guardian Communication**: Ensure all guardians are aware of their responsibilities
5. **Monitor Approvals**: Track pending requests to avoid delays
6. **Backup Plans**: Consider what happens if a guardian becomes unavailable

## Limitations

- No partial guardian approval thresholds (all or nothing)
- Cannot modify guardians after fund creation
- No automatic recurring deposits
- Maturity block cannot be changed after creation
- No interest or yield generation built-in

## Future Enhancements

Potential improvements for future versions:
- Threshold-based approvals (e.g., 2 of 3 guardians)
- Guardian replacement mechanism
- Automatic deposit scheduling
- Integration with DeFi protocols for yield
- Multi-currency support
- Withdrawal limits and velocity checks
- Time-locked approvals

## License

This contract is provided as-is for educational and development purposes. Review and audit thoroughly before deploying to mainnet with real funds.

## Support

For issues, questions, or contributions:
- Review the Clarity documentation: https://docs.stacks.co/clarity
- Check Stacks blockchain explorer for transaction history
- Test thoroughly on testnet before mainnet deployment

