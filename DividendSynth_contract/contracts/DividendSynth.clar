
;; title: DividendSynth
;; version: 1.0.0
;; summary: Synthetic Assets with Dividend Exposure
;; description: Creates synthetic exposure to traditional assets that simulate dividend-paying stock behavior

;; traits
(define-trait sip-010-trait
  (
    (transfer (uint principal principal (optional (buff 34))) (response bool uint))
    (get-name () (response (string-ascii 32) uint))
    (get-symbol () (response (string-ascii 32) uint))
    (get-decimals () (response uint uint))
    (get-balance (principal) (response uint uint))
    (get-total-supply () (response uint uint))
    (get-token-uri () (response (optional (string-utf8 256)) uint))
  )
)

;; token definitions
(define-fungible-token synthetic-stock)

;; constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INSUFFICIENT-BALANCE (err u101))
(define-constant ERR-INVALID-AMOUNT (err u102))
(define-constant ERR-ASSET-NOT-FOUND (err u103))
(define-constant ERR-DIVIDEND-CALCULATION-FAILED (err u104))
(define-constant ERR-PRICE-UPDATE-FAILED (err u105))

(define-constant CONTRACT-OWNER tx-sender)
(define-constant PRECISION u1000000) ;; 6 decimal precision for calculations
(define-constant MIN-COLLATERAL-RATIO u150) ;; 150% minimum collateralization

;; data vars
(define-data-var total-synthetic-supply uint u0)
(define-data-var dividend-pool uint u0)
(define-data-var last-dividend-block uint u0)
(define-data-var dividend-rate uint u5000) ;; 0.5% per period (5000 / 1000000)

;; data maps
(define-map synthetic-positions
  principal
  {
    collateral: uint,
    synthetic-amount: uint,
    last-dividend-claim: uint,
    asset-type: (string-ascii 10)
  }
)

(define-map asset-prices
  (string-ascii 10)
  {
    price: uint,
    last-updated: uint,
    volatility: uint
  }
)

(define-map dividend-history
  { user: principal, block: uint }
  uint
)

(define-map authorized-oracles principal bool)

;; public functions

;; Initialize the contract with default asset prices
(define-public (initialize)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-set asset-prices "AAPL" { price: u150000000, last-updated: block-height, volatility: u20 })
    (map-set asset-prices "MSFT" { price: u300000000, last-updated: block-height, volatility: u18 })
    (map-set asset-prices "TSLA" { price: u200000000, last-updated: block-height, volatility: u35 })
    (map-set authorized-oracles CONTRACT-OWNER true)
    (var-set last-dividend-block block-height)
    (ok true)
  )
)

;; Mint synthetic tokens by providing STX collateral
(define-public (mint-synthetic (asset-type (string-ascii 10)) (stx-amount uint))
  (let (
    (asset-price-data (unwrap! (map-get? asset-prices asset-type) ERR-ASSET-NOT-FOUND))
    (asset-price (get price asset-price-data))
    (collateral-value (* stx-amount PRECISION))
    (max-synthetic (/ (* collateral-value u100) (* asset-price MIN-COLLATERAL-RATIO)))
    (synthetic-to-mint (/ (* stx-amount u100) asset-price))
    (current-position (default-to 
      { collateral: u0, synthetic-amount: u0, last-dividend-claim: block-height, asset-type: asset-type }
      (map-get? synthetic-positions tx-sender)
    ))
  )
    (asserts! (> stx-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (<= synthetic-to-mint max-synthetic) ERR-INSUFFICIENT-BALANCE)
    
    ;; Transfer STX collateral to contract
    (try! (stx-transfer? stx-amount tx-sender (as-contract tx-sender)))
    
    ;; Mint synthetic tokens
    (try! (ft-mint? synthetic-stock synthetic-to-mint tx-sender))
    
    ;; Update position
    (map-set synthetic-positions tx-sender {
      collateral: (+ (get collateral current-position) stx-amount),
      synthetic-amount: (+ (get synthetic-amount current-position) synthetic-to-mint),
      last-dividend-claim: (get last-dividend-claim current-position),
      asset-type: asset-type
    })
    
    ;; Update total supply
    (var-set total-synthetic-supply (+ (var-get total-synthetic-supply) synthetic-to-mint))
    
    (ok synthetic-to-mint)
  )
)

;; Burn synthetic tokens and withdraw collateral
(define-public (burn-synthetic (synthetic-amount uint))
  (let (
    (current-position (unwrap! (map-get? synthetic-positions tx-sender) ERR-ASSET-NOT-FOUND))
    (asset-price-data (unwrap! (map-get? asset-prices (get asset-type current-position)) ERR-ASSET-NOT-FOUND))
    (asset-price (get price asset-price-data))
    (collateral-to-return (/ (* synthetic-amount asset-price) u100))
    (remaining-synthetic (- (get synthetic-amount current-position) synthetic-amount))
    (remaining-collateral (- (get collateral current-position) collateral-to-return))
  )
    (asserts! (>= (get synthetic-amount current-position) synthetic-amount) ERR-INSUFFICIENT-BALANCE)
    
    ;; Burn synthetic tokens
    (try! (ft-burn? synthetic-stock synthetic-amount tx-sender))
    
    ;; Return collateral
    (try! (as-contract (stx-transfer? collateral-to-return tx-sender tx-sender)))
    
    ;; Update position
    (if (is-eq remaining-synthetic u0)
      (map-delete synthetic-positions tx-sender)
      (map-set synthetic-positions tx-sender {
        collateral: remaining-collateral,
        synthetic-amount: remaining-synthetic,
        last-dividend-claim: (get last-dividend-claim current-position),
        asset-type: (get asset-type current-position)
      })
    )
    
    ;; Update total supply
    (var-set total-synthetic-supply (- (var-get total-synthetic-supply) synthetic-amount))
    
    (ok collateral-to-return)
  )
)

;; Claim dividends based on synthetic stock holdings
(define-public (claim-dividends)
  (let (
    (current-position (unwrap! (map-get? synthetic-positions tx-sender) ERR-ASSET-NOT-FOUND))
    (blocks-since-claim (- block-height (get last-dividend-claim current-position)))
    (synthetic-amount (get synthetic-amount current-position))
    (dividend-amount (/ (* synthetic-amount (var-get dividend-rate) blocks-since-claim) PRECISION))
  )
    (asserts! (> blocks-since-claim u0) ERR-INVALID-AMOUNT)
    (asserts! (> synthetic-amount u0) ERR-INSUFFICIENT-BALANCE)
    
    ;; Update dividend pool
    (var-set dividend-pool (+ (var-get dividend-pool) dividend-amount))
    
    ;; Record dividend claim
    (map-set dividend-history { user: tx-sender, block: block-height } dividend-amount)
    
    ;; Update position with new claim timestamp
    (map-set synthetic-positions tx-sender (merge current-position { last-dividend-claim: block-height }))
    
    ;; Mint dividend tokens (in this case, more synthetic tokens as dividends)
    (try! (ft-mint? synthetic-stock dividend-amount tx-sender))
    
    (ok dividend-amount)
  )
)

;; Update asset prices (oracle function)
(define-public (update-asset-price (asset-type (string-ascii 10)) (new-price uint))
  (begin
    (asserts! (default-to false (map-get? authorized-oracles tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (> new-price u0) ERR-INVALID-AMOUNT)
    
    (map-set asset-prices asset-type {
      price: new-price,
      last-updated: block-height,
      volatility: (default-to u20 (get volatility (map-get? asset-prices asset-type)))
    })
    
    (ok true)
  )
)

;; Add authorized oracle
(define-public (add-oracle (oracle-address principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-set authorized-oracles oracle-address true)
    (ok true)
  )
)

;; Transfer synthetic tokens
(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
  (begin
    (asserts! (or (is-eq tx-sender sender) (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
    (ft-transfer? synthetic-stock amount sender recipient)
  )
)

;; read only functions

;; Get user position
(define-read-only (get-position (user principal))
  (map-get? synthetic-positions user)
)

;; Get asset price
(define-read-only (get-asset-price (asset-type (string-ascii 10)))
  (map-get? asset-prices asset-type)
)

;; Get token balance
(define-read-only (get-balance (user principal))
  (ok (ft-get-balance synthetic-stock user))
)

;; Get total supply
(define-read-only (get-total-supply)
  (ok (ft-get-supply synthetic-stock))
)

;; Get token name
(define-read-only (get-name)
  (ok "DividendSynth")
)

;; Get token symbol
(define-read-only (get-symbol)
  (ok "DSYN")
)

;; Get decimals
(define-read-only (get-decimals)
  (ok u6)
)

;; Get token URI
(define-read-only (get-token-uri)
  (ok none)
)

;; Calculate potential dividends for a user
(define-read-only (get-pending-dividends (user principal))
  (match (map-get? synthetic-positions user)
    position
    (let (
      (blocks-since-claim (- block-height (get last-dividend-claim position)))
      (synthetic-amount (get synthetic-amount position))
      (dividend-amount (/ (* synthetic-amount (var-get dividend-rate) blocks-since-claim) PRECISION))
    )
      (ok dividend-amount)
    )
    (ok u0)
  )
)

;; Get collateralization ratio for a user
(define-read-only (get-collateral-ratio (user principal))
  (match (map-get? synthetic-positions user)
    position
    (match (map-get? asset-prices (get asset-type position))
      asset-data
      (let (
        (collateral-value (* (get collateral position) u100))
        (synthetic-value (* (get synthetic-amount position) (get price asset-data)))
      )
        (if (> synthetic-value u0)
          (ok (/ (* collateral-value u100) synthetic-value))
          (ok u0)
        )
      )
      (ok u0)
    )
    (ok u0)
  )
)

;; Get dividend history
(define-read-only (get-dividend-history (user principal) (block uint))
  (map-get? dividend-history { user: user, block: block })
)

;; private functions

;; Check if user has sufficient collateral
(define-private (has-sufficient-collateral (user principal) (required-ratio uint))
  (match (map-get? synthetic-positions user)
    position
    (match (map-get? asset-prices (get asset-type position))
      asset-data
      (let (
        (collateral-value (* (get collateral position) u100))
        (synthetic-value (* (get synthetic-amount position) (get price asset-data)))
      )
        (if (> synthetic-value u0)
          (>= (/ (* collateral-value u100) synthetic-value) required-ratio)
          false
        )
      )
      false
    )
    false
  )
)
