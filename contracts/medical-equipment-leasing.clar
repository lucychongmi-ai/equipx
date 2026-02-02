;; EquipX Medical Equipment Leasing Protocol
;; A comprehensive smart contract for tokenizing medical equipment usage
;; and managing automated leasing agreements between providers and facilities

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_NOT_FOUND (err u404))
(define-constant ERR_ALREADY_EXISTS (err u409))
(define-constant ERR_INVALID_PARAMS (err u400))
(define-constant ERR_INSUFFICIENT_FUNDS (err u402))
(define-constant ERR_EQUIPMENT_NOT_AVAILABLE (err u410))
(define-constant ERR_LEASE_ALREADY_ACTIVE (err u411))
(define-constant ERR_LEASE_NOT_ACTIVE (err u412))
(define-constant ERR_PAYMENT_OVERDUE (err u413))

;; Equipment Status Enum
(define-constant EQUIPMENT_STATUS_AVAILABLE u0)
(define-constant EQUIPMENT_STATUS_LEASED u1)
(define-constant EQUIPMENT_STATUS_MAINTENANCE u2)
(define-constant EQUIPMENT_STATUS_RETIRED u3)

;; Lease Status Enum
(define-constant LEASE_STATUS_ACTIVE u0)
(define-constant LEASE_STATUS_COMPLETED u1)
(define-constant LEASE_STATUS_TERMINATED u2)
(define-constant LEASE_STATUS_OVERDUE u3)

;; Data Variables
(define-data-var equipment-id-nonce uint u0)
(define-data-var lease-id-nonce uint u0)
(define-data-var protocol-fee-rate uint u250) ;; 2.5% in basis points
(define-data-var contract-paused bool false)

;; Data Maps

;; Equipment Registry
(define-map equipment-registry
  { equipment-id: uint }
  {
    name: (string-ascii 64),
    description: (string-ascii 256),
    category: (string-ascii 32),
    manufacturer: (string-ascii 64),
    model: (string-ascii 64),
    serial-number: (string-ascii 32),
    owner: principal,
    daily-rate: uint,
    deposit-amount: uint,
    status: uint,
    total-usage-hours: uint,
    last-maintenance: uint,
    next-maintenance-due: uint,
    created-at: uint
  }
)

;; Lease Agreements
(define-map lease-agreements
  { lease-id: uint }
  {
    equipment-id: uint,
    lessor: principal,
    lessee: principal,
    start-date: uint,
    end-date: uint,
    daily-rate: uint,
    deposit-paid: uint,
    total-amount-due: uint,
    amount-paid: uint,
    status: uint,
    created-at: uint,
    last-payment: uint
  }
)

;; User Equipment Ownership
(define-map user-equipment
  { owner: principal, equipment-id: uint }
  { active: bool }
)

;; User Lease History
(define-map user-leases
  { user: principal, lease-id: uint }
  { role: (string-ascii 10) } ;; "lessor" or "lessee"
)

;; Equipment Usage Tracking
(define-map equipment-usage
  { equipment-id: uint, usage-date: uint }
  { hours-used: uint, maintenance-notes: (string-ascii 256) }
)

;; Payment Records
(define-map payment-records
  { lease-id: uint, payment-id: uint }
  {
    amount: uint,
    payment-date: uint,
    payment-type: (string-ascii 20), ;; "deposit", "rent", "fee"
    payer: principal
  }
)

;; Authorized Operators (for maintenance and management)
(define-map authorized-operators
  { operator: principal }
  { authorized: bool }
)

;; Private Functions

;; Generate next equipment ID
(define-private (get-next-equipment-id)
  (let
    ((next-id (+ (var-get equipment-id-nonce) u1)))
    (var-set equipment-id-nonce next-id)
    next-id
  )
)

;; Generate next lease ID
(define-private (get-next-lease-id)
  (let
    ((next-id (+ (var-get lease-id-nonce) u1)))
    (var-set lease-id-nonce next-id)
    next-id
  )
)

;; Calculate lease cost
(define-private (calculate-lease-cost (daily-rate uint) (days uint))
  (* daily-rate days)
)

;; Calculate protocol fee
(define-private (calculate-protocol-fee (amount uint))
  (/ (* amount (var-get protocol-fee-rate)) u10000)
)

;; Validate equipment exists and is available
(define-private (validate-equipment-available (equipment-id uint))
  (match (map-get? equipment-registry { equipment-id: equipment-id })
    equipment
    (if (is-eq (get status equipment) EQUIPMENT_STATUS_AVAILABLE)
      (ok true)
      ERR_EQUIPMENT_NOT_AVAILABLE
    )
    ERR_NOT_FOUND
  )
)

;; Check if user is authorized
(define-private (is-authorized (user principal))
  (or 
    (is-eq user CONTRACT_OWNER)
    (default-to false (get authorized (map-get? authorized-operators { operator: user })))
  )
)

;; Public Functions

;; Register new medical equipment
(define-public (register-equipment
    (name (string-ascii 64))
    (description (string-ascii 256))
    (category (string-ascii 32))
    (manufacturer (string-ascii 64))
    (model (string-ascii 64))
    (serial-number (string-ascii 32))
    (daily-rate uint)
    (deposit-amount uint)
  )
  (let
    (
      (equipment-id (get-next-equipment-id))
      (current-time burn-block-height)
    )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (> daily-rate u0) ERR_INVALID_PARAMS)
    (asserts! (> deposit-amount u0) ERR_INVALID_PARAMS)
    
    ;; Store equipment data
    (map-set equipment-registry
      { equipment-id: equipment-id }
      {
        name: name,
        description: description,
        category: category,
        manufacturer: manufacturer,
        model: model,
        serial-number: serial-number,
        owner: tx-sender,
        daily-rate: daily-rate,
        deposit-amount: deposit-amount,
        status: EQUIPMENT_STATUS_AVAILABLE,
        total-usage-hours: u0,
        last-maintenance: current-time,
        next-maintenance-due: (+ current-time u2160000), ;; 30 days in seconds
        created-at: current-time
      }
    )
    
    ;; Track user ownership
    (map-set user-equipment
      { owner: tx-sender, equipment-id: equipment-id }
      { active: true }
    )
    
    (ok equipment-id)
  )
)

;; Create lease agreement
(define-public (create-lease
    (equipment-id uint)
    (lessee principal)
    (lease-duration-days uint)
  )
  (let
    (
      (equipment (unwrap! (map-get? equipment-registry { equipment-id: equipment-id }) ERR_NOT_FOUND))
      (lease-id (get-next-lease-id))
      (current-time burn-block-height)
      (end-date (+ current-time (* lease-duration-days u86400))) ;; Convert days to seconds
      (total-cost (calculate-lease-cost (get daily-rate equipment) lease-duration-days))
      (protocol-fee (calculate-protocol-fee total-cost))
      (total-amount-due (+ total-cost protocol-fee (get deposit-amount equipment)))
    )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (is-eq tx-sender (get owner equipment)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status equipment) EQUIPMENT_STATUS_AVAILABLE) ERR_EQUIPMENT_NOT_AVAILABLE)
    (asserts! (> lease-duration-days u0) ERR_INVALID_PARAMS)
    (asserts! (not (is-eq tx-sender lessee)) ERR_INVALID_PARAMS)
    
    ;; Update equipment status
    (map-set equipment-registry
      { equipment-id: equipment-id }
      (merge equipment { status: EQUIPMENT_STATUS_LEASED })
    )
    
    ;; Create lease agreement
    (map-set lease-agreements
      { lease-id: lease-id }
      {
        equipment-id: equipment-id,
        lessor: tx-sender,
        lessee: lessee,
        start-date: current-time,
        end-date: end-date,
        daily-rate: (get daily-rate equipment),
        deposit-paid: u0,
        total-amount-due: total-amount-due,
        amount-paid: u0,
        status: LEASE_STATUS_ACTIVE,
        created-at: current-time,
        last-payment: u0
      }
    )
    
    ;; Track user lease history
    (map-set user-leases
      { user: tx-sender, lease-id: lease-id }
      { role: "lessor" }
    )
    (map-set user-leases
      { user: lessee, lease-id: lease-id }
      { role: "lessee" }
    )
    
    (ok lease-id)
  )
)

;; Make lease payment (deposit or rent)
(define-public (make-payment
    (lease-id uint)
    (amount uint)
    (payment-type (string-ascii 20))
  )
  (let
    (
      (lease (unwrap! (map-get? lease-agreements { lease-id: lease-id }) ERR_NOT_FOUND))
      (current-time burn-block-height)
    )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (is-eq tx-sender (get lessee lease)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status lease) LEASE_STATUS_ACTIVE) ERR_LEASE_NOT_ACTIVE)
    (asserts! (> amount u0) ERR_INVALID_PARAMS)
    
    ;; Transfer payment from lessee to lessor
    (try! (stx-transfer? amount tx-sender (get lessor lease)))
    
    ;; Update lease payment record
    (let
      ((updated-amount-paid (+ (get amount-paid lease) amount)))
      (map-set lease-agreements
        { lease-id: lease-id }
        (merge lease {
          amount-paid: updated-amount-paid,
          last-payment: current-time,
          deposit-paid: (if (is-eq payment-type "deposit")
                         (+ (get deposit-paid lease) amount)
                         (get deposit-paid lease))
        })
      )
    )
    
    ;; Record payment details
    (map-set payment-records
      { lease-id: lease-id, payment-id: current-time }
      {
        amount: amount,
        payment-date: current-time,
        payment-type: payment-type,
        payer: tx-sender
      }
    )
    
    (ok true)
  )
)

;; Return equipment and complete lease
(define-public (return-equipment (lease-id uint))
  (let
    (
      (lease (unwrap! (map-get? lease-agreements { lease-id: lease-id }) ERR_NOT_FOUND))
      (equipment (unwrap! (map-get? equipment-registry { equipment-id: (get equipment-id lease) }) ERR_NOT_FOUND))
      (current-time burn-block-height)
    )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (or (is-eq tx-sender (get lessee lease)) (is-eq tx-sender (get lessor lease))) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status lease) LEASE_STATUS_ACTIVE) ERR_LEASE_NOT_ACTIVE)
    
    ;; Update equipment status back to available
    (map-set equipment-registry
      { equipment-id: (get equipment-id lease) }
      (merge equipment { status: EQUIPMENT_STATUS_AVAILABLE })
    )
    
    ;; Complete lease
    (map-set lease-agreements
      { lease-id: lease-id }
      (merge lease { status: LEASE_STATUS_COMPLETED })
    )
    
    ;; Return deposit to lessee if payments are up to date
    (let
      ((deposit-amount (get deposit-paid lease)))
      (if (and (> deposit-amount u0) (>= (get amount-paid lease) (get total-amount-due lease)))
        (try! (stx-transfer? deposit-amount (get lessor lease) (get lessee lease)))
        true
      )
    )
    
    (ok true)
  )
)

;; Update equipment status (maintenance, retired, etc.)
(define-public (update-equipment-status (equipment-id uint) (new-status uint))
  (let
    ((equipment (unwrap! (map-get? equipment-registry { equipment-id: equipment-id }) ERR_NOT_FOUND)))
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (or (is-eq tx-sender (get owner equipment)) (is-authorized tx-sender)) ERR_UNAUTHORIZED)
    (asserts! (<= new-status EQUIPMENT_STATUS_RETIRED) ERR_INVALID_PARAMS)
    
    (map-set equipment-registry
      { equipment-id: equipment-id }
      (merge equipment { status: new-status })
    )
    
    (ok true)
  )
)

;; Record equipment usage
(define-public (record-usage
    (equipment-id uint)
    (hours-used uint)
    (maintenance-notes (string-ascii 256))
  )
  (let
    (
      (equipment (unwrap! (map-get? equipment-registry { equipment-id: equipment-id }) ERR_NOT_FOUND))
      (current-date burn-block-height)
    )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (or (is-eq tx-sender (get owner equipment)) (is-authorized tx-sender)) ERR_UNAUTHORIZED)
    (asserts! (> hours-used u0) ERR_INVALID_PARAMS)
    
    ;; Record usage
    (map-set equipment-usage
      { equipment-id: equipment-id, usage-date: current-date }
      { hours-used: hours-used, maintenance-notes: maintenance-notes }
    )
    
    ;; Update total usage hours
    (map-set equipment-registry
      { equipment-id: equipment-id }
      (merge equipment { total-usage-hours: (+ (get total-usage-hours equipment) hours-used) })
    )
    
    (ok true)
  )
)

;; Read-Only Functions

;; Get equipment details
(define-read-only (get-equipment (equipment-id uint))
  (map-get? equipment-registry { equipment-id: equipment-id })
)

;; Get lease details
(define-read-only (get-lease (lease-id uint))
  (map-get? lease-agreements { lease-id: lease-id })
)

;; Get user's equipment
(define-read-only (get-user-equipment (owner principal) (equipment-id uint))
  (map-get? user-equipment { owner: owner, equipment-id: equipment-id })
)

;; Calculate lease cost estimate
(define-read-only (calculate-lease-cost-estimate (daily-rate uint) (days uint))
  (let
    (
      (base-cost (* daily-rate days))
      (protocol-fee (calculate-protocol-fee base-cost))
    )
    {
      base-cost: base-cost,
      protocol-fee: protocol-fee,
      total-cost: (+ base-cost protocol-fee)
    }
  )
)

;; Get current protocol fee rate
(define-read-only (get-protocol-fee-rate)
  (var-get protocol-fee-rate)
)

;; Check if contract is paused
(define-read-only (is-contract-paused)
  (var-get contract-paused)
)

;; Get equipment usage for a specific date
(define-read-only (get-equipment-usage (equipment-id uint) (usage-date uint))
  (map-get? equipment-usage { equipment-id: equipment-id, usage-date: usage-date })
)

;; Get payment record
(define-read-only (get-payment-record (lease-id uint) (payment-id uint))
  (map-get? payment-records { lease-id: lease-id, payment-id: payment-id })
)

;; Administrative Functions

;; Pause/unpause contract (emergency function)
(define-public (set-contract-paused (paused bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set contract-paused paused)
    (ok paused)
  )
)

;; Update protocol fee rate
(define-public (update-protocol-fee-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (<= new-rate u1000) ERR_INVALID_PARAMS) ;; Max 10%
    (var-set protocol-fee-rate new-rate)
    (ok new-rate)
  )
)

;; Authorize operator
(define-public (authorize-operator (operator principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-set authorized-operators { operator: operator } { authorized: true })
    (ok true)
  )
)

