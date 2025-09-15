;; Smart Traffic Violation Fines Contract

;; Error constants
(define-constant ERR-UNAUTHORIZED-ACCESS (err u1001))
(define-constant ERR-VIOLATION-NOT-FOUND (err u1002))
(define-constant ERR-INVALID-AMOUNT (err u1003))
(define-constant ERR-PAYMENT-FAILED (err u1004))
(define-constant ERR-ALREADY-PAID (err u1005))
(define-constant ERR-INVALID-VIOLATION-TYPE (err u1006))
(define-constant ERR-OFFICER-NOT-AUTHORIZED (err u1007))
(define-constant ERR-INVALID-LICENSE-PLATE (err u1008))
(define-constant ERR-FINE-EXPIRED (err u1009))
(define-constant ERR-INSUFFICIENT-BALANCE (err u1010))
(define-constant ERR-INVALID-INPUT (err u1011))
(define-constant ERR-EMPTY-STRING (err u1012))
(define-constant ERR-CONTRACT-PAUSED (err u1013))

;; Validation constants
(define-constant MIN-FINE-AMOUNT u1000000)
(define-constant MAX-FINE-AMOUNT u100000000)
(define-constant FINE-EXPIRY-BLOCKS u144000)  ;; ~1000 blocks per day * 100 days
(define-constant PENALTY-RATE u10)  ;; 10% penalty per day overdue
(define-constant BLOCKS-PER-DAY u1440)  ;; Approximate blocks per day
(define-constant MIN-LICENSE-LENGTH u3)
(define-constant MAX-LICENSE-LENGTH u10)
(define-constant MIN-BADGE-LENGTH u1)
(define-constant MAX-BADGE-LENGTH u20)
(define-constant MIN-DEPARTMENT-LENGTH u1)
(define-constant MAX-DEPARTMENT-LENGTH u50)
(define-constant MIN-TYPE-NAME-LENGTH u1)
(define-constant MAX-TYPE-NAME-LENGTH u50)
(define-constant MIN-DESCRIPTION-LENGTH u1)
(define-constant MAX-DESCRIPTION-LENGTH u200)
(define-constant MIN-LOCATION-LENGTH u1)
(define-constant MAX-LOCATION-LENGTH u100)

;; Contract constants
(define-constant contract-owner tx-sender)

;; Data maps
(define-map violations
  { violation-id: uint }
  {
    officer-id: principal,
    license-plate: (string-ascii 10),
    violation-type: (string-ascii 50),
    fine-amount: uint,
    location: (string-ascii 100),
    timestamp: uint,
    is-paid: bool,
    payment-timestamp: (optional uint),
    block-height: uint
  }
)

(define-map authorized-officers
  { officer-id: principal }
  { 
    is-active: bool,
    badge-number: (string-ascii 20),
    department: (string-ascii 50)
  }
)

(define-map violation-types
  { type-name: (string-ascii 50) }
  {
    base-fine: uint,
    is-active: bool,
    description: (string-ascii 200)
  }
)

(define-map driver-records
  { license-plate: (string-ascii 10) }
  {
    total-violations: uint,
    total-fines-paid: uint,
    last-violation-block: uint
  }
)

;; Data variables
(define-data-var violation-counter uint u0)
(define-data-var total-fines-collected uint u0)
(define-data-var contract-active bool true)

;; Read-only functions
(define-read-only (get-violation (violation-id uint))
  (map-get? violations { violation-id: violation-id })
)

(define-read-only (get-officer-info (officer-id principal))
  (map-get? authorized-officers { officer-id: officer-id })
)

(define-read-only (get-violation-type (type-name (string-ascii 50)))
  (map-get? violation-types { type-name: type-name })
)

(define-read-only (get-driver-record (license-plate (string-ascii 10)))
  (map-get? driver-records { license-plate: license-plate })
)

(define-read-only (get-violation-counter)
  (var-get violation-counter)
)

(define-read-only (get-total-fines-collected)
  (var-get total-fines-collected)
)

(define-read-only (is-contract-active)
  (var-get contract-active)
)

(define-read-only (is-violation-expired (violation-id uint))
  (match (get-violation violation-id)
    violation-data 
    (let ((expiry-block (+ (get block-height violation-data) FINE-EXPIRY-BLOCKS)))
      (>= block-height expiry-block))
    false
  )
)

(define-read-only (calculate-fine-with-penalty (violation-id uint))
  (match (get-violation violation-id)
    violation-data
    (let (
      (base-fine (get fine-amount violation-data))
      (expiry-block (+ (get block-height violation-data) FINE-EXPIRY-BLOCKS))
    )
      (if (>= block-height expiry-block)
        (let ((days-overdue (/ (- block-height expiry-block) BLOCKS-PER-DAY)))
          (+ base-fine (* base-fine (/ (* days-overdue PENALTY-RATE) u100))))
        base-fine))
    u0
  )
)

;; Enhanced validation functions
(define-private (is-valid-string (input (string-ascii 200)) (min-len uint) (max-len uint))
  (let ((input-length (len input)))
    (and 
      (>= input-length min-len)
      (<= input-length max-len)
      (> input-length u0)
    )
  )
)

(define-private (is-valid-license-plate (license-plate (string-ascii 10)))
  (is-valid-string license-plate MIN-LICENSE-LENGTH MAX-LICENSE-LENGTH)
)

(define-private (is-valid-fine-amount (amount uint))
  (and 
    (>= amount MIN-FINE-AMOUNT)
    (<= amount MAX-FINE-AMOUNT)
  )
)

(define-private (is-authorized-officer (officer-id principal))
  (match (get-officer-info officer-id)
    officer-data (get is-active officer-data)
    false
  )
)

(define-private (is-valid-violation-type (type-name (string-ascii 50)))
  (match (get-violation-type type-name)
    type-data (get is-active type-data)
    false
  )
)

(define-private (is-valid-badge-number (badge-number (string-ascii 20)))
  (is-valid-string badge-number MIN-BADGE-LENGTH MAX-BADGE-LENGTH)
)

(define-private (is-valid-department (department (string-ascii 50)))
  (is-valid-string department MIN-DEPARTMENT-LENGTH MAX-DEPARTMENT-LENGTH)
)

(define-private (is-valid-type-name (type-name (string-ascii 50)))
  (is-valid-string type-name MIN-TYPE-NAME-LENGTH MAX-TYPE-NAME-LENGTH)
)

(define-private (is-valid-description (description (string-ascii 200)))
  (is-valid-string description MIN-DESCRIPTION-LENGTH MAX-DESCRIPTION-LENGTH)
)

(define-private (is-valid-location (location (string-ascii 100)))
  (is-valid-string location MIN-LOCATION-LENGTH MAX-LOCATION-LENGTH)
)

(define-private (is-valid-principal (principal-addr principal))
  (not (is-eq principal-addr 'SP000000000000000000002Q6VF78))
)

;; Contract state validation - FIXED
(define-private (assert-contract-active)
  (ok (asserts! (var-get contract-active) ERR-CONTRACT-PAUSED))
)

(define-private (assert-owner-only)
  (ok (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS))
)

;; Administrative functions
(define-public (add-authorized-officer (officer-id principal) (badge-number (string-ascii 20)) (department (string-ascii 50)))
  (begin
    (try! (assert-owner-only))
    (try! (assert-contract-active))
    (asserts! (is-valid-principal officer-id) ERR-INVALID-INPUT)
    (asserts! (is-valid-badge-number badge-number) ERR-INVALID-INPUT)
    (asserts! (is-valid-department department) ERR-INVALID-INPUT)
    (ok (map-set authorized-officers
      { officer-id: officer-id }
      {
        is-active: true,
        badge-number: badge-number,
        department: department
      }
    ))
  )
)

(define-public (deactivate-officer (officer-id principal))
  (begin
    (try! (assert-owner-only))
    (try! (assert-contract-active))
    (asserts! (is-valid-principal officer-id) ERR-INVALID-INPUT)
    (match (get-officer-info officer-id)
      officer-data
      (ok (map-set authorized-officers
        { officer-id: officer-id }
        (merge officer-data { is-active: false })
      ))
      ERR-OFFICER-NOT-AUTHORIZED
    )
  )
)

(define-public (add-violation-type (type-name (string-ascii 50)) (base-fine uint) (description (string-ascii 200)))
  (begin
    (try! (assert-owner-only))
    (try! (assert-contract-active))
    (asserts! (is-valid-type-name type-name) ERR-INVALID-INPUT)
    (asserts! (is-valid-fine-amount base-fine) ERR-INVALID-AMOUNT)
    (asserts! (is-valid-description description) ERR-INVALID-INPUT)
    (ok (map-set violation-types
      { type-name: type-name }
      {
        base-fine: base-fine,
        is-active: true,
        description: description
      }
    ))
  )
)

(define-public (deactivate-violation-type (type-name (string-ascii 50)))
  (begin
    (try! (assert-owner-only))
    (try! (assert-contract-active))
    (asserts! (is-valid-type-name type-name) ERR-INVALID-INPUT)
    (match (get-violation-type type-name)
      type-data
      (ok (map-set violation-types
        { type-name: type-name }
        (merge type-data { is-active: false })
      ))
      ERR-INVALID-VIOLATION-TYPE
    )
  )
)

;; Core violation management functions
(define-public (issue-violation 
  (license-plate (string-ascii 10))
  (violation-type (string-ascii 50))
  (location (string-ascii 100))
)
  (let (
    (new-violation-id (+ (var-get violation-counter) u1))
    (violation-type-data (unwrap! (get-violation-type violation-type) ERR-INVALID-VIOLATION-TYPE))
    (fine-amount (get base-fine violation-type-data))
  )
    (try! (assert-contract-active))
    (asserts! (is-authorized-officer tx-sender) ERR-OFFICER-NOT-AUTHORIZED)
    (asserts! (is-valid-license-plate license-plate) ERR-INVALID-LICENSE-PLATE)
    (asserts! (is-valid-violation-type violation-type) ERR-INVALID-VIOLATION-TYPE)
    (asserts! (is-valid-location location) ERR-INVALID-INPUT)
    
    ;; Create violation record
    (map-set violations
      { violation-id: new-violation-id }
      {
        officer-id: tx-sender,
        license-plate: license-plate,
        violation-type: violation-type,
        fine-amount: fine-amount,
        location: location,
        timestamp: block-height,
        is-paid: false,
        payment-timestamp: none,
        block-height: block-height
      }
    )
    
    ;; Update driver record
    (match (get-driver-record license-plate)
      existing-record
      (map-set driver-records
        { license-plate: license-plate }
        (merge existing-record {
          total-violations: (+ (get total-violations existing-record) u1),
          last-violation-block: block-height
        })
      )
      (map-set driver-records
        { license-plate: license-plate }
        {
          total-violations: u1,
          total-fines-paid: u0,
          last-violation-block: block-height
        }
      )
    )
    
    (var-set violation-counter new-violation-id)
    (ok new-violation-id)
  )
)

(define-public (pay-violation (violation-id uint))
  (let (
    (violation-data (unwrap! (get-violation violation-id) ERR-VIOLATION-NOT-FOUND))
    (fine-amount (calculate-fine-with-penalty violation-id))
    (license-plate (get license-plate violation-data))
  )
    (try! (assert-contract-active))
    (asserts! (not (get is-paid violation-data)) ERR-ALREADY-PAID)
    (asserts! (>= (stx-get-balance tx-sender) fine-amount) ERR-INSUFFICIENT-BALANCE)
    
    ;; Transfer payment to contract
    (try! (stx-transfer? fine-amount tx-sender (as-contract tx-sender)))
    
    ;; Update violation as paid
    (map-set violations
      { violation-id: violation-id }
      (merge violation-data {
        is-paid: true,
        payment-timestamp: (some block-height)
      })
    )
    
    ;; Update driver record
    (match (get-driver-record license-plate)
      driver-record
      (map-set driver-records
        { license-plate: license-plate }
        (merge driver-record {
          total-fines-paid: (+ (get total-fines-paid driver-record) fine-amount)
        })
      )
      ;; If no driver record exists, this is unexpected but handle gracefully
      true
    )
    
    ;; Update total collected
    (var-set total-fines-collected (+ (var-get total-fines-collected) fine-amount))
    (ok fine-amount)
  )
)

;; Emergency functions
(define-public (emergency-pause)
  (begin
    (try! (assert-owner-only))
    (var-set contract-active false)
    (ok true)
  )
)

(define-public (emergency-resume)
  (begin
    (try! (assert-owner-only))
    (var-set contract-active true)
    (ok true)
  )
)

(define-public (withdraw-funds (amount uint) (recipient principal))
  (begin
    (try! (assert-owner-only))
    (asserts! (is-valid-principal recipient) ERR-INVALID-INPUT)
    (asserts! (<= amount (stx-get-balance (as-contract tx-sender))) ERR-INSUFFICIENT-BALANCE)
    (as-contract (stx-transfer? amount tx-sender recipient))
  )
)

;; Utility functions for batch operations
(define-read-only (get-violations-by-license (license-plate (string-ascii 10)) (start-id uint) (end-id uint))
  (let ((violations-list (list)))
    (fold check-violation-match 
          (list start-id end-id) ;; This is a simplified example - in practice you'd need to implement proper iteration
          { target-plate: license-plate, results: violations-list }))
)

(define-private (check-violation-match (violation-id uint) (context { target-plate: (string-ascii 10), results: (list 10 uint) }))
  context ;; Placeholder - would implement actual matching logic
)

;; Contract initialization with default violation types
(map-set violation-types 
  { type-name: "speeding" } 
  { base-fine: u5000000, is-active: true, description: "Exceeding posted speed limit" })

(map-set violation-types 
  { type-name: "parking" } 
  { base-fine: u2500000, is-active: true, description: "Illegal parking violation" })

(map-set violation-types 
  { type-name: "red-light" } 
  { base-fine: u7500000, is-active: true, description: "Running a red traffic light" })

(map-set violation-types 
  { type-name: "stop-sign" } 
  { base-fine: u6000000, is-active: true, description: "Failure to stop at stop sign" })

(map-set violation-types 
  { type-name: "reckless-driving" } 
  { base-fine: u15000000, is-active: true, description: "Reckless or dangerous driving" })

(map-set violation-types 
  { type-name: "no-insurance" } 
  { base-fine: u10000000, is-active: true, description: "Driving without valid insurance" })

;; Print contract deployment info
(print "Smart Traffic Violation Fines Contract deployed successfully")