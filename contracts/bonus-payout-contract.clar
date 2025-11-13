;; Bonus Payout Contract
;; Automatically releases bonuses upon metric achievement

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u400))
(define-constant err-not-found (err u401))
(define-constant err-already-exists (err u402))
(define-constant err-insufficient-funds (err u403))
(define-constant err-invalid-amount (err u404))
(define-constant err-unauthorized (err u405))
(define-constant err-bonus-claimed (err u406))
(define-constant err-not-eligible (err u407))
(define-constant err-tier-not-found (err u408))
(define-constant err-invalid-tier (err u409))
(define-constant err-contract-inactive (err u410))

;; Bonus tier thresholds
(define-constant bronze-threshold u25)
(define-constant silver-threshold u50)
(define-constant gold-threshold u75)
(define-constant platinum-threshold u100)

;; Data Variables
(define-data-var total-bonus-pool uint u0)
(define-data-var total-distributed uint u0)
(define-data-var total-employees uint u0)
(define-data-var total-payouts uint u0)
(define-data-var contract-active bool true)

;; Data Maps

;; Store employee bonus information
(define-map employee-bonus
  principal
  {
    enrolled: bool,
    total-earned: uint,
    total-claimed: uint,
    pending-bonus: uint,
    current-tier: (string-ascii 20),
    last-payout: uint,
    payout-count: uint
  }
)

;; Store bonus tiers configuration
(define-map bonus-tiers
  (string-ascii 20)
  {
    min-score: uint,
    max-score: uint,
    bonus-percentage: uint,
    base-amount: uint,
    active: bool
  }
)

;; Store payout history
(define-map payout-history
  { employee: principal, payout-id: uint }
  {
    amount: uint,
    bonus-type: (string-ascii 20),
    tier: (string-ascii 20),
    paid-at: uint,
    performance-score: uint,
    status: (string-ascii 20)
  }
)

;; Store employee payout counter
(define-map employee-payout-counter
  principal
  uint
)

;; Store bonus pool by category
(define-map bonus-pool-category
  (string-ascii 30)
  {
    balance: uint,
    allocated: uint,
    distributed: uint,
    active: bool
  }
)

;; Store pending claims
(define-map pending-claims
  { employee: principal, claim-id: uint }
  {
    amount: uint,
    approved: bool,
    claimed: bool,
    requested-at: uint,
    approver: (optional principal)
  }
)

(define-data-var pending-claim-counter uint u0)

;; Read-only functions

(define-read-only (get-employee-bonus (employee principal))
  (map-get? employee-bonus employee)
)

(define-read-only (get-bonus-tier (tier (string-ascii 20)))
  (map-get? bonus-tiers tier)
)

(define-read-only (get-payout-history (employee principal) (payout-id uint))
  (map-get? payout-history { employee: employee, payout-id: payout-id })
)

(define-read-only (get-employee-payout-count (employee principal))
  (default-to u0 (map-get? employee-payout-counter employee))
)

(define-read-only (get-contract-stats)
  {
    total-pool: (var-get total-bonus-pool),
    total-distributed: (var-get total-distributed),
    total-employees: (var-get total-employees),
    total-payouts: (var-get total-payouts),
    active: (var-get contract-active)
  }
)

(define-read-only (get-pending-bonus (employee principal))
  (match (map-get? employee-bonus employee)
    bonus-data (get pending-bonus bonus-data)
    u0
  )
)

(define-read-only (calculate-bonus (performance-score uint) (base-salary uint))
  (let
    (
      (tier (get-tier-from-score performance-score))
    )
    (match (map-get? bonus-tiers tier)
      tier-data
        (/ (* base-salary (get bonus-percentage tier-data)) u100)
      u0
    )
  )
)

(define-read-only (get-tier-from-score (score uint))
  (if (>= score platinum-threshold)
    "platinum"
    (if (>= score gold-threshold)
      "gold"
      (if (>= score silver-threshold)
        "silver"
        (if (>= score bronze-threshold)
          "bronze"
          "none"
        )
      )
    )
  )
)

(define-read-only (is-employee-enrolled (employee principal))
  (match (map-get? employee-bonus employee)
    bonus-data (get enrolled bonus-data)
    false
  )
)

(define-read-only (get-pool-category (category (string-ascii 30)))
  (map-get? bonus-pool-category category)
)

;; Public functions

;; Enroll employee in bonus program
(define-public (enroll-employee (employee principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (var-get contract-active) err-contract-inactive)
    (asserts! (not (is-employee-enrolled employee)) err-already-exists)
    
    (map-set employee-bonus
      employee
      {
        enrolled: true,
        total-earned: u0,
        total-claimed: u0,
        pending-bonus: u0,
        current-tier: "none",
        last-payout: u0,
        payout-count: u0
      }
    )
    
    (var-set total-employees (+ (var-get total-employees) u1))
    (ok true)
  )
)

;; Configure bonus tier
(define-public (configure-tier
  (tier-name (string-ascii 20))
  (min-score uint)
  (max-score uint)
  (bonus-percentage uint)
  (base-amount uint)
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (< min-score max-score) err-invalid-tier)
    (asserts! (<= bonus-percentage u100) err-invalid-amount)
    
    (map-set bonus-tiers
      tier-name
      {
        min-score: min-score,
        max-score: max-score,
        bonus-percentage: bonus-percentage,
        base-amount: base-amount,
        active: true
      }
    )
    
    (ok true)
  )
)

;; Deposit to bonus pool
(define-public (deposit-to-pool (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> amount u0) err-invalid-amount)
    
    (var-set total-bonus-pool (+ (var-get total-bonus-pool) amount))
    (ok amount)
  )
)

;; Deposit to specific category pool
(define-public (deposit-to-category (category (string-ascii 30)) (amount uint))
  (let
    (
      (current-pool (default-to
        { balance: u0, allocated: u0, distributed: u0, active: true }
        (map-get? bonus-pool-category category)
      ))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> amount u0) err-invalid-amount)
    
    (map-set bonus-pool-category
      category
      {
        balance: (+ (get balance current-pool) amount),
        allocated: (get allocated current-pool),
        distributed: (get distributed current-pool),
        active: true
      }
    )
    
    (var-set total-bonus-pool (+ (var-get total-bonus-pool) amount))
    (ok amount)
  )
)

;; Process bonus payout
(define-public (process-bonus
  (employee principal)
  (performance-score uint)
  (bonus-amount uint)
)
  (let
    (
      (payout-count (get-employee-payout-count employee))
      (bonus-data (unwrap! (map-get? employee-bonus employee) err-not-found))
      (tier (get-tier-from-score performance-score))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (var-get contract-active) err-contract-inactive)
    (asserts! (get enrolled bonus-data) err-not-eligible)
    (asserts! (> bonus-amount u0) err-invalid-amount)
    (asserts! (>= (var-get total-bonus-pool) bonus-amount) err-insufficient-funds)
    
    ;; Update employee bonus info
    (map-set employee-bonus
      employee
      {
        enrolled: true,
        total-earned: (+ (get total-earned bonus-data) bonus-amount),
        total-claimed: (+ (get total-claimed bonus-data) bonus-amount),
        pending-bonus: u0,
        current-tier: tier,
        last-payout: stacks-block-height,
        payout-count: (+ (get payout-count bonus-data) u1)
      }
    )
    
    ;; Record payout history
    (map-set payout-history
      { employee: employee, payout-id: payout-count }
      {
        amount: bonus-amount,
        bonus-type: "performance",
        tier: tier,
        paid-at: stacks-block-height,
        performance-score: performance-score,
        status: "completed"
      }
    )
    
    ;; Update counters and totals
    (map-set employee-payout-counter employee (+ payout-count u1))
    (var-set total-distributed (+ (var-get total-distributed) bonus-amount))
    (var-set total-bonus-pool (- (var-get total-bonus-pool) bonus-amount))
    (var-set total-payouts (+ (var-get total-payouts) u1))
    
    (ok bonus-amount)
  )
)

;; Allocate pending bonus
(define-public (allocate-bonus (employee principal) (amount uint))
  (let
    (
      (bonus-data (unwrap! (map-get? employee-bonus employee) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (var-get contract-active) err-contract-inactive)
    (asserts! (get enrolled bonus-data) err-not-eligible)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= (var-get total-bonus-pool) amount) err-insufficient-funds)
    
    (map-set employee-bonus
      employee
      (merge bonus-data 
        {
          pending-bonus: (+ (get pending-bonus bonus-data) amount),
          total-earned: (+ (get total-earned bonus-data) amount)
        }
      )
    )
    
    (ok amount)
  )
)

;; Claim pending bonus
(define-public (claim-bonus)
  (let
    (
      (employee tx-sender)
      (bonus-data (unwrap! (map-get? employee-bonus employee) err-not-found))
      (pending (get pending-bonus bonus-data))
      (payout-count (get-employee-payout-count employee))
    )
    (asserts! (var-get contract-active) err-contract-inactive)
    (asserts! (get enrolled bonus-data) err-not-eligible)
    (asserts! (> pending u0) err-invalid-amount)
    (asserts! (>= (var-get total-bonus-pool) pending) err-insufficient-funds)
    
    ;; Update employee bonus
    (map-set employee-bonus
      employee
      (merge bonus-data
        {
          total-claimed: (+ (get total-claimed bonus-data) pending),
          pending-bonus: u0,
          last-payout: stacks-block-height,
          payout-count: (+ (get payout-count bonus-data) u1)
        }
      )
    )
    
    ;; Record payout
    (map-set payout-history
      { employee: employee, payout-id: payout-count }
      {
        amount: pending,
        bonus-type: "claimed",
        tier: (get current-tier bonus-data),
        paid-at: stacks-block-height,
        performance-score: u0,
        status: "completed"
      }
    )
    
    ;; Update totals
    (map-set employee-payout-counter employee (+ payout-count u1))
    (var-set total-distributed (+ (var-get total-distributed) pending))
    (var-set total-bonus-pool (- (var-get total-bonus-pool) pending))
    (var-set total-payouts (+ (var-get total-payouts) u1))
    
    (ok pending)
  )
)

;; Issue spot bonus
(define-public (issue-spot-bonus
  (employee principal)
  (amount uint)
  (bonus-type (string-ascii 20))
)
  (let
    (
      (payout-count (get-employee-payout-count employee))
      (bonus-data (unwrap! (map-get? employee-bonus employee) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (var-get contract-active) err-contract-inactive)
    (asserts! (get enrolled bonus-data) err-not-eligible)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= (var-get total-bonus-pool) amount) err-insufficient-funds)
    
    ;; Update employee bonus
    (map-set employee-bonus
      employee
      (merge bonus-data
        {
          total-earned: (+ (get total-earned bonus-data) amount),
          total-claimed: (+ (get total-claimed bonus-data) amount),
          last-payout: stacks-block-height,
          payout-count: (+ (get payout-count bonus-data) u1)
        }
      )
    )
    
    ;; Record payout
    (map-set payout-history
      { employee: employee, payout-id: payout-count }
      {
        amount: amount,
        bonus-type: bonus-type,
        tier: "spot",
        paid-at: stacks-block-height,
        performance-score: u0,
        status: "completed"
      }
    )
    
    ;; Update totals
    (map-set employee-payout-counter employee (+ payout-count u1))
    (var-set total-distributed (+ (var-get total-distributed) amount))
    (var-set total-bonus-pool (- (var-get total-bonus-pool) amount))
    (var-set total-payouts (+ (var-get total-payouts) u1))
    
    (ok amount)
  )
)

;; Toggle contract status
(define-public (toggle-contract-status)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-active (not (var-get contract-active)))
    (ok (var-get contract-active))
  )
)

;; Unenroll employee
(define-public (unenroll-employee (employee principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-employee-enrolled employee) err-not-found)
    
    (match (map-get? employee-bonus employee)
      bonus-data
        (begin
          (map-set employee-bonus
            employee
            (merge bonus-data { enrolled: false })
          )
          (ok true)
        )
      err-not-found
    )
  )
)

;; title: bonus-payout-contract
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

