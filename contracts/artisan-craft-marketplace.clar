;; Artisan Craft Marketplace
;; A decentralized marketplace for local artisans to tokenize and sell handcrafted items
;; with verifiable authenticity and ownership tracking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-not-for-sale (err u104))
(define-constant err-insufficient-funds (err u105))
(define-constant err-invalid-price (err u106))
(define-constant err-self-transfer (err u107))
(define-constant err-not-artisan (err u108))
(define-constant err-invalid-craft-id (err u109))
(define-constant err-already-listed (err u110))

;; Data Variables
(define-data-var next-craft-id uint u1)
(define-data-var platform-fee-percentage uint u2) ;; 2% platform fee

;; Data Maps

;; Artisan registry - stores artisan profile information
(define-map artisans
  principal
  {
    name: (string-ascii 50),
    bio: (string-utf8 500),
    verification-status: bool,
    total-crafts-minted: uint,
    total-sales: uint,
    registration-block: uint,
    active: bool
  }
)

;; Craft items - NFT representation of physical crafts
(define-map crafts
  uint
  {
    artisan: principal,
    title: (string-utf8 100),
    description: (string-utf8 1000),
    category: (string-ascii 30),
    materials: (string-utf8 200),
    dimensions: (string-ascii 50),
    image-uri: (string-utf8 256),
    creation-date: uint,
    authenticity-hash: (buff 32),
    edition-number: uint,
    total-editions: uint
  }
)

;; Craft ownership tracking
(define-map craft-owners
  uint
  principal
)

;; Marketplace listings
(define-map listings
  uint
  {
    seller: principal,
    price: uint,
    listed-at-block: uint,
    active: bool
  }
)

;; Artisan craft counters
(define-map artisan-craft-count
  principal
  uint
)

;; Craft transfer history
(define-map transfer-history
  { craft-id: uint, transfer-index: uint }
  {
    from: principal,
    to: principal,
    block-height: uint,
    price: (optional uint)
  }
)

;; Transfer count per craft
(define-map craft-transfer-count
  uint
  uint
)

;; Sales history for artisans
(define-map artisan-total-revenue
  principal
  uint
)

;; Private Functions

(define-private (is-craft-owner (craft-id uint) (address principal))
  (match (map-get? craft-owners craft-id)
    owner (is-eq owner address)
    false
  )
)

(define-private (is-registered-artisan (artisan principal))
  (match (map-get? artisans artisan)
    artisan-data (get active artisan-data)
    false
  )
)

(define-private (increment-artisan-craft-count (artisan principal))
  (let
    (
      (current-count (default-to u0 (map-get? artisan-craft-count artisan)))
    )
    (map-set artisan-craft-count artisan (+ current-count u1))
  )
)


(define-private (calculate-platform-fee (price uint))
  (/ (* price (var-get platform-fee-percentage)) u100)
)

;; Public Functions

;; Register as an artisan
(define-public (register-artisan (name (string-ascii 50)) (bio (string-utf8 500)))
  (let
    (
      (artisan-address tx-sender)
    )
    (asserts! (is-none (map-get? artisans artisan-address)) err-already-exists)
    (ok (map-set artisans
      artisan-address
      {
        name: name,
        bio: bio,
        verification-status: false,
        total-crafts-minted: u0,
        total-sales: u0,
        registration-block: burn-block-height,
        active: true
      }
    ))
  )
)

;; Update artisan profile information
(define-public (update-artisan-info (name (string-ascii 50)) (bio (string-utf8 500)))
  (let
    (
      (artisan-address tx-sender)
      (artisan-data (unwrap! (map-get? artisans artisan-address) err-not-found))
    )
    (ok (map-set artisans
      artisan-address
      (merge artisan-data { name: name, bio: bio })
    ))
  )
)

;; Mint a new craft token
(define-public (mint-craft
  (title (string-utf8 100))
  (description (string-utf8 1000))
  (category (string-ascii 30))
  (materials (string-utf8 200))
  (dimensions (string-ascii 50))
  (image-uri (string-utf8 256))
  (authenticity-hash (buff 32))
  (edition-number uint)
  (total-editions uint)
)
  (let
    (
      (craft-id (var-get next-craft-id))
      (artisan tx-sender)
      (artisan-data (unwrap! (map-get? artisans artisan) err-not-artisan))
    )
    (asserts! (get active artisan-data) err-not-artisan)
    
    ;; Create craft record
    (map-set crafts
      craft-id
      {
        artisan: artisan,
        title: title,
        description: description,
        category: category,
        materials: materials,
        dimensions: dimensions,
        image-uri: image-uri,
        creation-date: burn-block-height,
        authenticity-hash: authenticity-hash,
        edition-number: edition-number,
        total-editions: total-editions
      }
    )
    
    ;; Set ownership
    (map-set craft-owners craft-id artisan)
    
    ;; Update artisan stats
    (map-set artisans
      artisan
      (merge artisan-data { total-crafts-minted: (+ (get total-crafts-minted artisan-data) u1) })
    )
    
    ;; Increment counters
    (increment-artisan-craft-count artisan)
    (var-set next-craft-id (+ craft-id u1))
    
    ;; Record initial ownership
    (let
      (
        (transfer-count (default-to u0 (map-get? craft-transfer-count craft-id)))
      )
      (map-set transfer-history
        { craft-id: craft-id, transfer-index: transfer-count }
        {
          from: tx-sender,
          to: artisan,
          block-height: burn-block-height,
          price: none
        }
      )
      (map-set craft-transfer-count craft-id (+ transfer-count u1))
    )
    
    (ok craft-id)
  )
)

;; List craft for sale on marketplace
(define-public (list-craft-for-sale (craft-id uint) (price uint))
  (let
    (
      (craft-data (unwrap! (map-get? crafts craft-id) err-not-found))
      (owner (unwrap! (map-get? craft-owners craft-id) err-not-found))
      (existing-listing (map-get? listings craft-id))
    )
    (asserts! (is-eq tx-sender owner) err-unauthorized)
    (asserts! (> price u0) err-invalid-price)
    (asserts! (or (is-none existing-listing) 
                  (not (get active (unwrap-panic existing-listing))))
              err-already-listed)
    
    (ok (map-set listings
      craft-id
      {
        seller: owner,
        price: price,
        listed-at-block: burn-block-height,
        active: true
      }
    ))
  )
)

;; Remove craft from marketplace
(define-public (unlist-craft (craft-id uint))
  (let
    (
      (listing (unwrap! (map-get? listings craft-id) err-not-found))
      (owner (unwrap! (map-get? craft-owners craft-id) err-not-found))
    )
    (asserts! (is-eq tx-sender owner) err-unauthorized)
    (asserts! (get active listing) err-not-for-sale)
    
    (ok (map-set listings
      craft-id
      (merge listing { active: false })
    ))
  )
)

;; Purchase a listed craft
(define-public (purchase-craft (craft-id uint))
  (let
    (
      (listing (unwrap! (map-get? listings craft-id) err-not-found))
      (craft-data (unwrap! (map-get? crafts craft-id) err-not-found))
      (seller (get seller listing))
      (price (get price listing))
      (platform-fee (calculate-platform-fee price))
      (seller-amount (- price platform-fee))
      (buyer tx-sender)
      (artisan (get artisan craft-data))
      (artisan-data (unwrap! (map-get? artisans artisan) err-not-found))
    )
    (asserts! (get active listing) err-not-for-sale)
    (asserts! (not (is-eq buyer seller)) err-self-transfer)
    
    ;; Transfer payment to seller
    (try! (stx-transfer? seller-amount buyer seller))
    
    ;; Transfer platform fee to contract owner
    (try! (stx-transfer? platform-fee buyer contract-owner))
    
    ;; Transfer ownership
    (map-set craft-owners craft-id buyer)
    
    ;; Deactivate listing
    (map-set listings
      craft-id
      (merge listing { active: false })
    )
    
    ;; Update artisan sales stats
    (map-set artisans
      artisan
      (merge artisan-data { total-sales: (+ (get total-sales artisan-data) u1) })
    )
    
    ;; Update revenue tracking
    (let
      (
        (current-revenue (default-to u0 (map-get? artisan-total-revenue artisan)))
      )
      (map-set artisan-total-revenue artisan (+ current-revenue seller-amount))
    )
    
    ;; Record transfer
    (let
      (
        (transfer-count (default-to u0 (map-get? craft-transfer-count craft-id)))
      )
      (map-set transfer-history
        { craft-id: craft-id, transfer-index: transfer-count }
        {
          from: seller,
          to: buyer,
          block-height: burn-block-height,
          price: (some price)
        }
      )
      (map-set craft-transfer-count craft-id (+ transfer-count u1))
    )
    
    (ok true)
  )
)

;; Transfer craft to another address (gift or personal transfer)
(define-public (transfer-craft (craft-id uint) (recipient principal))
  (let
    (
      (owner (unwrap! (map-get? craft-owners craft-id) err-not-found))
      (craft-data (unwrap! (map-get? crafts craft-id) err-not-found))
    )
    (asserts! (is-eq tx-sender owner) err-unauthorized)
    (asserts! (not (is-eq owner recipient)) err-self-transfer)
    
    ;; Transfer ownership
    (map-set craft-owners craft-id recipient)
    
    ;; If listed, deactivate listing
    (match (map-get? listings craft-id)
      listing (if (get active listing)
                (map-set listings craft-id (merge listing { active: false }))
                true)
      true
    )
    
    ;; Record transfer
    (let
      (
        (transfer-count (default-to u0 (map-get? craft-transfer-count craft-id)))
      )
      (map-set transfer-history
        { craft-id: craft-id, transfer-index: transfer-count }
        {
          from: owner,
          to: recipient,
          block-height: burn-block-height,
          price: none
        }
      )
      (map-set craft-transfer-count craft-id (+ transfer-count u1))
    )
    
    (ok true)
  )
)

;; Read-only Functions

;; Get artisan details
(define-read-only (get-artisan-details (artisan principal))
  (map-get? artisans artisan)
)

;; Get craft information
(define-read-only (get-craft-info (craft-id uint))
  (map-get? crafts craft-id)
)

;; Get craft owner
(define-read-only (get-craft-owner (craft-id uint))
  (map-get? craft-owners craft-id)
)

;; Get listing details
(define-read-only (get-listing-details (craft-id uint))
  (map-get? listings craft-id)
)

;; Get total crafts by artisan
(define-read-only (get-artisan-crafts-count (artisan principal))
  (default-to u0 (map-get? artisan-craft-count artisan))
)

;; Get transfer history for a craft
(define-read-only (get-transfer-record (craft-id uint) (transfer-index uint))
  (map-get? transfer-history { craft-id: craft-id, transfer-index: transfer-index })
)

;; Get total transfers for a craft
(define-read-only (get-craft-transfer-count (craft-id uint))
  (default-to u0 (map-get? craft-transfer-count craft-id))
)

;; Get artisan total revenue
(define-read-only (get-artisan-revenue (artisan principal))
  (default-to u0 (map-get? artisan-total-revenue artisan))
)

;; Check if address is craft owner
(define-read-only (check-craft-ownership (craft-id uint) (address principal))
  (is-craft-owner craft-id address)
)

;; Check if address is registered artisan
(define-read-only (is-artisan (address principal))
  (is-registered-artisan address)
)

;; Get next craft ID
(define-read-only (get-next-craft-id)
  (var-get next-craft-id)
)

;; Get platform fee percentage
(define-read-only (get-platform-fee-percentage)
  (var-get platform-fee-percentage)
)

;; title: artisan-craft-marketplace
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

