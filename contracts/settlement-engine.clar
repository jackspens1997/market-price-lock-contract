;; title: settlement-engine
;; version: 1.0.0
;; summary: Settlement engine for price lock agreements
;; description: Handles payout and settlement based on final market price
;;              compared to agreed prices in price lock contracts

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-too-early (err u203))
(define-constant err-already-settled (err u204))
(define-constant err-invalid-amount (err u205))
(define-constant err-no-payout (err u206))
(define-constant err-already-claimed (err u207))
(define-constant err-invalid-status (err u208))

;; Settlement fee percentage (2%)
(define-constant settlement-fee-percent u2)

;; Data Variables
(define-data-var settlement-nonce uint u0)
(define-data-var total-settlements-processed uint u0)
(define-data-var total-volume-settled uint u0)
(define-data-var platform-fees-collected uint u0)

;; Data Maps
(define-map settlements
  uint
  {
    agreement-id: uint,
    final-market-price: uint,
    agreed-price: uint,
    quantity: uint,
    farmer: principal,
    buyer: principal,
    farmer-payout: uint,
    buyer-payout: uint,
    settlement-block: uint,
    fee-collected: uint,
    status: (string-ascii 16)
  }
)

(define-map payout-claims
  { settlement-id: uint, claimant: principal }
  { claimed: bool, amount: uint, claim-block: uint }
)

(define-map agreement-settlements
  uint
  uint
)

;; Private Functions

(define-private (calculate-fee (amount uint))
  (/ (* amount settlement-fee-percent) u100)
)

(define-private (calculate-price-difference (agreed-price uint) (market-price uint))
  (if (> market-price agreed-price)
    (- market-price agreed-price)
    (- agreed-price market-price)
  )
)

(define-private (determine-payouts 
    (agreed-price uint) 
    (market-price uint) 
    (quantity uint)
    (farmer-collateral uint)
    (buyer-collateral uint)
  )
  (let
    (
      (total-value (* agreed-price quantity))
      (market-value (* market-price quantity))
      (price-diff (calculate-price-difference agreed-price market-price))
      (diff-value (* price-diff quantity))
      (total-collateral (+ farmer-collateral buyer-collateral))
    )
    (if (> market-price agreed-price)
      ;; Market price higher - farmer benefits
      {
        farmer-payout: (+ farmer-collateral (/ diff-value u2)),
        buyer-payout: (- total-collateral (+ farmer-collateral (/ diff-value u2)))
      }
      ;; Market price lower or equal - buyer benefits
      {
        farmer-payout: (- total-collateral (+ buyer-collateral (/ diff-value u2))),
        buyer-payout: (+ buyer-collateral (/ diff-value u2))
      }
    )
  )
)

;; Read-Only Functions

(define-read-only (get-settlement (settlement-id uint))
  (map-get? settlements settlement-id)
)

(define-read-only (get-settlement-by-agreement (agreement-id uint))
  (match (map-get? agreement-settlements agreement-id)
    settlement-id (map-get? settlements settlement-id)
    none
  )
)

(define-read-only (get-payout-status (settlement-id uint) (claimant principal))
  (map-get? payout-claims { settlement-id: settlement-id, claimant: claimant })
)

(define-read-only (get-platform-stats)
  (ok {
    total-settlements: (var-get total-settlements-processed),
    total-volume: (var-get total-volume-settled),
    fees-collected: (var-get platform-fees-collected)
  })
)

(define-read-only (calculate-expected-payout 
    (agreed-price uint)
    (market-price uint)
    (quantity uint)
    (is-farmer bool)
  )
  (let
    (
      (price-diff (calculate-price-difference agreed-price market-price))
      (diff-value (* price-diff quantity))
    )
    (if is-farmer
      (if (> market-price agreed-price)
        (ok (/ diff-value u2))
        (ok u0)
      )
      (if (< market-price agreed-price)
        (ok (/ diff-value u2))
        (ok u0)
      )
    )
  )
)

(define-read-only (is-settlement-ready (agreement-id uint) (delivery-block uint))
  (ok (>= stacks-block-height delivery-block))
)

;; Public Functions

(define-public (execute-settlement
    (agreement-id uint)
    (farmer principal)
    (buyer principal)
    (agreed-price uint)
    (market-price uint)
    (quantity uint)
    (farmer-collateral uint)
    (buyer-collateral uint)
    (delivery-block uint)
  )
  (let
    (
      (settlement-id (var-get settlement-nonce))
      (payouts (determine-payouts agreed-price market-price quantity farmer-collateral buyer-collateral))
      (farmer-payout (get farmer-payout payouts))
      (buyer-payout (get buyer-payout payouts))
      (fee (calculate-fee (+ farmer-payout buyer-payout)))
      (total-value (* agreed-price quantity))
    )
    ;; Validations
    (asserts! (>= stacks-block-height delivery-block) err-too-early)
    (asserts! (is-none (map-get? agreement-settlements agreement-id)) err-already-settled)
    (asserts! (> agreed-price u0) err-invalid-amount)
    (asserts! (> market-price u0) err-invalid-amount)
    (asserts! (> quantity u0) err-invalid-amount)
    
    ;; Create settlement record
    (map-set settlements settlement-id
      {
        agreement-id: agreement-id,
        final-market-price: market-price,
        agreed-price: agreed-price,
        quantity: quantity,
        farmer: farmer,
        buyer: buyer,
        farmer-payout: farmer-payout,
        buyer-payout: buyer-payout,
        settlement-block: stacks-block-height,
        fee-collected: fee,
        status: "completed"
      }
    )
    
    ;; Link agreement to settlement
    (map-set agreement-settlements agreement-id settlement-id)
    
    ;; Initialize payout claims
    (map-set payout-claims { settlement-id: settlement-id, claimant: farmer }
      { claimed: false, amount: farmer-payout, claim-block: u0 }
    )
    (map-set payout-claims { settlement-id: settlement-id, claimant: buyer }
      { claimed: false, amount: buyer-payout, claim-block: u0 }
    )
    
    ;; Update statistics
    (var-set settlement-nonce (+ settlement-id u1))
    (var-set total-settlements-processed (+ (var-get total-settlements-processed) u1))
    (var-set total-volume-settled (+ (var-get total-volume-settled) total-value))
    (var-set platform-fees-collected (+ (var-get platform-fees-collected) fee))
    
    (ok settlement-id)
  )
)

(define-public (claim-payout (settlement-id uint))
  (let
    (
      (settlement (unwrap! (map-get? settlements settlement-id) err-not-found))
      (claimant tx-sender)
      (claim-key { settlement-id: settlement-id, claimant: claimant })
      (claim-info (unwrap! (map-get? payout-claims claim-key) err-unauthorized))
    )
    ;; Validations
    (asserts! (not (get claimed claim-info)) err-already-claimed)
    (asserts! (> (get amount claim-info) u0) err-no-payout)
    (asserts! (or 
      (is-eq claimant (get farmer settlement))
      (is-eq claimant (get buyer settlement))
    ) err-unauthorized)
    
    ;; Calculate net payout after fee
    (let
      (
        (gross-payout (get amount claim-info))
        (fee (calculate-fee gross-payout))
        (net-payout (- gross-payout fee))
      )
      ;; Transfer payout
      (try! (as-contract (stx-transfer? net-payout tx-sender claimant)))
      
      ;; Mark as claimed
      (map-set payout-claims claim-key
        (merge claim-info { claimed: true, claim-block: stacks-block-height })
      )
      
      (ok net-payout)
    )
  )
)

(define-public (withdraw-platform-fees (recipient principal))
  (let
    (
      (fees (var-get platform-fees-collected))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> fees u0) err-invalid-amount)
    
    (try! (as-contract (stx-transfer? fees tx-sender recipient)))
    (var-set platform-fees-collected u0)
    
    (ok fees)
  )
)

