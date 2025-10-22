;; title: PaymentLink
;; version: 1.0.0
;; summary: A one-click invoice payment protocol with customizable checkout flows
;; description: PaymentLink enables merchants to create payment links with customizable
;;              checkout flows and wallet connection abstraction for seamless payments

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-paid (err u102))
(define-constant err-insufficient-amount (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-invoice-expired (err u106))
(define-constant err-invoice-inactive (err u107))

;; data vars
(define-data-var invoice-nonce uint u0)
(define-data-var platform-fee-percent uint u250) ;; 2.5% (basis points: 250/10000)

;; data maps
(define-map invoices
  { invoice-id: uint }
  {
    merchant: principal,
    amount: uint,
    description: (string-utf8 256),
    status: (string-ascii 20),
    created-at: uint,
    paid-at: (optional uint),
    payer: (optional principal),
    expiry-height: (optional uint),
    custom-data: (optional (string-utf8 512))
  }
)

(define-map merchant-invoices
  { merchant: principal, index: uint }
  { invoice-id: uint }
)

(define-map merchant-invoice-count
  { merchant: principal }
  { count: uint }
)

(define-map payment-receipts
  { invoice-id: uint }
  {
    amount-paid: uint,
    platform-fee: uint,
    merchant-received: uint,
    payment-block: uint
  }
)

;; public functions

;; Create a new payment invoice
(define-public (create-invoice
    (amount uint)
    (description (string-utf8 256))
    (expiry-blocks (optional uint))
    (custom-data (optional (string-utf8 512))))
  (let
    (
      (invoice-id (+ (var-get invoice-nonce) u1))
      (merchant tx-sender)
      (merchant-count (default-to u0 (get count (map-get? merchant-invoice-count { merchant: merchant }))))
      (expiry-height (match expiry-blocks
                      blocks (some (+ stacks-block-height blocks))
                      none))
    )
    (asserts! (> amount u0) err-invalid-amount)

    ;; Create the invoice
    (map-set invoices
      { invoice-id: invoice-id }
      {
        merchant: merchant,
        amount: amount,
        description: description,
        status: "active",
        created-at: stacks-block-height,
        paid-at: none,
        payer: none,
        expiry-height: expiry-height,
        custom-data: custom-data
      }
    )

    ;; Update merchant invoice tracking
    (map-set merchant-invoices
      { merchant: merchant, index: merchant-count }
      { invoice-id: invoice-id }
    )

    (map-set merchant-invoice-count
      { merchant: merchant }
      { count: (+ merchant-count u1) }
    )

    ;; Increment nonce
    (var-set invoice-nonce invoice-id)

    (ok invoice-id)
  )
)

;; Pay an invoice
(define-public (pay-invoice (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
      (amount (get amount invoice))
      (platform-fee (/ (* amount (var-get platform-fee-percent)) u10000))
      (merchant-amount (- amount platform-fee))
      (payer tx-sender)
    )
    ;; Validations
    (asserts! (is-eq (get status invoice) "active") err-invoice-inactive)
    (asserts! (match (get expiry-height invoice)
                expiry (< stacks-block-height expiry)
                true)
              err-invoice-expired)

    ;; Transfer payment to merchant
    (try! (stx-transfer? merchant-amount payer (get merchant invoice)))

    ;; Transfer platform fee to contract owner
    (try! (stx-transfer? platform-fee payer contract-owner))

    ;; Update invoice status
    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice {
        status: "paid",
        paid-at: (some stacks-block-height),
        payer: (some payer)
      })
    )

    ;; Create payment receipt
    (map-set payment-receipts
      { invoice-id: invoice-id }
      {
        amount-paid: amount,
        platform-fee: platform-fee,
        merchant-received: merchant-amount,
        payment-block: stacks-block-height
      }
    )

    (ok true)
  )
)

;; Cancel an invoice (merchant only)
(define-public (cancel-invoice (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get merchant invoice)) err-unauthorized)
    (asserts! (is-eq (get status invoice) "active") err-already-paid)

    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice { status: "cancelled" })
    )

    (ok true)
  )
)

;; Update platform fee (owner only)
(define-public (set-platform-fee (new-fee-percent uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee-percent u1000) err-invalid-amount) ;; Max 10%
    (var-set platform-fee-percent new-fee-percent)
    (ok true)
  )
)

;; Refund a paid invoice (merchant only)
(define-public (refund-invoice (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
      (receipt (unwrap! (map-get? payment-receipts { invoice-id: invoice-id }) err-not-found))
      (payer (unwrap! (get payer invoice) err-not-found))
      (merchant (get merchant invoice))
    )
    (asserts! (is-eq tx-sender merchant) err-unauthorized)
    (asserts! (is-eq (get status invoice) "paid") err-not-found)

    ;; Refund to payer (merchant refunds their received amount)
    (try! (stx-transfer? (get merchant-received receipt) merchant payer))

    ;; Update invoice status
    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice { status: "refunded" })
    )

    (ok true)
  )
)

;; read only functions

;; Get invoice details
(define-read-only (get-invoice (invoice-id uint))
  (ok (map-get? invoices { invoice-id: invoice-id }))
)

;; Get payment receipt
(define-read-only (get-payment-receipt (invoice-id uint))
  (ok (map-get? payment-receipts { invoice-id: invoice-id }))
)

;; Get merchant invoice by index
(define-read-only (get-merchant-invoice (merchant principal) (index uint))
  (ok (map-get? merchant-invoices { merchant: merchant, index: index }))
)

;; Get merchant invoice count
(define-read-only (get-merchant-invoice-count (merchant principal))
  (ok (default-to u0 (get count (map-get? merchant-invoice-count { merchant: merchant }))))
)

;; Get current platform fee percentage
(define-read-only (get-platform-fee)
  (ok (var-get platform-fee-percent))
)

;; Get total invoice count
(define-read-only (get-total-invoices)
  (ok (var-get invoice-nonce))
)

;; Check if invoice is payable
(define-read-only (is-invoice-payable (invoice-id uint))
  (match (map-get? invoices { invoice-id: invoice-id })
    invoice (ok (and
                  (is-eq (get status invoice) "active")
                  (match (get expiry-height invoice)
                    expiry (< stacks-block-height expiry)
                    true)))
    (ok false)
  )
)

;; Calculate payment breakdown
(define-read-only (calculate-payment-breakdown (amount uint))
  (let
    (
      (platform-fee (/ (* amount (var-get platform-fee-percent)) u10000))
      (merchant-amount (- amount platform-fee))
    )
    (ok {
      total-amount: amount,
      platform-fee: platform-fee,
      merchant-receives: merchant-amount
    })
  )
)
