;; College Fund Guardian - Education Savings Contract
;; A smart contract for managing education funds with parental/trustee approval

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-fund-not-found (err u103))
(define-constant err-already-approved (err u104))
(define-constant err-not-approved (err u105))
(define-constant err-invalid-amount (err u106))
(define-constant err-beneficiary-too-young (err u107))

;; Data Variables
(define-data-var fund-counter uint u0)

;; Data Maps
(define-map funds
  { fund-id: uint }
  {
    beneficiary: principal,
    parent-1: principal,
    parent-2: (optional principal),
    trustee: (optional principal),
    balance: uint,
    target-amount: uint,
    maturity-block: uint,
    is-active: bool
  }
)

(define-map withdrawal-requests
  { fund-id: uint, request-id: uint }
  {
    amount: uint,
    reason: (string-ascii 256),
    requester: principal,
    parent-1-approved: bool,
    parent-2-approved: bool,
    trustee-approved: bool,
    is-executed: bool,
    created-at: uint
  }
)

(define-map fund-request-counter
  { fund-id: uint }
  { counter: uint }
)

;; Read-only functions

(define-read-only (get-fund (fund-id uint))
  (map-get? funds { fund-id: fund-id })
)

(define-read-only (get-withdrawal-request (fund-id uint) (request-id uint))
  (map-get? withdrawal-requests { fund-id: fund-id, request-id: request-id })
)

(define-read-only (get-fund-balance (fund-id uint))
  (match (map-get? funds { fund-id: fund-id })
    fund (ok (get balance fund))
    (err err-fund-not-found)
  )
)

(define-read-only (is-guardian (fund-id uint) (user principal))
  (match (map-get? funds { fund-id: fund-id })
    fund (ok (or 
      (is-eq user (get parent-1 fund))
      (match (get parent-2 fund)
        p2 (is-eq user p2)
        false
      )
      (match (get trustee fund)
        t (is-eq user t)
        false
      )
    ))
    (err err-fund-not-found)
  )
)

;; Public functions

(define-public (create-fund 
  (beneficiary principal)
  (parent-2-opt (optional principal))
  (trustee-opt (optional principal))
  (target-amount uint)
  (maturity-block uint)
)
  (let
    (
      (new-fund-id (+ (var-get fund-counter) u1))
    )
    (asserts! (> target-amount u0) err-invalid-amount)
    (asserts! (> maturity-block stacks-block-height) err-invalid-amount)
    
    (map-set funds
      { fund-id: new-fund-id }
      {
        beneficiary: beneficiary,
        parent-1: tx-sender,
        parent-2: parent-2-opt,
        trustee: trustee-opt,
        balance: u0,
        target-amount: target-amount,
        maturity-block: maturity-block,
        is-active: true
      }
    )
    
    (map-set fund-request-counter
      { fund-id: new-fund-id }
      { counter: u0 }
    )
    
    (var-set fund-counter new-fund-id)
    (ok new-fund-id)
  )
)

(define-public (deposit (fund-id uint) (amount uint))
  (let
    (
      (fund (unwrap! (map-get? funds { fund-id: fund-id }) err-fund-not-found))
    )
    (asserts! (get is-active fund) err-not-authorized)
    (asserts! (> amount u0) err-invalid-amount)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set funds
      { fund-id: fund-id }
      (merge fund { balance: (+ (get balance fund) amount) })
    )
    
    (ok true)
  )
)

(define-public (request-withdrawal 
  (fund-id uint)
  (amount uint)
  (reason (string-ascii 256))
)
  (let
    (
      (fund (unwrap! (map-get? funds { fund-id: fund-id }) err-fund-not-found))
      (request-counter-data (unwrap! (map-get? fund-request-counter { fund-id: fund-id }) err-fund-not-found))
      (new-request-id (+ (get counter request-counter-data) u1))
      (is-beneficiary (is-eq tx-sender (get beneficiary fund)))
      (is-guardian-result (unwrap! (is-guardian fund-id tx-sender) err-not-authorized))
    )
    (asserts! (get is-active fund) err-not-authorized)
    (asserts! (or is-beneficiary is-guardian-result) err-not-authorized)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (<= amount (get balance fund)) err-insufficient-balance)
    
    (map-set withdrawal-requests
      { fund-id: fund-id, request-id: new-request-id }
      {
        amount: amount,
        reason: reason,
        requester: tx-sender,
        parent-1-approved: false,
        parent-2-approved: false,
        trustee-approved: false,
        is-executed: false,
        created-at: stacks-block-height
      }
    )
    
    (map-set fund-request-counter
      { fund-id: fund-id }
      { counter: new-request-id }
    )
    
    (ok new-request-id)
  )
)

(define-public (approve-withdrawal (fund-id uint) (request-id uint))
  (let
    (
      (fund (unwrap! (map-get? funds { fund-id: fund-id }) err-fund-not-found))
      (request (unwrap! (map-get? withdrawal-requests { fund-id: fund-id, request-id: request-id }) err-fund-not-found))
      (is-parent-1 (is-eq tx-sender (get parent-1 fund)))
      (is-parent-2 (match (get parent-2 fund)
        p2 (is-eq tx-sender p2)
        false
      ))
      (is-trustee (match (get trustee fund)
        t (is-eq tx-sender t)
        false
      ))
    )
    (asserts! (not (get is-executed request)) err-already-approved)
    (asserts! (or is-parent-1 is-parent-2 is-trustee) err-not-authorized)
    
    (map-set withdrawal-requests
      { fund-id: fund-id, request-id: request-id }
      (merge request {
        parent-1-approved: (or (get parent-1-approved request) is-parent-1),
        parent-2-approved: (or (get parent-2-approved request) is-parent-2),
        trustee-approved: (or (get trustee-approved request) is-trustee)
      })
    )
    
    (ok true)
  )
)

(define-public (execute-withdrawal (fund-id uint) (request-id uint))
  (let
    (
      (fund (unwrap! (map-get? funds { fund-id: fund-id }) err-fund-not-found))
      (request (unwrap! (map-get? withdrawal-requests { fund-id: fund-id, request-id: request-id }) err-fund-not-found))
      (has-parent-2 (is-some (get parent-2 fund)))
      (has-trustee (is-some (get trustee fund)))
      (parent-1-ok (get parent-1-approved request))
      (parent-2-ok (or (not has-parent-2) (get parent-2-approved request)))
      (trustee-ok (or (not has-trustee) (get trustee-approved request)))
    )
    (asserts! (not (get is-executed request)) err-already-approved)
    (asserts! (and parent-1-ok parent-2-ok trustee-ok) err-not-approved)
    (asserts! (<= (get amount request) (get balance fund)) err-insufficient-balance)
    
    (try! (as-contract (stx-transfer? (get amount request) tx-sender (get beneficiary fund))))
    
    (map-set withdrawal-requests
      { fund-id: fund-id, request-id: request-id }
      (merge request { is-executed: true })
    )
    
    (map-set funds
      { fund-id: fund-id }
      (merge fund { balance: (- (get balance fund) (get amount request)) })
    )
    
    (ok true)
  )
)

(define-public (emergency-withdraw (fund-id uint))
  (let
    (
      (fund (unwrap! (map-get? funds { fund-id: fund-id }) err-fund-not-found))
    )
    (asserts! (>= stacks-block-height (get maturity-block fund)) err-not-authorized)
    (asserts! (is-eq tx-sender (get beneficiary fund)) err-not-authorized)
    (asserts! (> (get balance fund) u0) err-insufficient-balance)
    
    (try! (as-contract (stx-transfer? (get balance fund) tx-sender (get beneficiary fund))))
    
    (map-set funds
      { fund-id: fund-id }
      (merge fund { balance: u0, is-active: false })
    )
    
    (ok true)
  )
)

(define-public (deactivate-fund (fund-id uint))
  (let
    (
      (fund (unwrap! (map-get? funds { fund-id: fund-id }) err-fund-not-found))
    )
    (asserts! (is-eq tx-sender (get parent-1 fund)) err-not-authorized)
    
    (map-set funds
      { fund-id: fund-id }
      (merge fund { is-active: false })
    )
    
    (ok true)
  )
)