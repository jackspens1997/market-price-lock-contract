;; title: price-lock-agreement
;; version: 1.0.0
;; summary: Price lock agreement contract for agricultural futures
;; description: Manages price lock agreements between farmers and buyers,
;;              allowing farmers to lock in crop prices ahead of harvest

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-price (err u104))
(define-constant err-invalid-quantity (err u105))
(define-constant err-invalid-delivery-time (err u106))
(define-constant err-agreement-active (err u107))
(define-constant err-agreement-expired (err u108))
(define-constant err-insufficient-collateral (err u109))
(define-constant err-already-settled (err u110))

;; Minimum collateral percentage (20%)
(define-constant min-collateral-percent u20)

;; Data Variables
(define-data-var agreement-nonce uint u0)
(define-data-var market-price-feed uint u0)
(define-data-var oracle-address principal contract-owner)

;; Data Maps
(define-map agreements
  uint
  {
    farmer: principal,
    buyer: principal,
    agreed-price: uint,
    quantity: uint,
    delivery-block: uint,
    created-at: uint,
    crop-type: (string-ascii 32),
    farmer-collateral: uint,
    buyer-collateral: uint,
    status: (string-ascii 16),
    settled: bool
  }
)

(define-map user-agreements
  principal
  (list 100 uint)
)

;; Private Functions

(define-private (calculate-collateral (price uint) (quantity uint))
  (/ (* (* price quantity) min-collateral-percent) u100)
)

(define-private (is-party (agreement-id uint) (caller principal))
  (match (map-get? agreements agreement-id)
    agreement (or 
      (is-eq caller (get farmer agreement))
      (is-eq caller (get buyer agreement))
    )
    false
  )
)

(define-private (add-user-agreement (user principal) (agreement-id uint))
  (let
    (
      (current-agreements (default-to (list) (map-get? user-agreements user)))
    )
    (map-set user-agreements user (unwrap-panic (as-max-len? (append current-agreements agreement-id) u100)))
  )
)

;; Read-Only Functions

(define-read-only (get-agreement (agreement-id uint))
  (map-get? agreements agreement-id)
)

(define-read-only (get-user-agreements (user principal))
  (default-to (list) (map-get? user-agreements user))
)

(define-read-only (get-market-price)
  (ok (var-get market-price-feed))
)

(define-read-only (get-agreement-value (agreement-id uint))
  (match (map-get? agreements agreement-id)
    agreement (ok (* (get agreed-price agreement) (get quantity agreement)))
    err-not-found
  )
)

(define-read-only (is-agreement-ready-for-settlement (agreement-id uint))
  (match (map-get? agreements agreement-id)
    agreement (ok (and
      (>= stacks-block-height (get delivery-block agreement))
      (not (get settled agreement))
      (is-eq (get status agreement) "active")
    ))
    err-not-found
  )
)

(define-read-only (get-current-nonce)
  (ok (var-get agreement-nonce))
)

;; Public Functions

(define-public (create-agreement 
    (buyer principal)
    (agreed-price uint)
    (quantity uint)
    (delivery-block uint)
    (crop-type (string-ascii 32))
  )
  (let
    (
      (agreement-id (var-get agreement-nonce))
      (required-collateral (calculate-collateral agreed-price quantity))
      (farmer tx-sender)
    )
    ;; Validations
    (asserts! (> agreed-price u0) err-invalid-price)
    (asserts! (> quantity u0) err-invalid-quantity)
    (asserts! (> delivery-block stacks-block-height) err-invalid-delivery-time)
    (asserts! (not (is-eq farmer buyer)) err-unauthorized)
    
    ;; Create agreement
    (map-set agreements agreement-id
      {
        farmer: farmer,
        buyer: buyer,
        agreed-price: agreed-price,
        quantity: quantity,
        delivery-block: delivery-block,
        created-at: stacks-block-height,
        crop-type: crop-type,
        farmer-collateral: u0,
        buyer-collateral: u0,
        status: "pending",
        settled: false
      }
    )
    
    ;; Update user agreements
    (add-user-agreement farmer agreement-id)
    (add-user-agreement buyer agreement-id)
    
    ;; Increment nonce
    (var-set agreement-nonce (+ agreement-id u1))
    
    (ok agreement-id)
  )
)

(define-public (deposit-collateral (agreement-id uint))
  (let
    (
      (agreement (unwrap! (map-get? agreements agreement-id) err-not-found))
      (caller tx-sender)
      (required-collateral (calculate-collateral 
        (get agreed-price agreement) 
        (get quantity agreement)
      ))
    )
    ;; Check authorization
    (asserts! (is-party agreement-id caller) err-unauthorized)
    (asserts! (is-eq (get status agreement) "pending") err-agreement-active)
    
    ;; Update collateral based on caller
    (if (is-eq caller (get farmer agreement))
      (begin
        (try! (stx-transfer? required-collateral caller (as-contract tx-sender)))
        (map-set agreements agreement-id (merge agreement { farmer-collateral: required-collateral }))
      )
      (begin
        (try! (stx-transfer? required-collateral caller (as-contract tx-sender)))
        (map-set agreements agreement-id (merge agreement { buyer-collateral: required-collateral }))
      )
    )
    
    ;; Activate if both deposited
    (let ((updated-agreement (unwrap-panic (map-get? agreements agreement-id))))
      (if (and 
            (> (get farmer-collateral updated-agreement) u0)
            (> (get buyer-collateral updated-agreement) u0)
          )
        (map-set agreements agreement-id (merge updated-agreement { status: "active" }))
        true
      )
    )
    
    (ok true)
  )
)

(define-public (cancel-agreement (agreement-id uint))
  (let
    (
      (agreement (unwrap! (map-get? agreements agreement-id) err-not-found))
      (caller tx-sender)
    )
    ;; Validations
    (asserts! (is-party agreement-id caller) err-unauthorized)
    (asserts! (< stacks-block-height (get delivery-block agreement)) err-agreement-expired)
    (asserts! (not (get settled agreement)) err-already-settled)
    
    ;; Refund farmer collateral if deposited
    (if (> (get farmer-collateral agreement) u0)
      (try! (as-contract (stx-transfer? (get farmer-collateral agreement) tx-sender (get farmer agreement))))
      true
    )
    
    ;; Refund buyer collateral if deposited
    (if (> (get buyer-collateral agreement) u0)
      (try! (as-contract (stx-transfer? (get buyer-collateral agreement) tx-sender (get buyer agreement))))
      true
    )
    
    ;; Update status
    (map-set agreements agreement-id (merge agreement { status: "cancelled" }))
    
    (ok true)
  )
)

(define-public (update-market-price (new-price uint))
  (begin
    (asserts! (is-eq tx-sender (var-get oracle-address)) err-unauthorized)
    (asserts! (> new-price u0) err-invalid-price)
    (var-set market-price-feed new-price)
    (ok true)
  )
)

(define-public (set-oracle (new-oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set oracle-address new-oracle)
    (ok true)
  )
)

