A decentralized platform where local craftspeople sell handmade goods directly to customers through token-gated storefronts with cooperative governance mechanisms.

## Overview

This smart contract enables artisans to create verified profiles, list their handcrafted products, and sell directly to buyers without intermediaries. The platform incorporates verification stakes, cooperative membership, rating systems, and transparent marketplace operations.

## Core Features

### Artisan Management
- **Registration**: Craftspeople can register with name and bio
- **Verification System**: Artisans stake 1 STX to become verified sellers
- **Cooperative Membership**: Verified artisans join the cooperative with voting shares
- **Profile Updates**: Artisans can modify their information anytime

### Product Listings
- **Create Listings**: Verified artisans post products with title, description, category, price, and quantity
- **Update Products**: Sellers can modify listing details and inventory
- **Toggle Availability**: Enable or disable listings without deletion
- **Featured Listings**: Admin can highlight select products
- **Stock Management**: Automatic inventory tracking with each sale

### Purchase System
- **Direct Purchases**: Buyers acquire products using STX tokens
- **Automatic Fee Distribution**: 2.5% marketplace fee with remainder to artisan
- **Purchase Records**: Complete transaction history maintained
- **Fulfillment Tracking**: Artisans mark orders as fulfilled
- **Balance Management**: Artisans accumulate earnings and withdraw anytime

### Rating & Reviews
- **Verified Reviews**: Only buyers who purchased can leave reviews
- **Star Ratings**: 1-5 star rating system
- **Written Feedback**: Buyers provide detailed comments
- **Aggregate Ratings**: Automatic calculation of artisan average ratings
- **Rating History**: All reviews permanently recorded

### Marketplace Analytics
- **Total Artisans**: Count of registered craftspeople
- **Sales Volume**: Cumulative number of transactions
- **Financial Tracking**: Total marketplace volume and revenue
- **Listing Statistics**: Active product count

## Smart Contract Functions

### Read-Only Functions

```clarity
(get-artisan (artisan principal))
(get-listing (listing-id uint))
(get-purchase (purchase-id uint))
(get-review (review-id uint))
(get-coop-member (member principal))
(get-artisan-balance (artisan principal))
(get-marketplace-stats)
(calculate-artisan-rating (artisan principal))
(has-purchased (buyer principal) (listing-id uint))
```

### Public Functions

**Artisan Operations:**
```clarity
(register-artisan (name (string-ascii 50)) (bio (string-utf8 500)))
(verify-artisan)
(join-cooperative (initial-shares uint))
(update-profile (name (string-ascii 50)) (bio (string-utf8 500)))
(withdraw-earnings (amount uint))
```

**Listing Management:**
```clarity
(create-listing (title (string-utf8 100)) (description (string-utf8 1000)) (category (string-ascii 30)) (price uint) (quantity uint))
(update-listing (listing-id uint) (title (string-utf8 100)) (description (string-utf8 1000)) (price uint) (quantity uint))
(toggle-listing (listing-id uint))
```

**Purchase Operations:**
```clarity
(purchase-product (listing-id uint) (quantity uint))
(fulfill-purchase (purchase-id uint))
(leave-review (listing-id uint) (rating uint) (comment (string-utf8 500)))
```

**Admin Functions:**
```clarity
(feature-listing (listing-id uint) (featured bool))
(withdraw-marketplace-revenue (amount uint))
```

## Data Structures

### Artisan Profile
- Name (50 character ASCII)
- Bio (500 character UTF-8)
- Verification status
- Stake amount
- Total sales count
- Rating sum and count
- Join timestamp
- Active status

### Product Listing
- Artisan principal
- Title (100 character UTF-8)
- Description (1000 character UTF-8)
- Category (30 character ASCII)
- Price in microSTX
- Quantity and sold count
- Creation and update timestamps
- Active and featured flags

### Purchase Record
- Listing ID reference
- Buyer and seller principals
- Quantity purchased
- Total price paid
- Transaction timestamp
- Fulfillment status

### Review Entry
- Purchase ID reference
- Listing ID reference
- Reviewer principal
- Artisan principal
- Rating (1-5)
- Comment (500 character UTF-8)
- Review timestamp

## Error Codes

- `u100`: Owner-only operation
- `u101`: Resource not found
- `u102`: Unauthorized access
- `u103`: Resource already exists
- `u104`: Invalid price value
- `u105`: Insufficient funds
- `u106`: Listing inactive
- `u107`: Already verified
- `u108`: Not verified
- `u109`: Invalid quantity
- `u110`: Insufficient stock
- `u111`: Review already exists
- `u112`: No purchase record
- `u113`: Invalid rating
- `u114`: Withdrawal failed
- `u115`: Already cooperative member
- `u116`: Not a member

## Economic Model

### Verification Stake
- **Amount**: 1,000,000 microSTX (1 STX)
- **Purpose**: Ensures artisan commitment and quality
- **Recovery**: Locked while verified

### Marketplace Fee
- **Rate**: 2.5% (250 basis points)
- **Calculation**: Applied to total purchase amount
- **Distribution**: Remainder goes to artisan balance

### Payment Flow
1. Buyer transfers full payment to contract
2. Contract calculates 2.5% fee
3. Artisan receives 97.5% in balance
4. Marketplace retains 2.5% as revenue
5. Artisan withdraws earnings anytime

## Usage Examples

### Register and Verify
```clarity
;; Register as artisan
(contract-call? .artisan-coop-market register-artisan "Jane Smith" u"Handwoven textiles and natural dye expert")

;; Stake 1 STX to verify
(contract-call? .artisan-coop-market verify-artisan)

;; Join cooperative
(contract-call? .artisan-coop-market join-cooperative u10)
```

### Create and Sell Product
```clarity
;; Create listing
(contract-call? .artisan-coop-market create-listing 
  u"Handwoven Cotton Scarf"
  u"Beautiful indigo-dyed scarf made from organic cotton, handwoven on traditional loom"
  "textiles"
  u5000000
  u3)

;; Buyer purchases
(contract-call? .artisan-coop-market purchase-product u1 u1)

;; Artisan fulfills
(contract-call? .artisan-coop-market fulfill-purchase u1)
```

### Review and Withdraw
```clarity
;; Buyer leaves review
(contract-call? .artisan-coop-market leave-review u1 u5 u"Amazing quality and craftsmanship!")

;; Artisan withdraws earnings
(contract-call? .artisan-coop-market withdraw-earnings u4875000)
```

## Development

### Prerequisites
- Clarinet CLI installed
- Stacks blockchain knowledge
- Basic Clarity understanding

### Setup
```bash
# Check contract syntax
clarinet check

# Run tests
npm install
npm test

# Deploy to testnet
clarinet deploy --testnet
```

### Project Structure
```
artisan-marketplace/
├── contracts/
│   └── artisan-coop-market.clar
├── tests/
│   └── artisan-coop-market.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Security Considerations

1. **Verification Stakes**: Artisans must stake to prevent spam
2. **Purchase Validation**: Only verified artisans can list products
3. **Review Eligibility**: Only actual buyers can leave reviews
4. **Balance Isolation**: Each artisan's earnings tracked separately
5. **Admin Controls**: Limited to featuring listings and revenue withdrawal
6. **Stock Validation**: Prevents overselling inventory
7. **Price Validation**: Ensures positive prices

## Future Enhancements

- Dispute resolution mechanism
- Multi-signature cooperative governance
- Escrow for high-value transactions
- Artisan reputation levels
- Bulk purchase discounts
- Seasonal marketplace events
- NFT certificates of authenticity
- Cross-chain payment options

## License

MIT License - See LICENSE file for details

## Contributing

Contributions welcome! Please submit pull requests or open issues for bugs and feature requests.

## Contact

For questions or support, please open an issue in the repository.
