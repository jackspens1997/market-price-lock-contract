# Market Price Lock Contract

A blockchain-based futures-style smart contract system enabling farmers to lock in crop prices ahead of harvest, providing price certainty and risk management in agricultural markets.

## Overview

The Market Price Lock Contract system provides a decentralized solution for agricultural price hedging, allowing farmers to secure future crop prices and protect against market volatility. This system eliminates intermediaries while ensuring transparent, automated settlement based on actual market conditions at delivery time.

## System Architecture

The system consists of two primary smart contracts working in tandem:

### 1. Price Lock Agreement Contract
Manages the creation and storage of price lock agreements between farmers and buyers. Each agreement defines:
- **Agreed Price**: The locked-in price per unit of crop
- **Delivery Time**: The agreed-upon delivery/settlement block height
- **Crop Quantity**: Amount of crop covered by the agreement
- **Participant Details**: Contract parties and their stakes

### 2. Settlement Engine Contract
Handles the automated settlement process by:
- Comparing agreed prices with final market prices
- Calculating payouts or penalties based on price differentials
- Executing transfers upon delivery time
- Ensuring fair settlement for all parties

## Key Features

- **Price Certainty**: Farmers lock in prices months before harvest
- **Transparent Settlement**: Automated, blockchain-verified settlement process
- **Risk Management**: Protection against adverse price movements
- **Trustless Execution**: Smart contract automation removes counterparty risk
- **Immutable Records**: Permanent, auditable agreement history

## Use Cases

1. **Farmer Protection**: Lock in profitable prices during planting season
2. **Buyer Price Stability**: Secure crop supply at known costs
3. **Market Speculation**: Third parties can participate in agricultural futures
4. **Cooperative Agreements**: Groups of farmers can collectively hedge

## Technical Stack

- **Blockchain**: Stacks blockchain
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Testing**: Vitest

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js v16 or higher
- Git

### Installation

```bash
# Clone the repository
git clone https://github.com/jackspens1997/market-price-lock-contract.git

# Navigate to project directory
cd market-price-lock-contract

# Install dependencies
npm install
```

### Running Tests

```bash
# Check contract syntax
clarinet check

# Run test suite
clarinet test

# Run with coverage
npm test
```

## Contract Structure

```
contracts/
├── price-lock-agreement.clar    # Agreement creation and management
└── settlement-engine.clar        # Settlement processing and execution
```

## Smart Contract Functions

### Price Lock Agreement
- `create-agreement`: Initialize new price lock contract
- `get-agreement`: Retrieve agreement details
- `cancel-agreement`: Cancel agreement (before delivery time)
- `update-market-price`: Update reference market price

### Settlement Engine
- `execute-settlement`: Process settlement at delivery time
- `calculate-payout`: Compute settlement amounts
- `claim-payout`: Withdraw settlement proceeds
- `get-settlement-status`: Check settlement state

## Security Considerations

- All agreements are immutable after creation (within defined parameters)
- Settlement can only occur at or after specified delivery time
- Funds are held in escrow until settlement
- Price oracle integration ensures accurate market price references

## Development

```bash
# Create new contract
clarinet contract new <contract-name>

# Run syntax check
clarinet check

# Deploy to testnet
clarinet deploy --testnet
```

## Roadmap

- [ ] Oracle integration for real-time price feeds
- [ ] Multi-crop support with standardized commodity codes
- [ ] Advanced hedging strategies (options, spreads)
- [ ] Mobile dApp for farmer accessibility
- [ ] Insurance pool for extreme market events

## Contributing

Contributions are welcome! Please follow these steps:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Contact

Project Maintainer: jackspens1997
GitHub: [@jackspens1997](https://github.com/jackspens1997)

## Acknowledgments

- Stacks blockchain community
- Clarity language developers
- Agricultural futures market experts
- Open-source contributors
