# PaymentLink

A one-click invoice payment protocol built on Stacks blockchain with customizable checkout flows and wallet connection abstraction for seamless cryptocurrency payments.

## Overview

PaymentLink enables merchants to create payment invoices with customizable parameters, expiry dates, and automated payment processing. The protocol abstracts wallet connectivity complexity while providing a secure, transparent payment infrastructure with built-in receipt generation and merchant tracking.

## Features

- **Invoice Creation**: Generate payment invoices with customizable amounts, descriptions, and optional metadata
- **Expiry Management**: Set optional expiration blocks for time-sensitive invoices
- **Automated Payment Processing**: Handle STX transfers with automatic fee calculation and distribution
- **Platform Fee System**: Configurable platform fee (default 2.5%) with owner-controlled updates
- **Payment Receipts**: Automatic generation of detailed payment records with breakdowns
- **Merchant Dashboard Support**: Track all invoices per merchant with indexed lookup
- **Invoice Lifecycle Management**: Support for cancellation and refund operations
- **Status Tracking**: Real-time invoice status (active, paid, cancelled, refunded)
- **Payment Validation**: Built-in checks for invoice status, expiry, and payment amounts

## Technical Specifications

### Blockchain Details
- **Blockchain**: Stacks
- **Language**: Clarity
- **Clarity Version**: 3
- **Epoch**: Latest

### Contract Architecture

#### Data Structures

**Invoices Map**
```clarity
{
  invoice-id: uint,
  merchant: principal,
  amount: uint,
  description: (string-utf8 256),
  status: (string-ascii 20),
  created-at: uint,
  paid-at: (optional uint),
  payer: (optional principal),
  expiry-height: (optional uint),
  custom-data: (optional (string-utf8 512))
}
```

**Payment Receipts Map**
```clarity
{
  invoice-id: uint,
  amount-paid: uint,
  platform-fee: uint,
  merchant-received: uint,
  payment-block: uint
}
```

#### Platform Fee

The platform operates on a basis-point fee system:
- Default fee: 250 basis points (2.5%)
- Maximum allowed: 1000 basis points (10%)
- Configurable by contract owner only

#### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Operation restricted to contract owner |
| u101 | err-not-found | Invoice or resource not found |
| u102 | err-already-paid | Invoice already paid |
| u103 | err-insufficient-amount | Payment amount insufficient |
| u104 | err-invalid-amount | Invalid amount provided |
| u105 | err-unauthorized | Unauthorized operation |
| u106 | err-invoice-expired | Invoice has expired |
| u107 | err-invoice-inactive | Invoice is not in active status |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or later)
- [Node.js](https://nodejs.org/) (v16 or later, optional for testing)
- [Stacks CLI](https://docs.stacks.co/docs/write-smart-contracts/cli-wallet-quickstart) (for deployment)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd PaymentLink
```

2. Navigate to the contract directory:
```bash
cd PaymentLink_contract
```

3. Install dependencies (if using npm for testing):
```bash
npm install
```

4. Verify the contract:
```bash
clarinet check
```

5. Run tests:
```bash
clarinet test
```

## Usage Examples

### Creating an Invoice

```clarity
;; Create a simple invoice
(contract-call? .PaymentLink create-invoice
  u1000000 ;; 1 STX in microSTX
  u"Payment for web development services"
  none ;; No expiry
  none ;; No custom data
)

;; Create an invoice with expiry (100 blocks from now)
(contract-call? .PaymentLink create-invoice
  u5000000 ;; 5 STX
  u"Premium subscription - Q1 2024"
  (some u100) ;; Expires in 100 blocks
  (some u"{\"order_id\": \"ORD-12345\", \"customer\": \"alice\"}")
)
```

### Paying an Invoice

```clarity
;; Pay invoice #1
(contract-call? .PaymentLink pay-invoice u1)
```

### Cancelling an Invoice (Merchant Only)

```clarity
;; Cancel invoice #2 (only merchant can cancel)
(contract-call? .PaymentLink cancel-invoice u2)
```

### Refunding a Payment (Merchant Only)

```clarity
;; Refund invoice #1 (only merchant can refund)
(contract-call? .PaymentLink refund-invoice u1)
```

### Querying Invoice Information

```clarity
;; Get invoice details
(contract-call? .PaymentLink get-invoice u1)

;; Get payment receipt
(contract-call? .PaymentLink get-payment-receipt u1)

;; Check if invoice is payable
(contract-call? .PaymentLink is-invoice-payable u1)

;; Get merchant's total invoice count
(contract-call? .PaymentLink get-merchant-invoice-count 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Get merchant's invoice by index
(contract-call? .PaymentLink get-merchant-invoice
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  u0
)

;; Calculate payment breakdown for an amount
(contract-call? .PaymentLink calculate-payment-breakdown u1000000)
```

### Administrative Functions

```clarity
;; Update platform fee to 3% (300 basis points) - owner only
(contract-call? .PaymentLink set-platform-fee u300)

;; Get current platform fee
(contract-call? .PaymentLink get-platform-fee)

;; Get total number of invoices created
(contract-call? .PaymentLink get-total-invoices)
```

## Contract Functions Documentation

### Public Functions

#### create-invoice
Creates a new payment invoice.

**Parameters:**
- `amount` (uint): Payment amount in microSTX (1 STX = 1,000,000 microSTX)
- `description` (string-utf8 256): Invoice description
- `expiry-blocks` (optional uint): Number of blocks until expiry
- `custom-data` (optional string-utf8 512): Additional metadata in JSON or text format

**Returns:** `(response uint uint)` - Invoice ID on success

**Requirements:**
- Amount must be greater than 0

#### pay-invoice
Processes payment for an active invoice.

**Parameters:**
- `invoice-id` (uint): ID of the invoice to pay

**Returns:** `(response bool uint)` - True on success

**Requirements:**
- Invoice must exist and be in "active" status
- Invoice must not be expired
- Caller must have sufficient STX balance for the full amount plus fees

**Effects:**
- Transfers merchant amount to merchant address
- Transfers platform fee to contract owner
- Updates invoice status to "paid"
- Creates payment receipt

#### cancel-invoice
Cancels an active invoice (merchant only).

**Parameters:**
- `invoice-id` (uint): ID of the invoice to cancel

**Returns:** `(response bool uint)` - True on success

**Requirements:**
- Caller must be the merchant who created the invoice
- Invoice must be in "active" status

#### refund-invoice
Refunds a paid invoice (merchant only).

**Parameters:**
- `invoice-id` (uint): ID of the invoice to refund

**Returns:** `(response bool uint)` - True on success

**Requirements:**
- Caller must be the merchant who created the invoice
- Invoice must be in "paid" status
- Merchant must have sufficient STX balance to refund the merchant-received amount

**Effects:**
- Transfers the merchant-received amount back to the original payer
- Updates invoice status to "refunded"

**Note:** Platform fee is NOT refunded as it was already distributed to the contract owner

#### set-platform-fee
Updates the platform fee percentage (owner only).

**Parameters:**
- `new-fee-percent` (uint): New fee in basis points (250 = 2.5%)

**Returns:** `(response bool uint)` - True on success

**Requirements:**
- Caller must be the contract owner
- Fee must not exceed 1000 basis points (10%)

### Read-Only Functions

#### get-invoice
Retrieves invoice details by ID.

**Parameters:**
- `invoice-id` (uint): Invoice identifier

**Returns:** `(response (optional {...}) uint)` - Invoice data or none

#### get-payment-receipt
Retrieves payment receipt by invoice ID.

**Parameters:**
- `invoice-id` (uint): Invoice identifier

**Returns:** `(response (optional {...}) uint)` - Receipt data or none

#### get-merchant-invoice
Retrieves a specific invoice for a merchant by index.

**Parameters:**
- `merchant` (principal): Merchant address
- `index` (uint): Index in merchant's invoice list (0-based)

**Returns:** `(response (optional {invoice-id: uint}) uint)`

#### get-merchant-invoice-count
Gets the total number of invoices created by a merchant.

**Parameters:**
- `merchant` (principal): Merchant address

**Returns:** `(response uint uint)` - Count of invoices

#### get-platform-fee
Returns the current platform fee percentage in basis points.

**Returns:** `(response uint uint)` - Fee percentage (250 = 2.5%)

#### get-total-invoices
Returns the total number of invoices created across all merchants.

**Returns:** `(response uint uint)` - Total invoice count

#### is-invoice-payable
Checks if an invoice can be paid.

**Parameters:**
- `invoice-id` (uint): Invoice identifier

**Returns:** `(response bool uint)` - True if payable, false otherwise

**Validation:**
- Invoice must be in "active" status
- Invoice must not be expired (if expiry is set)

#### calculate-payment-breakdown
Calculates the fee breakdown for a given amount.

**Parameters:**
- `amount` (uint): Payment amount in microSTX

**Returns:** `(response {...} uint)` - Breakdown containing:
  - `total-amount`: Original amount
  - `platform-fee`: Fee amount going to platform
  - `merchant-receives`: Net amount merchant receives

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `PaymentLink_contract/settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Verify deployment:
```bash
clarinet console --testnet
```

### Mainnet Deployment

1. Ensure thorough testing on testnet

2. Configure mainnet settings in `PaymentLink_contract/settings/Mainnet.toml`

3. Review security considerations below

4. Deploy using Clarinet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

5. Verify contract on Stacks Explorer

### Post-Deployment Configuration

1. Verify the contract owner address
2. Set appropriate platform fee if different from default (2.5%)
3. Test invoice creation and payment flow with small amounts
4. Document the deployed contract address for integration

## Security Notes

### Best Practices

1. **Invoice Validation**: Always verify invoice status and expiry before attempting payment
2. **Amount Verification**: Double-check payment amounts in microSTX (1 STX = 1,000,000 microSTX)
3. **Merchant Verification**: Validate merchant addresses before creating invoices
4. **Fee Awareness**: Be aware of platform fees when calculating final amounts
5. **Refund Limitations**: Platform fees are not refunded; only merchant-received amounts

### Security Considerations

1. **Contract Owner**: The contract owner is set at deployment and cannot be changed. Ensure this address is secure and properly managed.

2. **STX Balance**: Merchants must maintain sufficient STX balance to process refunds. Refunds will fail if merchant balance is insufficient.

3. **No Partial Payments**: The contract requires full payment of the invoice amount. Partial payments are not supported.

4. **Immutable Invoice Data**: Once created, invoice amounts and descriptions cannot be modified. Cancel and create a new invoice if changes are needed.

5. **Front-Running Protection**: Invoice payments are processed atomically with built-in status checks to prevent double-payment attacks.

6. **Expiry Validation**: Invoice expiry is checked at payment time using block height, ensuring time-based constraints are enforced on-chain.

7. **Authorization Checks**: Refund and cancellation operations verify caller authorization to prevent unauthorized state changes.

### Audit Status

This contract has not undergone a formal security audit. Users should:
- Conduct their own security review before mainnet deployment
- Start with small transaction amounts for testing
- Consider engaging professional auditors for production use
- Monitor the contract for unexpected behavior

### Known Limitations

1. **No Invoice Modification**: Invoices cannot be edited after creation
2. **No Partial Refunds**: Refunds must be for the full merchant-received amount
3. **Platform Fee Non-Refundable**: Platform fees cannot be recovered in refund operations
4. **Single Payment**: Each invoice can only be paid once
5. **No Payment Delegation**: Payments must be made directly by the payer

## Integration

### Frontend Integration

To integrate PaymentLink into your application:

1. Use Stacks Connect for wallet integration
2. Generate invoice IDs and display payment links
3. Monitor invoice status using read-only functions
4. Implement payment confirmation UI based on transaction status

### Example Integration Flow

```javascript
// Example using @stacks/connect and @stacks/transactions

import { openContractCall } from '@stacks/connect';
import { uintCV, someCV, noneCV, stringUtf8CV } from '@stacks/transactions';

// Create invoice
const createInvoice = async (amount, description) => {
  const functionArgs = [
    uintCV(amount),
    stringUtf8CV(description),
    noneCV(),
    noneCV()
  ];

  await openContractCall({
    contractAddress: 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM',
    contractName: 'PaymentLink',
    functionName: 'create-invoice',
    functionArgs,
    onFinish: (data) => {
      console.log('Invoice created:', data);
    }
  });
};

// Pay invoice
const payInvoice = async (invoiceId) => {
  const functionArgs = [uintCV(invoiceId)];

  await openContractCall({
    contractAddress: 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM',
    contractName: 'PaymentLink',
    functionName: 'pay-invoice',
    functionArgs,
    onFinish: (data) => {
      console.log('Payment successful:', data);
    }
  });
};
```

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request with detailed description

## License

Please refer to the LICENSE file in the repository root.

## Support

For issues, questions, or contributions:
- Open an issue on GitHub
- Review existing documentation
- Check the Clarity language reference for syntax questions

## Resources

- [Stacks Documentation](https://docs.stacks.co/)
- [Clarity Language Reference](https://docs.stacks.co/docs/clarity/)
- [Clarinet Documentation](https://github.com/hirosystems/clarinet)
- [Stacks Explorer](https://explorer.stacks.co/)

---

Built with Clarity on Stacks blockchain.
