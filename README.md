## Overview

EquipX is a blockchain-based medical equipment leasing protocol built on the Stacks network using Clarity smart contracts. The system tokenizes medical equipment usage, enabling transparent and automated leasing agreements between equipment providers and healthcare facilities.

## Features

### Core Functionality
- **Equipment Tokenization**: Convert physical medical devices into digital tokens
- **Automated Leasing**: Smart contract-based lease agreements with built-in enforcement
- **Usage Tracking**: Monitor equipment utilization and maintenance schedules
- **Payment Management**: Automated lease payments and deposit handling
- **Access Control**: Role-based permissions for lessors, lessees, and administrators

### Equipment Management
- Register new medical equipment with detailed specifications
- Track equipment status (available, leased, maintenance, retired)
- Monitor usage hours and maintenance requirements
- Set pricing models and lease terms

### Leasing Operations
- Create lease agreements with customizable terms
- Handle security deposits and payments
- Automatic lease renewal and termination
- Dispute resolution mechanisms

## Smart Contract Architecture

The protocol consists of a single comprehensive smart contract (`medical-equipment-leasing.clar`) that handles:

1. **Equipment Registry**: Stores equipment metadata and specifications
2. **Lease Management**: Manages active and historical lease agreements
3. **User Management**: Tracks lessors, lessees, and their permissions
4. **Payment Processing**: Handles deposits, payments, and refunds
5. **Event Logging**: Records all significant protocol events

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Stacks wallet for testing

### Installation
```bash
git clone <repository>
cd equipx
npm install
```

### Development
```bash
# Check contract syntax
clarinet check

# Run tests
npm test

# Deploy to local network
clarinet deploy --network devnet
```

## Usage Examples

### Register Equipment
Equipment providers can register their medical devices by calling the contract with device specifications, pricing, and availability.

### Create Lease Agreement
Healthcare facilities can browse available equipment and create lease agreements with automatic payment scheduling.

### Track Usage
Real-time monitoring of equipment usage helps optimize maintenance schedules and utilization rates.

## Contract Functions

### Public Functions
- `register-equipment`: Add new medical equipment to the registry
- `create-lease`: Establish a lease agreement between parties
- `make-payment`: Process lease payments
- `return-equipment`: Handle equipment returns and deposit refunds
- `update-equipment-status`: Modify equipment availability and status

### Read-Only Functions
- `get-equipment`: Retrieve equipment details
- `get-lease`: View lease agreement information
- `get-user-equipment`: List equipment owned by a user
- `get-active-leases`: View current lease agreements
- `calculate-lease-cost`: Estimate leasing costs

## Security Features

- Role-based access control
- Multi-signature support for high-value transactions
- Automated compliance checks
- Audit trail for all operations
- Emergency pause functionality

## Token Economics

The protocol uses STX tokens for all transactions, including:
- Security deposits
- Monthly lease payments
- Maintenance fees
- Platform fees

## Roadmap

- [ ] Integration with IoT devices for real-time usage tracking
- [ ] Insurance integration for equipment damage coverage
- [ ] Cross-chain compatibility
- [ ] Mobile application for equipment management
- [ ] Advanced analytics and reporting

## Support

For technical support and documentation, visit our [documentation portal](https://docs.equipx.io) or contact the development team.

## License

This project is licensed under the MIT License - see the LICENSE file for details.