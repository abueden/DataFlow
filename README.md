# DataFlow Protocol

A decentralized bandwidth trading protocol built on Stacks blockchain using Clarity smart contracts.

## Overview

DataFlow enables users to trade bandwidth in a peer-to-peer marketplace. Users can offer their unused bandwidth for sale, purchase bandwidth from others, or cash out their bandwidth holdings back to the protocol.

## Key Features

- **Decentralized Marketplace**: List and trade bandwidth without intermediaries
- **Dynamic Pricing**: Providers set their own asking prices
- **Service Fees**: Protocol charges configurable service fees on transactions
- **Cashout Mechanism**: Convert bandwidth back to tokens at protocol rates
- **Transaction History**: Track all user trading activities
- **Emergency Controls**: Admin can pause protocol during emergencies
- **Batch Transfers**: Send bandwidth to multiple recipients in one transaction

## Contract Architecture

### Data Variables

- `bandwidth-price`: Base price for bandwidth (default: 100 tokens)
- `user-bandwidth-limit`: Maximum bandwidth per user (default: 10,000 units)
- `service-charge`: Transaction fee percentage (default: 5%)
- `cashout-percentage`: Percentage received when cashing out (default: 90%)
- `bandwidth-pool-limit`: Maximum total bandwidth in active marketplace (default: 1,000,000 units)
- `protocol-paused`: Emergency stop flag

### Data Maps

- `user-bandwidth-stock`: Tracks each user's bandwidth holdings
- `user-token-reserve`: Tracks each user's token balance
- `bandwidth-marketplace`: Stores active bandwidth offers with prices
- `user-transaction-history`: Records total sold, bought, and cashed-out amounts

## Core Functions

### Trading Functions

#### `offer-bandwidth`
List bandwidth for sale in the marketplace.

```clarity
(offer-bandwidth (stock uint) (asking-price uint))
```

- **Parameters**: 
  - `stock`: Amount of bandwidth to offer
  - `asking-price`: Price per unit of bandwidth
- **Checks**: User has sufficient bandwidth, price is valid

#### `withdraw-bandwidth-offer`
Remove bandwidth from the marketplace.

```clarity
(withdraw-bandwidth-offer (stock uint))
```

#### `acquire-bandwidth`
Purchase bandwidth from a provider.

```clarity
(acquire-bandwidth (provider principal) (stock uint))
```

- **Parameters**:
  - `provider`: Address of bandwidth seller
  - `stock`: Amount to purchase
- **Fees**: Includes service charge added to base cost

#### `cashout-bandwidth`
Convert bandwidth back to tokens at protocol rate.

```clarity
(cashout-bandwidth (stock uint))
```

- Returns 90% of bandwidth value (configurable)
- Bandwidth returns to protocol admin pool

### New Functions

#### `deposit-tokens`
Add tokens to your trading reserve.

```clarity
(deposit-tokens (amount uint))
```

#### `withdraw-tokens`
Remove tokens from your trading reserve.

```clarity
(withdraw-tokens (amount uint))
```

#### `batch-transfer-bandwidth`
Send bandwidth to multiple recipients in one transaction.

```clarity
(batch-transfer-bandwidth (recipients (list 10 {recipient: principal, amount: uint})))
```

- **Example**:
```clarity
(batch-transfer-bandwidth 
  (list 
    {recipient: 'SP123..., amount: u100}
    {recipient: 'SP456..., amount: u200}
  ))
```

#### `toggle-protocol-pause`
Emergency stop mechanism (admin only).

```clarity
(toggle-protocol-pause)
```

### Admin Functions

#### `modify-bandwidth-price`
Update the base bandwidth price.

```clarity
(modify-bandwidth-price (price uint))
```

#### `modify-service-charge`
Adjust service fee percentage (0-100%).

```clarity
(modify-service-charge (charge uint))
```

#### `modify-cashout-percentage`
Change cashout payout percentage (0-100%).

```clarity
(modify-cashout-percentage (percentage uint))
```

#### `modify-bandwidth-pool-limit`
Update maximum marketplace pool size.

```clarity
(modify-bandwidth-pool-limit (limit uint))
```

#### `modify-user-limit`
Set per-user bandwidth holding limit.

```clarity
(modify-user-limit (limit uint))
```

### Read-Only Functions

- `fetch-bandwidth-price`: Get current base price
- `fetch-service-charge`: Get service fee percentage
- `fetch-cashout-percentage`: Get cashout payout rate
- `fetch-user-bandwidth`: Check user's bandwidth balance
- `fetch-user-reserve`: Check user's token balance
- `fetch-bandwidth-offer`: View a provider's marketplace listing
- `fetch-user-limit`: Get per-user bandwidth limit
- `fetch-active-pool`: Get total bandwidth in marketplace
- `fetch-pool-limit`: Get maximum pool capacity
- `fetch-user-history`: Get user's transaction statistics
- `fetch-protocol-status`: Check if protocol is paused

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-admin-only | Unauthorized admin action |
| u101 | err-insufficient-bandwidth | Not enough bandwidth |
| u102 | err-transfer-error | Transfer failed |
| u103 | err-price-error | Invalid price |
| u104 | err-amount-error | Invalid amount |
| u105 | err-percentage-error | Percentage out of range |
| u106 | err-cashout-error | Cashout failed |
| u107 | err-identical-user | Cannot trade with self |
| u108 | err-pool-limit-reached | Pool capacity exceeded |
| u109 | err-invalid-pool-limit | Invalid pool limit |
| u110 | err-no-offer | No marketplace offer found |
| u111 | err-insufficient-reserve | Not enough tokens in reserve |

## Usage Example

### Basic Trading Workflow

```clarity
;; 1. Deposit tokens to your reserve
(contract-call? .dataflow deposit-tokens u10000)

;; 2. Offer bandwidth for sale
(contract-call? .dataflow offer-bandwidth u500 u150)

;; 3. Another user purchases your bandwidth
(contract-call? .dataflow acquire-bandwidth 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 u100)

;; 4. Check your transaction history
(contract-call? .dataflow fetch-user-history tx-sender)

;; 5. Cashout remaining bandwidth
(contract-call? .dataflow cashout-bandwidth u400)

;; 6. Withdraw tokens
(contract-call? .dataflow withdraw-tokens u5000)
```

## Security Features

- **Admin-only controls**: Critical parameters protected by admin authentication
- **Input validation**: All amounts, prices, and percentages validated
- **Balance checks**: Prevents overspending and insufficient balance errors
- **Self-trading prevention**: Users cannot trade with themselves
- **Pool limits**: Prevents marketplace overflow
- **Emergency pause**: Admin can halt all trading during security incidents

## Economics

### Fee Structure

- **Service Charge**: 5% fee on all purchases (configurable)
- **Cashout Penalty**: 10% penalty when cashing out (receive 90%)
- All fees collected go to protocol admin reserve

### Example Transaction

Purchasing 100 units at 150 tokens/unit with 5% service charge:

- Base cost: 100 × 150 = 15,000 tokens
- Service charge: 15,000 × 5% = 750 tokens
- **Total cost: 15,750 tokens**
- Provider receives: 15,000 tokens
- Protocol receives: 750 tokens

## Development

### Prerequisites

- Stacks blockchain node
- Clarity CLI tools
- Clarinet for testing

### Testing

```bash
clarinet test
```

### Deployment

```bash
clarinet deploy
```
