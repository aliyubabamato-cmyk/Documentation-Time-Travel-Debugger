# Documentation-Time-Travel-Debugger

A blockchain-based system for tracking and analyzing the divergence between code documentation and actual implementation over time. This project provides smart contracts that measure documentation drift and identify outdated TODO comments in software projects.

## Overview

Documentation-Time-Travel-Debugger reconstructs what code actually did based on documentation that may reference outdated information, such as old README files that still mention deprecated dependencies or versions. The system uses two primary contracts to analyze code quality and documentation accuracy.

## Features

### 1. Comment-Code Divergence Meter
Measures the timeline split between what comments promise and what code actually delivers. This contract tracks:
- Comment creation timestamps
- Code modification timestamps
- Divergence scores between documentation and implementation
- Historical tracking of comment accuracy

### 2. TODO Archaeological Layer Analyzer
Carbon-dates TODO comments to identify technical debt. This contract provides:
- TODO comment registration with timestamps
- Age calculation for pending tasks
- Priority scoring based on comment age
- Historical analysis of unresolved items

## Smart Contracts

### comment-code-divergence-meter.clar
Tracks the relationship between code documentation and actual implementation, providing metrics on documentation accuracy and drift over time.

### todo-archaeological-layer-analyzer.clar
Analyzes TODO comments to identify long-standing technical debt and provides insights into unresolved development tasks.

## Technical Stack

- **Blockchain**: Stacks blockchain
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Testing**: Vitest

## Project Structure

```
Documentation-Time-Travel-Debugger/
├── contracts/               # Smart contract files (.clar)
├── tests/                   # Contract test files
├── settings/                # Network configuration files
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml            # Project configuration
├── package.json             # Node.js dependencies
└── README.md                # This file
```

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js (v14 or higher)
- Git

### Installation

1. Clone the repository:
```bash
git clone <repository-url>
cd Documentation-Time-Travel-Debugger
```

2. Install dependencies:
```bash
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

## Usage

### Deploying Contracts

1. Configure your network settings in `settings/` directory
2. Deploy to desired network using Clarinet:
```bash
clarinet deploy --network=<devnet|testnet|mainnet>
```

### Interacting with Contracts

Use Clarinet console to interact with the contracts:
```bash
clarinet console
```

## Contract Functions

### Comment-Code Divergence Meter
- `register-comment`: Register a new code comment
- `update-code-version`: Update code version when implementation changes
- `calculate-divergence`: Calculate divergence score between comment and code
- `get-comment-info`: Retrieve comment metadata
- `get-divergence-metrics`: Get overall divergence statistics

### TODO Archaeological Layer Analyzer
- `register-todo`: Register a new TODO comment
- `mark-todo-resolved`: Mark a TODO as completed
- `calculate-todo-age`: Calculate age of a TODO in blocks
- `get-todo-info`: Retrieve TODO metadata
- `get-ancient-todos`: List TODOs older than specified threshold
- `get-priority-score`: Calculate priority based on age and context

## Development

### Running Tests
```bash
npm test
```

### Checking Contract Syntax
```bash
clarinet check
```

### Adding New Contracts
```bash
clarinet contract new <contract-name>
```

## Use Cases

1. **Code Review Automation**: Automatically flag comments that haven't been updated when code changes
2. **Technical Debt Tracking**: Identify and prioritize old TODO comments
3. **Documentation Quality Metrics**: Measure documentation accuracy over project lifetime
4. **Developer Analytics**: Track comment and TODO patterns across development cycles

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## License

This project is licensed under the MIT License.

## Acknowledgments

Built with Clarinet and the Stacks blockchain ecosystem.

## Support

For issues, questions, or contributions, please open an issue in the GitHub repository.
