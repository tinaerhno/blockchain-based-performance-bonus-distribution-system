;; Performance Metric Contract
;; Tracks performance milestones securely for bonus distribution system

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-already-exists (err u302))
(define-constant err-unauthorized (err u303))
(define-constant err-invalid-value (err u304))
(define-constant err-metric-locked (err u305))
(define-constant err-goal-not-active (err u306))
(define-constant err-milestone-not-found (err u307))
(define-constant err-invalid-date (err u308))
(define-constant err-already-achieved (err u309))

;; Data Variables
(define-data-var total-employees uint u0)
(define-data-var total-goals uint u0)
(define-data-var total-milestones uint u0)
(define-data-var total-achievements uint u0)
(define-data-var contract-paused bool false)

;; Data Maps

;; Store employee information
(define-map employees
  principal
  {
    active: bool,
    registered-at: uint,
    total-goals: uint,
    total-achievements: uint,
    performance-score: uint,
    last-updated: uint
  }
)

;; Store performance goals
(define-map performance-goals
  { employee: principal, goal-id: uint }
  {
    goal-name: (string-ascii 50),
    description: (string-ascii 200),
    target-value: uint,
    current-value: uint,
    metric-type: (string-ascii 20),
    created-at: uint,
    deadline: uint,
    active: bool,
    weight: uint
  }
)

;; Store milestone achievements
(define-map milestones
  { employee: principal, milestone-id: uint }
  {
    goal-id: uint,
    achievement-value: uint,
    achieved-at: uint,
    verified: bool,
    verifier: (optional principal),
    bonus-eligible: bool,
    notes: (string-ascii 100)
  }
)

;; Store employee goal counter
(define-map employee-goal-counter
  principal
  uint
)

;; Store employee milestone counter
(define-map employee-milestone-counter
  principal
  uint
)

;; Store metric types
(define-map metric-types
  (string-ascii 20)
  {
    active: bool,
    min-value: uint,
    max-value: uint,
    description: (string-ascii 100)
  }
)

;; Store authorized verifiers
(define-map authorized-verifiers
  principal
  bool
)

;; Read-only functions

(define-read-only (get-employee-info (employee principal))
  (map-get? employees employee)
)

(define-read-only (get-performance-goal (employee principal) (goal-id uint))
  (map-get? performance-goals { employee: employee, goal-id: goal-id })
)

(define-read-only (get-milestone (employee principal) (milestone-id uint))
  (map-get? milestones { employee: employee, milestone-id: milestone-id })
)

(define-read-only (is-employee-registered (employee principal))
  (is-some (map-get? employees employee))
)

(define-read-only (get-employee-goal-count (employee principal))
  (default-to u0 (map-get? employee-goal-counter employee))
)

(define-read-only (get-employee-milestone-count (employee principal))
  (default-to u0 (map-get? employee-milestone-counter employee))
)

(define-read-only (get-contract-stats)
  {
    total-employees: (var-get total-employees),
    total-goals: (var-get total-goals),
    total-milestones: (var-get total-milestones),
    total-achievements: (var-get total-achievements),
    paused: (var-get contract-paused)
  }
)

(define-read-only (is-verifier (account principal))
  (default-to false (map-get? authorized-verifiers account))
)

(define-read-only (is-goal-achieved (employee principal) (goal-id uint))
  (match (map-get? performance-goals { employee: employee, goal-id: goal-id })
    goal-data (>= (get current-value goal-data) (get target-value goal-data))
    false
  )
)

(define-read-only (get-metric-type-info (metric-type (string-ascii 20)))
  (map-get? metric-types metric-type)
)

;; Public functions

;; Register employee
(define-public (register-employee (employee principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (var-get contract-paused)) err-unauthorized)
    (asserts! (not (is-employee-registered employee)) err-already-exists)
    
    (map-set employees
      employee
      {
        active: true,
        registered-at: stacks-block-height,
        total-goals: u0,
        total-achievements: u0,
        performance-score: u0,
        last-updated: stacks-block-height
      }
    )
    
    (var-set total-employees (+ (var-get total-employees) u1))
    (ok true)
  )
)

;; Add metric type (owner only)
(define-public (add-metric-type 
  (metric-type (string-ascii 20))
  (min-value uint)
  (max-value uint)
  (description (string-ascii 100))
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> (len metric-type) u0) err-invalid-value)
    (asserts! (<= min-value max-value) err-invalid-value)
    
    (map-set metric-types
      metric-type
      {
        active: true,
        min-value: min-value,
        max-value: max-value,
        description: description
      }
    )
    
    (ok true)
  )
)

;; Create performance goal
(define-public (create-goal
  (employee principal)
  (goal-name (string-ascii 50))
  (description (string-ascii 200))
  (target-value uint)
  (metric-type (string-ascii 20))
  (deadline uint)
  (weight uint)
)
  (let
    (
      (goal-count (get-employee-goal-count employee))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender employee)) err-unauthorized)
    (asserts! (not (var-get contract-paused)) err-unauthorized)
    (asserts! (is-employee-registered employee) err-not-found)
    (asserts! (> target-value u0) err-invalid-value)
    (asserts! (> deadline stacks-block-height) err-invalid-date)
    (asserts! (> (len goal-name) u0) err-invalid-value)
    (asserts! (<= weight u100) err-invalid-value)
    
    (map-set performance-goals
      { employee: employee, goal-id: goal-count }
      {
        goal-name: goal-name,
        description: description,
        target-value: target-value,
        current-value: u0,
        metric-type: metric-type,
        created-at: stacks-block-height,
        deadline: deadline,
        active: true,
        weight: weight
      }
    )
    
    ;; Update employee info
    (match (map-get? employees employee)
      emp-data
        (map-set employees
          employee
          (merge emp-data 
            { 
              total-goals: (+ (get total-goals emp-data) u1),
              last-updated: stacks-block-height
            }
          )
        )
      false
    )
    
    (map-set employee-goal-counter employee (+ goal-count u1))
    (var-set total-goals (+ (var-get total-goals) u1))
    (ok goal-count)
  )
)

;; Update goal progress
(define-public (update-progress
  (employee principal)
  (goal-id uint)
  (new-value uint)
)
  (let
    (
      (goal-data (unwrap! (map-get? performance-goals { employee: employee, goal-id: goal-id }) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner) 
                  (or (is-eq tx-sender employee)
                      (is-verifier tx-sender))) err-unauthorized)
    (asserts! (not (var-get contract-paused)) err-unauthorized)
    (asserts! (get active goal-data) err-goal-not-active)
    (asserts! (>= new-value (get current-value goal-data)) err-invalid-value)
    
    (map-set performance-goals
      { employee: employee, goal-id: goal-id }
      (merge goal-data { current-value: new-value })
    )
    
    ;; Update employee last-updated
    (match (map-get? employees employee)
      emp-data
        (map-set employees
          employee
          (merge emp-data { last-updated: stacks-block-height })
        )
      false
    )
    
    (ok new-value)
  )
)

;; Record milestone achievement
(define-public (record-milestone
  (employee principal)
  (goal-id uint)
  (achievement-value uint)
  (notes (string-ascii 100))
)
  (let
    (
      (milestone-count (get-employee-milestone-count employee))
      (goal-data (unwrap! (map-get? performance-goals { employee: employee, goal-id: goal-id }) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-verifier tx-sender)) err-unauthorized)
    (asserts! (not (var-get contract-paused)) err-unauthorized)
    (asserts! (get active goal-data) err-goal-not-active)
    (asserts! (>= achievement-value (get target-value goal-data)) err-invalid-value)
    
    (map-set milestones
      { employee: employee, milestone-id: milestone-count }
      {
        goal-id: goal-id,
        achievement-value: achievement-value,
        achieved-at: stacks-block-height,
        verified: true,
        verifier: (some tx-sender),
        bonus-eligible: true,
        notes: notes
      }
    )
    
    ;; Update employee achievements
    (match (map-get? employees employee)
      emp-data
        (map-set employees
          employee
          (merge emp-data 
            { 
              total-achievements: (+ (get total-achievements emp-data) u1),
              performance-score: (+ (get performance-score emp-data) (get weight goal-data)),
              last-updated: stacks-block-height
            }
          )
        )
      false
    )
    
    (map-set employee-milestone-counter employee (+ milestone-count u1))
    (var-set total-milestones (+ (var-get total-milestones) u1))
    (var-set total-achievements (+ (var-get total-achievements) u1))
    
    (ok milestone-count)
  )
)

;; Add authorized verifier
(define-public (add-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set authorized-verifiers verifier true)
    (ok true)
  )
)

;; Remove verifier
(define-public (remove-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set authorized-verifiers verifier false)
    (ok true)
  )
)

;; Deactivate goal
(define-public (deactivate-goal (employee principal) (goal-id uint))
  (let
    (
      (goal-data (unwrap! (map-get? performance-goals { employee: employee, goal-id: goal-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set performance-goals
      { employee: employee, goal-id: goal-id }
      (merge goal-data { active: false })
    )
    
    (ok true)
  )
)

;; Toggle contract pause
(define-public (toggle-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

;; Deactivate employee
(define-public (deactivate-employee (employee principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-employee-registered employee) err-not-found)
    
    (match (map-get? employees employee)
      emp-data
        (begin
          (map-set employees
            employee
            (merge emp-data { active: false, last-updated: stacks-block-height })
          )
          (ok true)
        )
      err-not-found
    )
  )
)

;; Reactivate employee
(define-public (reactivate-employee (employee principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-employee-registered employee) err-not-found)
    
    (match (map-get? employees employee)
      emp-data
        (begin
          (map-set employees
            employee
            (merge emp-data { active: true, last-updated: stacks-block-height })
          )
          (ok true)
        )
      err-not-found
    )
  )
)

;; title: performance-metric-contract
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

