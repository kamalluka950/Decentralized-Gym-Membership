# 🏋️ Decentralized Gym Membership

A Clarity smart contract for NFT-based gym membership passes with time-limited access on the Stacks blockchain.

## 🚀 Features

- 🎫 **NFT Membership Passes**: Unique tokens for gym access
- ⏰ **Time-Limited Access**: Memberships expire after specified block height
- 💰 **Multiple Membership Types**: Basic, Premium, and VIP tiers
- 🔄 **Transferable**: Members can transfer their passes
- 📈 **Extendable**: Extend membership duration with additional payment
- 👨‍💼 **Admin Controls**: Revoke memberships and set pricing

## 📋 Contract Functions

### 🔍 Read-Only Functions

- `get-membership-data(token-id)` - Get complete membership information
- `is-membership-active(token-id)` - Check if membership is currently valid
- `get-membership-expiry(token-id)` - Get expiration block height
- `get-membership-type(token-id)` - Get membership tier
- `get-membership-price(membership-type)` - Get price for membership type

### 💳 Public Functions

- `purchase-membership(membership-type, duration-blocks)` - Buy a new membership
- `mint-membership(recipient, membership-type, duration-blocks)` - Admin mint
- `extend-membership(token-id, additional-blocks)` - Extend existing membership
- `transfer(token-id, sender, recipient)` - Transfer membership to another user
- `check-gym-access(token-id)` - Verify access and get membership details
- `revoke-membership(token-id)` - Admin revoke membership
- `set-membership-price(membership-type, price)` - Admin set pricing

## 🎯 Membership Types & Pricing

| Type | Price (STX) | Description |
|------|-------------|-------------|
| **basic** | 1.0 STX | 🥉 Standard gym access |
| **premium** | 2.0 STX | 🥈 Enhanced facilities |
| **vip** | 5.0 STX | 🥇 Full access + perks |

## 🛠️ Usage Examples

### Purchase a Membership
```clarity
(contract-call? .Decentralized-Gym-Membership purchase-membership "premium" u1000)
```

### Check Gym Access
```clarity
(contract-call? .Decentralized-Gym-Membership check-gym-access u1)
```

### Extend Membership
```clarity
(contract-call? .Decentralized-Gym-Membership extend-membership u1 u500)
```

### Transfer Membership
```clarity
(contract-call? .Decentralized-Gym-Membership transfer u1 'SP1... 'SP2...)
```

## 🔧 Setup & Deployment

### Prerequisites
- Clarinet CLI installed
- Stacks wallet configured

### Development
```bash
# Clone the repository
git clone https://github.com/your-username/Decentralized-Gym-Membership.git
cd Decentralized-Gym-Membership

# Check contract syntax
clarinet check

# Run tests
clarinet test

# Deploy to testnet
clarinet deploy --testnet
```

## 🧪 Testing

Run the included test suite:
```bash
clarinet test
```

## 📊 Block Height Mechanics

- Memberships are time-bound using Stacks block height
- Average block time: ~10 minutes
- Example: 1000 blocks ≈ 7 days
- Current block height checked via `stacks-block-height`

## 🔐 Security Features

- ✅ Owner-only administrative functions
- ✅ Membership expiry validation
- ✅ Transfer restrictions for expired memberships
- ✅ Payment verification before minting

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests
5. Submit a pull request

## 📄 License

MIT License - see LICENSE file for details

## 🌟 Acknowledgments

Built with Clarity smart contracts on the Stacks blockchain.
