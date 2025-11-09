;; ResearchHub Smart Contract
;; A decentralized scientific research funding platform

;; Constants
(define-constant contract-director tx-sender)
(define-constant err-director-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-endowment (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-already-distributed (err u105))
(define-constant err-not-validated (err u106))
(define-constant err-unauthorized (err u107))

;; Data Variables
(define-data-var endowment-pool uint u0)
(define-data-var total-sponsors uint u0)
(define-data-var total-studies-submitted uint u0)
(define-data-var total-studies-funded uint u0)
(define-data-var study-id-nonce uint u0)

;; Data Maps
(define-map sponsors principal uint)

(define-map research-studies
  uint
  {
    researcher: principal,
    study-title: (string-ascii 100),
    field: (string-ascii 20),
    budget-request: uint,
    stage: (string-ascii 20),
    submitted-at: uint,
    concluded-at: (optional uint)
  }
)

(define-map study-validations
  uint
  {
    validated: bool,
    validated-by: (optional principal),
    validated-at: (optional uint)
  }
)

;; Read-only functions
(define-read-only (get-endowment-pool)
  (ok (var-get endowment-pool))
)

(define-read-only (get-sponsor-amount (sponsor principal))
  (ok (default-to u0 (map-get? sponsors sponsor)))
)

(define-read-only (get-total-sponsors)
  (ok (var-get total-sponsors))
)

(define-read-only (get-total-studies-submitted)
  (ok (var-get total-studies-submitted))
)

(define-read-only (get-total-studies-funded)
  (ok (var-get total-studies-funded))
)

(define-read-only (get-research-study (study-id uint))
  (ok (map-get? research-studies study-id))
)

(define-read-only (get-study-validation (study-id uint))
  (ok (map-get? study-validations study-id))
)

(define-read-only (is-contract-director (address principal))
  (ok (is-eq address contract-director))
)

;; Public functions

;; Sponsor the research endowment
(define-public (sponsor-research (amount uint))
  (let
    (
      (sponsor-current (default-to u0 (map-get? sponsors tx-sender)))
      (is-new-sponsor (is-eq sponsor-current u0))
    )
    (asserts! (> amount u0) err-invalid-amount)
    
    ;; Transfer STX from sender to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Update sponsor amount
    (map-set sponsors tx-sender (+ sponsor-current amount))
    
    ;; Update endowment pool
    (var-set endowment-pool (+ (var-get endowment-pool) amount))
    
    ;; Increment total sponsors if new
    (if is-new-sponsor
      (var-set total-sponsors (+ (var-get total-sponsors) u1))
      true
    )
    
    (ok amount)
  )
)

;; Submit a research study
(define-public (submit-research-study 
  (study-title (string-ascii 100)) 
  (field (string-ascii 20))
  (budget-request uint))
  (let
    (
      (new-study-id (+ (var-get study-id-nonce) u1))
    )
    (asserts! (> budget-request u0) err-invalid-amount)
    (asserts! (<= budget-request (var-get endowment-pool)) err-insufficient-endowment)
    
    ;; Create research study
    (map-set research-studies new-study-id
      {
        researcher: tx-sender,
        study-title: study-title,
        field: field,
        budget-request: budget-request,
        stage: "pending",
        submitted-at: stacks-block-height,
        concluded-at: none
      }
    )
    
    ;; Initialize validation status
    (map-set study-validations new-study-id
      {
        validated: false,
        validated-by: none,
        validated-at: none
      }
    )
    
    ;; Update counters
    (var-set study-id-nonce new-study-id)
    (var-set total-studies-submitted (+ (var-get total-studies-submitted) u1))
    
    (ok new-study-id)
  )
)

;; Validate a research study (director only)
(define-public (validate-research-study (study-id uint))
  (let
    (
      (study (unwrap! (map-get? research-studies study-id) err-not-found))
      (validation (unwrap! (map-get? study-validations study-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-director) err-director-only)
    (asserts! (is-eq (get validated validation) false) err-already-distributed)
    (asserts! (is-eq (get stage study) "pending") err-already-distributed)
    
    ;; Update validation status
    (map-set study-validations study-id
      {
        validated: true,
        validated-by: (some tx-sender),
        validated-at: (some stacks-block-height)
      }
    )
    
    ;; Update study stage
    (map-set research-studies study-id
      (merge study { stage: "validated" })
    )
    
    (ok true)
  )
)

;; Disburse funding for validated study
(define-public (disburse-funding (study-id uint))
  (let
    (
      (study (unwrap! (map-get? research-studies study-id) err-not-found))
      (validation (unwrap! (map-get? study-validations study-id) err-not-found))
      (budget (get budget-request study))
    )
    (asserts! (is-eq tx-sender (get researcher study)) err-unauthorized)
    (asserts! (get validated validation) err-not-validated)
    (asserts! (is-eq (get stage study) "validated") err-not-validated)
    (asserts! (>= (var-get endowment-pool) budget) err-insufficient-endowment)
    
    ;; Transfer budget to researcher
    (try! (as-contract (stx-transfer? budget tx-sender (get researcher study))))
    
    ;; Update endowment pool
    (var-set endowment-pool (- (var-get endowment-pool) budget))
    
    ;; Update study stage
    (map-set research-studies study-id
      (merge study { 
        stage: "funded",
        concluded-at: (some stacks-block-height)
      })
    )
    
    ;; Update funded counter
    (var-set total-studies-funded (+ (var-get total-studies-funded) u1))
    
    (ok budget)
  )
)

;; Deny a research study (director only)
(define-public (deny-research-study (study-id uint))
  (let
    (
      (study (unwrap! (map-get? research-studies study-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-director) err-director-only)
    (asserts! (is-eq (get stage study) "pending") err-already-distributed)
    
    ;; Update study stage
    (map-set research-studies study-id
      (merge study { stage: "denied" })
    )
    
    (ok true)
  )
)

;; Withdraw sponsorship (only uncommitted funds)
(define-public (withdraw-sponsorship (amount uint))
  (let
    (
      (sponsor-balance (default-to u0 (map-get? sponsors tx-sender)))
      (sender tx-sender)
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= sponsor-balance amount) err-insufficient-endowment)
    (asserts! (>= (var-get endowment-pool) amount) err-insufficient-endowment)
    
    ;; Transfer STX back to sponsor
    (try! (as-contract (stx-transfer? amount tx-sender sender)))
    
    ;; Update sponsor balance
    (map-set sponsors sender (- sponsor-balance amount))
    
    ;; Update endowment pool
    (var-set endowment-pool (- (var-get endowment-pool) amount))
    
    (ok amount)
  )
)