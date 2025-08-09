# DividendSynth

A Clarity smart contract on the Stacks blockchain that creates synthetic exposure to traditional assets while simulating dividend-paying stock behavior. Users can mint synthetic tokens backed by STX collateral and earn dividend-like rewards over time.

## Features

- **Synthetic Asset Creation**: Mint synthetic tokens representing traditional assets (AAPL, MSFT, TSLA, etc.)
- **Collateralized Positions**: STX-backed synthetic assets with minimum 150% collateralization ratio
- **Dividend Simulation**: Earn dividend-like rewards based on synthetic token holdings
- **Multi-Asset Support**: Support for multiple asset types with independent pricing
- **Oracle Integration**: Price feeds from authorized oracles for accurate asset pricing
- **SIP-010 Compliance**: Fully compatible with Stacks fungible token standard
- **Position Management**: Mint, burn, and transfer synthetic tokens with full position tracking

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Token Standard**: SIP-010 Fungible Token
- **Token Symbol**: DSYN
- **Decimals**: 6
- **Minimum Collateral Ratio**: 150%
- **Dividend Rate**: 0.5% per block period (configurable)
- **Precision**: 6 decimal places (1,000,000 units)

## Installation

### Prerequisites

- [Clarinet](https://docs.hiro.so/clarinet) - Stacks smart contract development tool
- [Node.js](https://nodejs.org/) (v16 or higher)
- [npm](https://www.npmjs.com/) or [yarn](https://yarnpkg.com/)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd DividendSynth
```

2. Navigate to the contract directory:
```bash
cd DividendSynth_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
npm test
```

5. Check contract syntax:
```bash
clarinet check
```

## Usage Examples

### Basic Contract Interaction

#### 1. Initialize the Contract
```clarity
;; Initialize with default asset prices (contract owner only)
(contract-call? .DividendSynth initialize)
```

#### 2. Mint Synthetic Tokens
```clarity
;; Mint AAPL synthetic tokens with 1000 STX collateral
(contract-call? .DividendSynth mint-synthetic "AAPL" u1000000000)
```

#### 3. Claim Dividends
```clarity
;; Claim accumulated dividends
(contract-call? .DividendSynth claim-dividends)
```

#### 4. Burn Synthetic Tokens
```clarity
;; Burn 500 synthetic tokens and withdraw collateral
(contract-call? .DividendSynth burn-synthetic u500000000)
```

### Read-Only Functions

#### Check User Position
```clarity
;; Get user's position details
(contract-call? .DividendSynth get-position 'SP1HTBVD3JG9C05J7HBJTHGR0GGW7KX0Q42NB83S4)
```

#### Check Asset Price
```clarity
;; Get current AAPL price
(contract-call? .DividendSynth get-asset-price "AAPL")
```

#### Calculate Pending Dividends
```clarity
;; Check pending dividends for user
(contract-call? .DividendSynth get-pending-dividends 'SP1HTBVD3JG9C05J7HBJTHGR0GGW7KX0Q42NB83S4)
```

## Contract Functions Documentation

### Public Functions

#### `initialize()`
Initializes the contract with default asset prices and sets up the contract owner as an authorized oracle.
- **Access**: Contract owner only
- **Returns**: `(ok true)` on success

#### `mint-synthetic(asset-type, stx-amount)`
Mints synthetic tokens by providing STX collateral.
- **Parameters**:
  - `asset-type`: String identifier for the asset (e.g., "AAPL")
  - `stx-amount`: Amount of STX to use as collateral (in microSTX)
- **Returns**: Amount of synthetic tokens minted
- **Requirements**: Minimum 150% collateralization ratio

#### `burn-synthetic(synthetic-amount)`
Burns synthetic tokens and returns proportional collateral.
- **Parameters**:
  - `synthetic-amount`: Amount of synthetic tokens to burn
- **Returns**: Amount of STX collateral returned
- **Requirements**: User must own sufficient synthetic tokens

#### `claim-dividends()`
Claims accumulated dividend rewards based on holdings and time elapsed.
- **Returns**: Amount of dividend tokens minted
- **Requirements**: Must have active synthetic position

#### `update-asset-price(asset-type, new-price)`
Updates the price of a specific asset (oracle function).
- **Parameters**:
  - `asset-type`: Asset identifier
  - `new-price`: New price in 6-decimal precision
- **Access**: Authorized oracles only

#### `add-oracle(oracle-address)`
Adds a new authorized oracle address.
- **Parameters**:
  - `oracle-address`: Principal address of the new oracle
- **Access**: Contract owner only

#### `transfer(amount, sender, recipient, memo)`
Transfers synthetic tokens between addresses.
- **Parameters**:
  - `amount`: Amount to transfer
  - `sender`: Sender's principal
  - `recipient`: Recipient's principal
  - `memo`: Optional memo buffer

### Read-Only Functions

#### `get-position(user)`
Returns user's position details including collateral, synthetic amount, and last dividend claim.

#### `get-asset-price(asset-type)`
Returns current price data for specified asset including price, last update, and volatility.

#### `get-balance(user)`
Returns user's synthetic token balance.

#### `get-total-supply()`
Returns total supply of synthetic tokens.

#### `get-pending-dividends(user)`
Calculates pending dividend amount for a user.

#### `get-collateral-ratio(user)`
Calculates user's current collateralization ratio.

#### `get-dividend-history(user, block)`
Returns dividend claim history for a specific user and block.

## Deployment Guide

### Local Development (Clarinet)

1. Start local development environment:
```bash
clarinet console
```

2. Deploy contract in console:
```clarity
::deploy_contract DividendSynth contracts/DividendSynth.clar
```

3. Initialize the contract:
```clarity
(contract-call? .DividendSynth initialize)
```

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

## Security Notes

### Important Considerations

- **Collateralization Risk**: Positions with collateralization ratios below 150% may be at risk during price volatility
- **Oracle Dependency**: Asset prices depend on authorized oracles; ensure oracle reliability and security
- **Price Feed Security**: Only authorized oracles can update prices; unauthorized price manipulation is prevented
- **Integer Overflow Protection**: All calculations use safe arithmetic operations
- **Access Control**: Critical functions are protected by appropriate access controls

### Best Practices

1. **Monitor Collateralization**: Keep collateral ratios well above 150% to account for price volatility
2. **Regular Dividend Claims**: Claim dividends regularly to compound rewards
3. **Oracle Verification**: Verify oracle addresses and their reliability before interaction
4. **Price Validation**: Always validate asset prices before large position changes
5. **Position Management**: Monitor positions during high volatility periods

### Risk Factors

- **Smart Contract Risk**: As with all smart contracts, there may be undiscovered vulnerabilities
- **Liquidation Risk**: Insufficient collateralization may result in position closure
- **Oracle Risk**: Price feed failures could affect contract functionality
- **Market Risk**: Synthetic assets may not perfectly track underlying asset performance

## Error Codes

- `u100`: `ERR-NOT-AUTHORIZED` - Caller not authorized for this operation
- `u101`: `ERR-INSUFFICIENT-BALANCE` - Insufficient token or collateral balance
- `u102`: `ERR-INVALID-AMOUNT` - Invalid amount specified (zero or negative)
- `u103`: `ERR-ASSET-NOT-FOUND` - Specified asset type not found
- `u104`: `ERR-DIVIDEND-CALCULATION-FAILED` - Dividend calculation error
- `u105`: `ERR-PRICE-UPDATE-FAILED` - Price update operation failed

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Ensure all tests pass
6. Submit a pull request

## License

This project is licensed under the MIT License. See LICENSE file for details.

## Support

For questions, issues, or support:
- Create an issue on the GitHub repository
- Join the Stacks community discussions
- Review the [Clarity documentation](https://docs.stacks.co/clarity)

---

**Disclaimer**: This smart contract is for educational and experimental purposes. Users should conduct thorough testing and security audits before using in production environments. The developers are not responsible for any losses incurred through the use of this contract.