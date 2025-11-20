;; On-Chain Delivery Escrow Protocol
;; Decentralized delivery service platform with automated escrow management, real-time status tracking,
;; driver reputation system, dispute resolution, and secure payment distribution between all parties

(define-constant ERR-UNAUTHORIZED-ACCESS (err u401))
(define-constant ERR-INSUFFICIENT-BALANCE (err u402))
(define-constant ERR-ORDER-NOT-FOUND (err u404))
(define-constant ERR-INVALID-ORDER-STATE (err u405))
(define-constant ERR-DELIVERY-WINDOW-EXPIRED (err u406))
(define-constant ERR-RESOURCE-ALREADY-EXISTS (err u407))
(define-constant ERR-INVALID-PARTICIPANT (err u408))
(define-constant ERR-FUNDS-LOCKED (err u409))
(define-constant ERR-DISPUTE-IN-PROGRESS (err u410))
(define-constant ERR-INVALID-PARAMETER (err u411))

(define-constant contract-administrator tx-sender)

(define-constant order-state-pending u1)
(define-constant order-state-assigned u2)
(define-constant order-state-collected u3)
(define-constant order-state-in-route u4)
(define-constant order-state-arrived u5)
(define-constant order-state-finalized u6)
(define-constant order-state-voided u7)
(define-constant order-state-under-dispute u8)

(define-constant platform-commission-rate u200)
(define-constant commission-calculation-base u10000)
(define-constant maximum-delivery-window-blocks u144)

(define-constant maximum-order-identifier u999999999)
(define-constant minimum-rating-value u1)
(define-constant maximum-rating-value u5)

(define-map delivery-orders
  { order-identifier: uint }
  {
    order-creator: principal,
    assigned-courier: (optional principal),
    total-payment-amount: uint,
    platform-commission-amount: uint,
    courier-payment-amount: uint,
    collection-address: (string-ascii 200),
    destination-address: (string-ascii 200),
    current-order-state: uint,
    order-creation-block: uint,
    delivery-deadline-block: uint,
    verification-code: (optional (string-ascii 10)),
    dispute-description: (optional (string-ascii 500))
  }
)

(define-map order-escrow-holdings
  { order-identifier: uint }
  { held-amount: uint }
)

(define-map courier-performance-metrics
  { courier-address: principal }
  { cumulative-rating-score: uint, total-rating-submissions: uint, completed-delivery-count: uint }
)

(define-map customer-order-registry
  { customer-address: principal, registry-index: uint }
  { order-identifier: uint }
)

(define-map courier-order-registry
  { courier-address: principal, registry-index: uint }
  { order-identifier: uint }
)

(define-data-var order-identifier-sequence uint u1)
(define-data-var accumulated-platform-revenue uint u0)

(define-map order-activity-log
  { order-identifier: uint, log-entry-index: uint }
  { activity-classification: (string-ascii 50), block-timestamp: uint, activity-metadata: (string-ascii 500) }
)

(define-map order-log-entry-counter
  { order-identifier: uint }
  { total-entries: uint }
)

(define-private (validate-order-identifier (order-id uint))
  (and (> order-id u0) (<= order-id maximum-order-identifier))
)

(define-private (validate-rating-score (rating-value uint))
  (and (>= rating-value minimum-rating-value) (<= rating-value maximum-rating-value))
)

(define-private (validate-string-content (text-input (string-ascii 200)))
  (> (len text-input) u0)
)

(define-private (validate-short-string (text-input (string-ascii 10)))
  (> (len text-input) u0)
)

(define-private (validate-long-string (text-input (string-ascii 500)))
  (> (len text-input) u0)
)

(define-private (validate-order-state (state-value uint))
  (and (>= state-value order-state-pending) (<= state-value order-state-under-dispute))
)

(define-private (compute-platform-commission (payment-amount uint))
  (/ (* payment-amount platform-commission-rate) commission-calculation-base)
)

(define-private (record-order-activity (order-id uint) (activity-type (string-ascii 50)) (activity-info (string-ascii 500)))
  (let (
    (existing-count (default-to u0 (get total-entries (map-get? order-log-entry-counter { order-identifier: order-id }))))
    (updated-count (+ existing-count u1))
  )
    (map-set order-activity-log 
      { order-identifier: order-id, log-entry-index: existing-count }
      { activity-classification: activity-type, block-timestamp: stacks-block-height, activity-metadata: activity-info }
    )
    (map-set order-log-entry-counter { order-identifier: order-id } { total-entries: updated-count })
    true
  )
)

(define-private (check-delivery-deadline-exceeded (order-id uint))
  (match (map-get? delivery-orders { order-identifier: order-id })
    order-details (> stacks-block-height (get delivery-deadline-block order-details))
    true
  )
)

(define-private (retrieve-customer-order-total (customer-principal principal))
  u0
)

(define-read-only (fetch-order-details (order-id uint))
  (begin
    (asserts! (validate-order-identifier order-id) none)
    (map-get? delivery-orders { order-identifier: order-id })
  )
)

(define-read-only (fetch-escrow-holdings (order-id uint))
  (begin
    (asserts! (validate-order-identifier order-id) none)
    (map-get? order-escrow-holdings { order-identifier: order-id })
  )
)

(define-read-only (fetch-courier-statistics (courier-principal principal))
  (match (map-get? courier-performance-metrics { courier-address: courier-principal })
    performance-data {
      average: (if (> (get total-rating-submissions performance-data) u0)
                 (/ (get cumulative-rating-score performance-data) (get total-rating-submissions performance-data))
                 u0),
      count: (get total-rating-submissions performance-data),
      total-deliveries: (get completed-delivery-count performance-data)
    }
    { average: u0, count: u0, total-deliveries: u0 }
  )
)

(define-read-only (fetch-order-activity-log (order-id uint))
  (begin
    (asserts! (validate-order-identifier order-id) u0)
    (let (
      (log-entry-total (default-to u0 (get total-entries (map-get? order-log-entry-counter { order-identifier: order-id }))))
    )
      log-entry-total
    )
  )
)

(define-read-only (fetch-activity-log-entry (order-id uint) (entry-index uint))
  (begin
    (asserts! (validate-order-identifier order-id) none)
    (map-get? order-activity-log { order-identifier: order-id, log-entry-index: entry-index })
  )
)

(define-read-only (fetch-platform-revenue-balance)
  (var-get accumulated-platform-revenue)
)

(define-public (initiate-delivery-order 
  (payment-amount uint)
  (collection-location (string-ascii 200))
  (destination-location (string-ascii 200))
  (secure-verification-code (string-ascii 10))
)
  (let (
    (new-order-id (var-get order-identifier-sequence))
    (calculated-commission (compute-platform-commission payment-amount))
    (courier-earnings (- payment-amount calculated-commission))
  )
    (asserts! (> payment-amount u0) ERR-INSUFFICIENT-BALANCE)
    (asserts! (>= (stx-get-balance tx-sender) payment-amount) ERR-INSUFFICIENT-BALANCE)
    (asserts! (validate-string-content collection-location) ERR-INVALID-PARAMETER)
    (asserts! (validate-string-content destination-location) ERR-INVALID-PARAMETER)
    (asserts! (validate-short-string secure-verification-code) ERR-INVALID-PARAMETER)
    
    (try! (stx-transfer? payment-amount tx-sender (as-contract tx-sender)))
    
    (map-set delivery-orders 
      { order-identifier: new-order-id }
      {
        order-creator: tx-sender,
        assigned-courier: none,
        total-payment-amount: payment-amount,
        platform-commission-amount: calculated-commission,
        courier-payment-amount: courier-earnings,
        collection-address: collection-location,
        destination-address: destination-location,
        current-order-state: order-state-pending,
        order-creation-block: stacks-block-height,
        delivery-deadline-block: (+ stacks-block-height maximum-delivery-window-blocks),
        verification-code: (some secure-verification-code),
        dispute-description: none
      }
    )
    
    (map-set order-escrow-holdings { order-identifier: new-order-id } { held-amount: payment-amount })
    
    (var-set order-identifier-sequence (+ new-order-id u1))
    
    (record-order-activity new-order-id "ORDER_INITIATED" "New delivery order created in system")
    
    (ok new-order-id)
  )
)

(define-public (courier-accept-order (order-id uint))
  (let (
    (order-details (unwrap! (map-get? delivery-orders { order-identifier: order-id }) ERR-ORDER-NOT-FOUND))
  )
    (asserts! (validate-order-identifier order-id) ERR-INVALID-PARAMETER)
    (asserts! (is-eq (get current-order-state order-details) order-state-pending) ERR-INVALID-ORDER-STATE)
    (asserts! (not (check-delivery-deadline-exceeded order-id)) ERR-DELIVERY-WINDOW-EXPIRED)
    (asserts! (is-none (get assigned-courier order-details)) ERR-RESOURCE-ALREADY-EXISTS)
    
    (map-set delivery-orders 
      { order-identifier: order-id }
      (merge order-details { 
        assigned-courier: (some tx-sender), 
        current-order-state: order-state-assigned 
      })
    )
    
    (record-order-activity order-id "COURIER_ASSIGNED" "Delivery courier accepted order assignment")
    
    (ok true)
  )
)

(define-public (progress-order-state (order-id uint) (updated-state uint))
  (let (
    (order-details (unwrap! (map-get? delivery-orders { order-identifier: order-id }) ERR-ORDER-NOT-FOUND))
    (courier-principal (unwrap! (get assigned-courier order-details) ERR-INVALID-PARTICIPANT))
  )
    (asserts! (validate-order-identifier order-id) ERR-INVALID-PARAMETER)
    (asserts! (is-eq tx-sender courier-principal) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (validate-order-state updated-state) ERR-INVALID-ORDER-STATE)
    (asserts! (not (check-delivery-deadline-exceeded order-id)) ERR-DELIVERY-WINDOW-EXPIRED)
    (asserts! (< (get current-order-state order-details) updated-state) ERR-INVALID-ORDER-STATE)
    
    (map-set delivery-orders 
      { order-identifier: order-id }
      (merge order-details { current-order-state: updated-state })
    )
    
    (record-order-activity order-id "STATE_PROGRESSION" "Order status advanced by courier")
    
    (ok true)
  )
)

(define-public (finalize-delivery-with-verification (order-id uint) (submitted-code (string-ascii 10)))
  (let (
    (order-details (unwrap! (map-get? delivery-orders { order-identifier: order-id }) ERR-ORDER-NOT-FOUND))
    (courier-principal (unwrap! (get assigned-courier order-details) ERR-INVALID-PARTICIPANT))
    (stored-verification-code (unwrap! (get verification-code order-details) ERR-INVALID-ORDER-STATE))
    (escrow-details (unwrap! (map-get? order-escrow-holdings { order-identifier: order-id }) ERR-ORDER-NOT-FOUND))
  )
    (asserts! (validate-order-identifier order-id) ERR-INVALID-PARAMETER)
    (asserts! (validate-short-string submitted-code) ERR-INVALID-PARAMETER)
    (asserts! (is-eq tx-sender courier-principal) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq (get current-order-state order-details) order-state-arrived) ERR-INVALID-ORDER-STATE)
    (asserts! (is-eq submitted-code stored-verification-code) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (not (check-delivery-deadline-exceeded order-id)) ERR-DELIVERY-WINDOW-EXPIRED)
    
    (try! (as-contract (stx-transfer? (get courier-payment-amount order-details) tx-sender courier-principal)))
    (var-set accumulated-platform-revenue (+ (var-get accumulated-platform-revenue) (get platform-commission-amount order-details)))
    
    (map-set delivery-orders 
      { order-identifier: order-id }
      (merge order-details { current-order-state: order-state-finalized })
    )
    
    (map-delete order-escrow-holdings { order-identifier: order-id })
    
    (match (map-get? courier-performance-metrics { courier-address: courier-principal })
      existing-metrics (map-set courier-performance-metrics 
        { courier-address: courier-principal }
        (merge existing-metrics { 
          completed-delivery-count: (+ (get completed-delivery-count existing-metrics) u1) 
        }))
      (map-set courier-performance-metrics 
        { courier-address: courier-principal }
        { cumulative-rating-score: u0, total-rating-submissions: u0, completed-delivery-count: u1 })
    )
    
    (record-order-activity order-id "DELIVERY_FINALIZED" "Payment distribution completed successfully")
    
    (ok true)
  )
)

(define-public (submit-courier-rating (order-id uint) (rating-score uint))
  (let (
    (order-details (unwrap! (map-get? delivery-orders { order-identifier: order-id }) ERR-ORDER-NOT-FOUND))
    (courier-principal (unwrap! (get assigned-courier order-details) ERR-INVALID-PARTICIPANT))
  )
    (asserts! (validate-order-identifier order-id) ERR-INVALID-PARAMETER)
    (asserts! (validate-rating-score rating-score) ERR-INVALID-PARAMETER)
    (asserts! (is-eq tx-sender (get order-creator order-details)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq (get current-order-state order-details) order-state-finalized) ERR-INVALID-ORDER-STATE)
    
    (match (map-get? courier-performance-metrics { courier-address: courier-principal })
      existing-metrics (map-set courier-performance-metrics 
        { courier-address: courier-principal }
        {
          cumulative-rating-score: (+ (get cumulative-rating-score existing-metrics) rating-score),
          total-rating-submissions: (+ (get total-rating-submissions existing-metrics) u1),
          completed-delivery-count: (get completed-delivery-count existing-metrics)
        })
      (map-set courier-performance-metrics 
        { courier-address: courier-principal }
        { cumulative-rating-score: rating-score, total-rating-submissions: u1, completed-delivery-count: u0 })
    )
    
    (record-order-activity order-id "RATING_SUBMITTED" "Customer rating recorded for courier")
    
    (ok true)
  )
)

(define-public (void-pending-order (order-id uint))
  (let (
    (order-details (unwrap! (map-get? delivery-orders { order-identifier: order-id }) ERR-ORDER-NOT-FOUND))
    (escrow-details (unwrap! (map-get? order-escrow-holdings { order-identifier: order-id }) ERR-ORDER-NOT-FOUND))
  )
    (asserts! (validate-order-identifier order-id) ERR-INVALID-PARAMETER)
    (asserts! (is-eq tx-sender (get order-creator order-details)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq (get current-order-state order-details) order-state-pending) ERR-INVALID-ORDER-STATE)
    
    (try! (as-contract (stx-transfer? (get held-amount escrow-details) tx-sender (get order-creator order-details))))
    
    (map-set delivery-orders 
      { order-identifier: order-id }
      (merge order-details { current-order-state: order-state-voided })
    )
    
    (map-delete order-escrow-holdings { order-identifier: order-id })
    
    (record-order-activity order-id "ORDER_VOIDED" "Customer initiated cancellation")
    
    (ok true)
  )
)

(define-public (file-order-dispute (order-id uint) (dispute-rationale (string-ascii 500)))
  (let (
    (order-details (unwrap! (map-get? delivery-orders { order-identifier: order-id }) ERR-ORDER-NOT-FOUND))
  )
    (asserts! (validate-order-identifier order-id) ERR-INVALID-PARAMETER)
    (asserts! (validate-long-string dispute-rationale) ERR-INVALID-PARAMETER)
    (asserts! (or (is-eq tx-sender (get order-creator order-details))
                  (is-eq tx-sender (unwrap! (get assigned-courier order-details) ERR-INVALID-PARTICIPANT))) 
              ERR-UNAUTHORIZED-ACCESS)
    (asserts! (>= (get current-order-state order-details) order-state-assigned) ERR-INVALID-ORDER-STATE)
    (asserts! (< (get current-order-state order-details) order-state-finalized) ERR-INVALID-ORDER-STATE)
    
    (map-set delivery-orders 
      { order-identifier: order-id }
      (merge order-details { 
        current-order-state: order-state-under-dispute,
        dispute-description: (some dispute-rationale)
      })
    )
    
    (record-order-activity order-id "DISPUTE_FILED" dispute-rationale)
    
    (ok true)
  )
)

(define-public (adjudicate-order-dispute (order-id uint) (refund-to-customer bool))
  (let (
    (order-details (unwrap! (map-get? delivery-orders { order-identifier: order-id }) ERR-ORDER-NOT-FOUND))
    (escrow-details (unwrap! (map-get? order-escrow-holdings { order-identifier: order-id }) ERR-ORDER-NOT-FOUND))
    (courier-principal (unwrap! (get assigned-courier order-details) ERR-INVALID-PARTICIPANT))
  )
    (asserts! (validate-order-identifier order-id) ERR-INVALID-PARAMETER)
    (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq (get current-order-state order-details) order-state-under-dispute) ERR-INVALID-ORDER-STATE)
    
    (if refund-to-customer
      (try! (as-contract (stx-transfer? (get held-amount escrow-details) tx-sender (get order-creator order-details))))
      (try! (as-contract (stx-transfer? (get courier-payment-amount order-details) tx-sender courier-principal)))
    )
    
    (var-set accumulated-platform-revenue (+ (var-get accumulated-platform-revenue) (get platform-commission-amount order-details)))
    
    (map-set delivery-orders 
      { order-identifier: order-id }
      (merge order-details { current-order-state: order-state-finalized })
    )
    
    (map-delete order-escrow-holdings { order-identifier: order-id })
    
    (record-order-activity order-id "DISPUTE_ADJUDICATED" 
      (if refund-to-customer "Customer awarded full refund" "Courier awarded payment"))
    
    (ok true)
  )
)

(define-public (process-expired-order (order-id uint))
  (let (
    (order-details (unwrap! (map-get? delivery-orders { order-identifier: order-id }) ERR-ORDER-NOT-FOUND))
    (escrow-details (unwrap! (map-get? order-escrow-holdings { order-identifier: order-id }) ERR-ORDER-NOT-FOUND))
  )
    (asserts! (validate-order-identifier order-id) ERR-INVALID-PARAMETER)
    (asserts! (check-delivery-deadline-exceeded order-id) ERR-INVALID-ORDER-STATE)
    (asserts! (< (get current-order-state order-details) order-state-finalized) ERR-INVALID-ORDER-STATE)
    
    (try! (as-contract (stx-transfer? (get held-amount escrow-details) tx-sender (get order-creator order-details))))
    
    (map-set delivery-orders 
      { order-identifier: order-id }
      (merge order-details { current-order-state: order-state-voided })
    )
    
    (map-delete order-escrow-holdings { order-identifier: order-id })
    
    (record-order-activity order-id "ORDER_EXPIRED" "Automatic refund processed for expired delivery")
    
    (ok true)
  )
)

(define-public (withdraw-accumulated-revenue (withdrawal-amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (<= withdrawal-amount (var-get accumulated-platform-revenue)) ERR-INSUFFICIENT-BALANCE)
    (asserts! (> withdrawal-amount u0) ERR-INVALID-PARAMETER)
    
    (try! (as-contract (stx-transfer? withdrawal-amount tx-sender contract-administrator)))
    (var-set accumulated-platform-revenue (- (var-get accumulated-platform-revenue) withdrawal-amount))
    
    (ok true)
  )
)