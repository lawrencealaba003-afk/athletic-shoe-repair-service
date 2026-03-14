;; title: athletic_shoe_repair_service
;; version: 1.0.0
;; summary: Smart contract for Athletic Shoe Repair Service

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-INVALID-STATUS u400)
(define-constant ERR-ALREADY-EXISTS u409)
(define-constant ERR-INSUFFICIENT-BALANCE u402)

(define-constant REPAIR-STATUS-PENDING u0)
(define-constant REPAIR-STATUS-IN-PROGRESS u1)
(define-constant REPAIR-STATUS-COMPLETED u2)
(define-constant REPAIR-STATUS-CANCELLED u3)

(define-data-var contract-owner principal tx-sender)
(define-data-var repair-counter uint u0)
(define-data-var total-revenue uint u0)

(define-map repairs
  { repair-id: uint }
  {
    customer: principal,
    shoe-type: (string-ascii 50),
    repair-type: (string-ascii 100),
    status: uint,
    cost: uint,
    created-at: uint,
    completed-at: uint,
    notes: (string-ascii 255)
  }
)

(define-map customer-repairs
  { customer: principal }
  { repair-ids: (list 100 uint) }
)

(define-map payments
  { repair-id: uint }
  { amount-paid: uint, paid-at: uint }
)

(define-read-only (get-repair (repair-id uint))
  (map-get? repairs { repair-id: repair-id })
)

(define-read-only (get-customer-repair-count (customer principal))
  (let ((result (map-get? customer-repairs { customer: customer })))
    (match result
      repairs-data (ok (len (get repair-ids repairs-data)))
      (err ERR-NOT-FOUND)
    )
  )
)

(define-read-only (get-contract-stats)
  (ok {
    total-repairs: (var-get repair-counter),
    total-revenue: (var-get total-revenue),
    owner: (var-get contract-owner)
  })
)

(define-public (create-repair (shoe-type (string-ascii 50)) (repair-type (string-ascii 100)) (cost uint) (notes (string-ascii 255)))
  (let ((new-id (+ (var-get repair-counter) u1)))
    (map-set repairs
      { repair-id: new-id }
      {
        customer: tx-sender,
        shoe-type: shoe-type,
        repair-type: repair-type,
        status: REPAIR-STATUS-PENDING,
        cost: cost,
        created-at: burn-block-height,
        completed-at: u0,
        notes: notes
      }
    )
    (var-set repair-counter new-id)
    (ok new-id)
  )
)

(define-public (update-repair-status (repair-id uint) (new-status uint))
  (let ((repair (map-get? repairs { repair-id: repair-id })))
    (match repair
      repair-data
      (if (is-eq tx-sender (var-get contract-owner))
        (begin
          (map-set repairs
            { repair-id: repair-id }
            (merge repair-data { status: new-status, completed-at: (if (is-eq new-status REPAIR-STATUS-COMPLETED) burn-block-height u0) })
          )
          (ok true)
        )
        (err ERR-UNAUTHORIZED)
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (pay-for-repair (repair-id uint) (amount uint))
  (let ((repair (map-get? repairs { repair-id: repair-id })))
    (match repair
      repair-data
      (if (is-eq tx-sender (get customer repair-data))
        (if (>= amount (get cost repair-data))
          (begin
            (map-set payments
              { repair-id: repair-id }
              { amount-paid: amount, paid-at: burn-block-height }
            )
            (var-set total-revenue (+ (var-get total-revenue) amount))
            (ok true)
          )
          (err ERR-INSUFFICIENT-BALANCE)
        )
        (err ERR-UNAUTHORIZED)
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (cancel-repair (repair-id uint))
  (let ((repair (map-get? repairs { repair-id: repair-id })))
    (match repair
      repair-data
      (if (is-eq tx-sender (get customer repair-data))
        (begin
          (map-set repairs
            { repair-id: repair-id }
            (merge repair-data { status: REPAIR-STATUS-CANCELLED })
          )
          (ok true)
        )
        (err ERR-UNAUTHORIZED)
      )
      (err ERR-NOT-FOUND)
    )
  )
)
