;; Artisan Cooperative Marketplace
;; A decentralized platform where local craftspeople sell their handmade goods
;; through token-gated storefronts with cooperative governance

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-price (err u104))
(define-constant err-insufficient-funds (err u105))
(define-constant err-listing-inactive (err u106))
(define-constant err-already-verified (err u107))
(define-constant err-not-verified (err u108))
(define-constant err-invalid-quantity (err u109))
(define-constant err-insufficient-stock (err u110))
(define-constant err-review-exists (err u111))
(define-constant err-no-purchase (err u112))
(define-constant err-invalid-rating (err u113))
(define-constant err-withdrawal-failed (err u114))
(define-constant err-already-member (err u115))
(define-constant err-not-member (err u116))

;; Marketplace fee percentage (2.5%)
(define-constant marketplace-fee u250)
(define-constant fee-divisor u10000)

;; Minimum stake for artisan verification
(define-constant verification-stake u1000000)

;; Data Variables
(define-data-var listing-nonce uint u0)
(define-data-var purchase-nonce uint u0)
(define-data-var review-nonce uint u0)
(define-data-var total-artisans uint u0)
(define-data-var total-sales uint u0)
(define-data-var total-volume uint u0)
(define-data-var marketplace-revenue uint u0)

;; Data Maps

;; Artisan profiles with verification status
(define-map artisans
  principal
  {
    name: (string-ascii 50),
    bio: (string-utf8 500),
    verified: bool,
    stake: uint,
    total-sales: uint,
    rating-sum: uint,
    rating-count: uint,
    joined-at: uint,
    active: bool
  }
)

;; Cooperative membership tracking
(define-map coop-members
  principal
  {
    shares: uint,
    joined-height: uint,
    voting-power: uint,
    member-id: uint
  }
)

;; Product listings by artisans
(define-map listings
  uint
  {
    artisan: principal,
    title: (string-utf8 100),
    description: (string-utf8 1000),
    category: (string-ascii 30),
    price: uint,
    quantity: uint,
    sold: uint,
    created-at: uint,
    updated-at: uint,
    active: bool,
    featured: bool
  }
)

;; Purchase records
(define-map purchases
  uint
  {
    listing-id: uint,
    buyer: principal,
    seller: principal,
    quantity: uint,
    total-price: uint,
    timestamp: uint,
    fulfilled: bool
  }
)

;; Customer reviews and ratings
(define-map reviews
  uint
  {
    purchase-id: uint,
    listing-id: uint,
    reviewer: principal,
    artisan: principal,
    rating: uint,
    comment: (string-utf8 500),
    timestamp: uint
  }
)

;; Track buyer purchases for review eligibility
(define-map buyer-purchases
  { buyer: principal, listing-id: uint }
  { purchased: bool, purchase-id: uint }
)

;; Track artisan earnings
(define-map artisan-balances
  principal
  uint
)

;; Listing ownership index
(define-map artisan-listing-count
  principal
  uint
)

;; Read-only functions

(define-read-only (get-artisan (artisan principal))
  (map-get? artisans artisan)
)

(define-read-only (get-listing (listing-id uint))
  (map-get? listings listing-id)
)

(define-read-only (get-purchase (purchase-id uint))
  (map-get? purchases purchase-id)
)

(define-read-only (get-review (review-id uint))
  (map-get? reviews review-id)
)

(define-read-only (get-coop-member (member principal))
  (map-get? coop-members member)
)

(define-read-only (get-artisan-balance (artisan principal))
  (default-to u0 (map-get? artisan-balances artisan))
)

(define-read-only (get-marketplace-stats)
  {
    total-artisans: (var-get total-artisans),
    total-sales: (var-get total-sales),
    total-volume: (var-get total-volume),
    marketplace-revenue: (var-get marketplace-revenue),
    listing-count: (var-get listing-nonce)
  }
)

(define-read-only (calculate-artisan-rating (artisan principal))
  (let
    (
      (profile (unwrap! (map-get? artisans artisan) (ok u0)))
      (rating-count (get rating-count profile))
      (rating-sum (get rating-sum profile))
    )
    (if (> rating-count u0)
      (ok (/ (* rating-sum u100) rating-count))
      (ok u0)
    )
  )
)

(define-read-only (has-purchased (buyer principal) (listing-id uint))
  (default-to false
    (get purchased (map-get? buyer-purchases { buyer: buyer, listing-id: listing-id }))
  )
)

(define-read-only (get-listing-nonce)
  (var-get listing-nonce)
)

(define-read-only (get-purchase-nonce)
  (var-get purchase-nonce)
)

(define-read-only (get-review-nonce)
  (var-get review-nonce)
)

;; Public functions

;; Register as an artisan
(define-public (register-artisan (name (string-ascii 50)) (bio (string-utf8 500)))
  (let
    (
      (caller tx-sender)
    )
    (asserts! (is-none (map-get? artisans caller)) err-already-exists)
    (map-set artisans caller
      {
        name: name,
        bio: bio,
        verified: false,
        stake: u0,
        total-sales: u0,
        rating-sum: u0,
        rating-count: u0,
        joined-at: stacks-block-height,
        active: true
      }
    )
    (var-set total-artisans (+ (var-get total-artisans) u1))
    (ok true)
  )
)

;; Verify artisan status with stake
(define-public (verify-artisan)
  (let
    (
      (caller tx-sender)
      (profile (unwrap! (map-get? artisans caller) err-not-found))
    )
    (asserts! (not (get verified profile)) err-already-verified)
    (try! (stx-transfer? verification-stake caller (as-contract tx-sender)))
    (map-set artisans caller
      (merge profile { verified: true, stake: verification-stake })
    )
    (ok true)
  )
)

;; Join cooperative membership
(define-public (join-cooperative (initial-shares uint))
  (let
    (
      (caller tx-sender)
      (profile (unwrap! (map-get? artisans caller) err-not-found))
      (member-id (+ (var-get total-artisans) u1))
    )
    (asserts! (get verified profile) err-not-verified)
    (asserts! (is-none (map-get? coop-members caller)) err-already-member)
    (asserts! (> initial-shares u0) err-invalid-quantity)
    (map-set coop-members caller
      {
        shares: initial-shares,
        joined-height: stacks-block-height,
        voting-power: initial-shares,
        member-id: member-id
      }
    )
    (ok true)
  )
)

;; Create a product listing
(define-public (create-listing
    (title (string-utf8 100))
    (description (string-utf8 1000))
    (category (string-ascii 30))
    (price uint)
    (quantity uint)
  )
  (let
    (
      (caller tx-sender)
      (listing-id (+ (var-get listing-nonce) u1))
      (profile (unwrap! (map-get? artisans caller) err-not-found))
    )
    (asserts! (get verified profile) err-not-verified)
    (asserts! (> price u0) err-invalid-price)
    (asserts! (> quantity u0) err-invalid-quantity)
    (map-set listings listing-id
      {
        artisan: caller,
        title: title,
        description: description,
        category: category,
        price: price,
        quantity: quantity,
        sold: u0,
        created-at: stacks-block-height,
        updated-at: stacks-block-height,
        active: true,
        featured: false
      }
    )
    (map-set artisan-listing-count caller
      (+ (default-to u0 (map-get? artisan-listing-count caller)) u1)
    )
    (var-set listing-nonce listing-id)
    (ok listing-id)
  )
)

;; Update listing details
(define-public (update-listing
    (listing-id uint)
    (title (string-utf8 100))
    (description (string-utf8 1000))
    (price uint)
    (quantity uint)
  )
  (let
    (
      (caller tx-sender)
      (listing (unwrap! (map-get? listings listing-id) err-not-found))
    )
    (asserts! (is-eq caller (get artisan listing)) err-unauthorized)
    (asserts! (> price u0) err-invalid-price)
    (map-set listings listing-id
      (merge listing
        {
          title: title,
          description: description,
          price: price,
          quantity: quantity,
          updated-at: stacks-block-height
        }
      )
    )
    (ok true)
  )
)

;; Toggle listing active status
(define-public (toggle-listing (listing-id uint))
  (let
    (
      (caller tx-sender)
      (listing (unwrap! (map-get? listings listing-id) err-not-found))
    )
    (asserts! (is-eq caller (get artisan listing)) err-unauthorized)
    (map-set listings listing-id
      (merge listing { active: (not (get active listing)) })
    )
    (ok true)
  )
)

;; Purchase a product
(define-public (purchase-product (listing-id uint) (quantity uint))
  (let
    (
      (caller tx-sender)
      (listing (unwrap! (map-get? listings listing-id) err-not-found))
      (artisan (get artisan listing))
      (price (get price listing))
      (available (- (get quantity listing) (get sold listing)))
      (total-cost (* price quantity))
      (marketplace-cut (/ (* total-cost marketplace-fee) fee-divisor))
      (artisan-payment (- total-cost marketplace-cut))
      (purchase-id (+ (var-get purchase-nonce) u1))
    )
    (asserts! (get active listing) err-listing-inactive)
    (asserts! (> quantity u0) err-invalid-quantity)
    (asserts! (>= available quantity) err-insufficient-stock)
    
    ;; Transfer payment
    (try! (stx-transfer? total-cost caller (as-contract tx-sender)))
    
    ;; Record purchase
    (map-set purchases purchase-id
      {
        listing-id: listing-id,
        buyer: caller,
        seller: artisan,
        quantity: quantity,
        total-price: total-cost,
        timestamp: stacks-block-height,
        fulfilled: false
      }
    )
    
    ;; Track buyer purchase for reviews
    (map-set buyer-purchases
      { buyer: caller, listing-id: listing-id }
      { purchased: true, purchase-id: purchase-id }
    )
    
    ;; Update listing
    (map-set listings listing-id
      (merge listing { sold: (+ (get sold listing) quantity) })
    )
    
    ;; Update artisan balance
    (map-set artisan-balances artisan
      (+ (default-to u0 (map-get? artisan-balances artisan)) artisan-payment)
    )
    
    ;; Update artisan profile
    (let
      (
        (profile (unwrap! (map-get? artisans artisan) err-not-found))
      )
      (map-set artisans artisan
        (merge profile { total-sales: (+ (get total-sales profile) u1) })
      )
    )
    
    ;; Update marketplace stats
    (var-set total-sales (+ (var-get total-sales) u1))
    (var-set total-volume (+ (var-get total-volume) total-cost))
    (var-set marketplace-revenue (+ (var-get marketplace-revenue) marketplace-cut))
    (var-set purchase-nonce purchase-id)
    
    (ok purchase-id)
  )
)

;; Mark purchase as fulfilled
(define-public (fulfill-purchase (purchase-id uint))
  (let
    (
      (caller tx-sender)
      (purchase (unwrap! (map-get? purchases purchase-id) err-not-found))
    )
    (asserts! (is-eq caller (get seller purchase)) err-unauthorized)
    (map-set purchases purchase-id
      (merge purchase { fulfilled: true })
    )
    (ok true)
  )
)

;; Leave a review
(define-public (leave-review
    (listing-id uint)
    (rating uint)
    (comment (string-utf8 500))
  )
  (let
    (
      (caller tx-sender)
      (listing (unwrap! (map-get? listings listing-id) err-not-found))
      (artisan (get artisan listing))
      (buyer-purchase (unwrap! (map-get? buyer-purchases { buyer: caller, listing-id: listing-id }) err-no-purchase))
      (purchase-id (get purchase-id buyer-purchase))
      (review-id (+ (var-get review-nonce) u1))
      (artisan-profile (unwrap! (map-get? artisans artisan) err-not-found))
    )
    (asserts! (get purchased buyer-purchase) err-no-purchase)
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-rating)
    
    ;; Record review
    (map-set reviews review-id
      {
        purchase-id: purchase-id,
        listing-id: listing-id,
        reviewer: caller,
        artisan: artisan,
        rating: rating,
        comment: comment,
        timestamp: stacks-block-height
      }
    )
    
    ;; Update artisan rating
    (map-set artisans artisan
      (merge artisan-profile
        {
          rating-sum: (+ (get rating-sum artisan-profile) rating),
          rating-count: (+ (get rating-count artisan-profile) u1)
        }
      )
    )
    
    (var-set review-nonce review-id)
    (ok review-id)
  )
)

;; Artisan withdraws earnings
(define-public (withdraw-earnings (amount uint))
  (let
    (
      (caller tx-sender)
      (balance (default-to u0 (map-get? artisan-balances caller)))
    )
    (asserts! (is-some (map-get? artisans caller)) err-not-found)
    (asserts! (<= amount balance) err-insufficient-funds)
    (try! (as-contract (stx-transfer? amount tx-sender caller)))
    (map-set artisan-balances caller (- balance amount))
    (ok true)
  )
)

;; Update artisan profile
(define-public (update-profile (name (string-ascii 50)) (bio (string-utf8 500)))
  (let
    (
      (caller tx-sender)
      (profile (unwrap! (map-get? artisans caller) err-not-found))
    )
    (map-set artisans caller
      (merge profile { name: name, bio: bio })
    )
    (ok true)
  )
)

;; Admin function to feature a listing
(define-public (feature-listing (listing-id uint) (featured bool))
  (let
    (
      (listing (unwrap! (map-get? listings listing-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set listings listing-id
      (merge listing { featured: featured })
    )
    (ok true)
  )
)

;; Admin function to withdraw marketplace revenue
(define-public (withdraw-marketplace-revenue (amount uint))
  (let
    (
      (revenue (var-get marketplace-revenue))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount revenue) err-insufficient-funds)
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    (var-set marketplace-revenue (- revenue amount))
    (ok true)
  )
)

;; title: artisan-coop-market
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

