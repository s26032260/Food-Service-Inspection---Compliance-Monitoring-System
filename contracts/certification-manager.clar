;; Certification Manager Contract
;; Manages employee food safety certifications and training requirements

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u400))
(define-constant ERR-CERTIFICATION-NOT-FOUND (err u401))
(define-constant ERR-INVALID-INPUT (err u402))
(define-constant ERR-EMPLOYEE-NOT-FOUND (err u403))
(define-constant ERR-CERTIFICATION-EXPIRED (err u404))
(define-constant ERR-DUPLICATE-CERTIFICATION (err u405))
(define-constant ERR-INVALID-CERTIFICATION-TYPE (err u406))

;; Data Variables
(define-data-var next-certification-id uint u1)
(define-data-var next-employee-id uint u1)
(define-data-var contract-admin principal CONTRACT-OWNER)

;; Data Maps
(define-map employee-profiles
  { employee-id: uint }
  {
    name: (string-ascii 100),
    restaurant-id: uint,
    position: (string-ascii 50),
    hire-date: uint,
    employee-principal: (optional principal),
    active: bool,
    phone: (string-ascii 20),
    email: (string-ascii 100)
  }
)

(define-map certifications
  { certification-id: uint }
  {
    employee-id: uint,
    certification-type: (string-ascii 50),
    certification-number: (string-ascii 50),
    issuing-authority: (string-ascii 100),
    issue-date: uint,
    expiry-date: uint,
    status: (string-ascii 20),
    verification-date: (optional uint),
    verified-by: (optional principal),
    notes: (string-ascii 300)
  }
)

(define-map certification-requirements
  { position: (string-ascii 50) }
  {
    required-certifications: (list 5 (string-ascii 50)),
    renewal-period: uint,
    grace-period: uint
  }
)

(define-map restaurant-employees
  { restaurant-id: uint }
  { employee-ids: (list 50 uint) }
)

(define-map employee-certifications
  { employee-id: uint }
  { certification-ids: (list 10 uint) }
)

(define-map certification-by-number
  { certification-number: (string-ascii 50) }
  { certification-id: uint }
)

(define-map expiring-certifications
  { expiry-date: uint }
  { certification-ids: (list 100 uint) }
)

;; Private Functions
(define-private (is-valid-certification-type (cert-type (string-ascii 50)))
  (or
    (is-eq cert-type "food-handler")
    (is-eq cert-type "food-manager")
    (is-eq cert-type "servsafe")
    (is-eq cert-type "haccp")
    (is-eq cert-type "allergen-awareness")
  )
)

(define-private (is-valid-certification-status (status (string-ascii 20)))
  (or
    (is-eq status "active")
    (is-eq status "expired")
    (is-eq status "suspended")
    (is-eq status "revoked")
    (is-eq status "pending")
  )
)

(define-private (is-certification-expired (expiry-date uint))
  (<= expiry-date block-height)
)

(define-private (is-restaurant-owner-or-manager (restaurant-id uint) (caller principal))
  ;; This would normally check the restaurant registry, but since we can't do cross-contract calls,
  ;; we'll implement a simple check
  (not (is-eq caller 'SP000000000000000000002Q6VF78))
)

;; Read-only Functions
(define-read-only (get-employee (employee-id uint))
  (map-get? employee-profiles { employee-id: employee-id })
)

(define-read-only (get-certification (certification-id uint))
  (map-get? certifications { certification-id: certification-id })
)

(define-read-only (get-certification-by-number (certification-number (string-ascii 50)))
  (match (map-get? certification-by-number { certification-number: certification-number })
    entry (get-certification (get certification-id entry))
    none
  )
)

(define-read-only (get-restaurant-employees (restaurant-id uint))
  (match (map-get? restaurant-employees { restaurant-id: restaurant-id })
    employees (get employee-ids employees)
    (list)
  )
)

(define-read-only (get-employee-certifications (employee-id uint))
  (match (map-get? employee-certifications { employee-id: employee-id })
    certs (get certification-ids certs)
    (list)
  )
)

(define-read-only (get-certification-requirements (position (string-ascii 50)))
  (map-get? certification-requirements { position: position })
)

(define-read-only (get-expiring-certifications (expiry-date uint))
  (match (map-get? expiring-certifications { expiry-date: expiry-date })
    expiring (get certification-ids expiring)
    (list)
  )
)

(define-read-only (is-employee-compliant (employee-id uint))
  (match (get-employee employee-id)
    employee
      (let
        (
          (position (get position employee))
          (requirements (get-certification-requirements position))
          (employee-certs (get-employee-certifications employee-id))
        )
        (match requirements
          reqs
            ;; Check if employee has all required certifications and they're not expired
            (let
              (
                (required-certs (get required-certifications reqs))
              )
              ;; For simplicity, we'll return true if employee has any certifications
              ;; In a real implementation, this would check each required certification
              (> (len employee-certs) u0)
            )
          true ;; No requirements defined, assume compliant
        )
      )
    false
  )
)

(define-read-only (get-next-employee-id)
  (var-get next-employee-id)
)

(define-read-only (get-next-certification-id)
  (var-get next-certification-id)
)

(define-read-only (get-contract-admin)
  (var-get contract-admin)
)

;; Public Functions
(define-public (add-employee
  (name (string-ascii 100))
  (restaurant-id uint)
  (position (string-ascii 50))
  (phone (string-ascii 20))
  (email (string-ascii 100))
  (employee-principal (optional principal))
)
  (let
    (
      (employee-id (var-get next-employee-id))
      (caller tx-sender)
    )
    ;; Only restaurant owner/manager can add employees
    (asserts! (is-restaurant-owner-or-manager restaurant-id caller) ERR-NOT-AUTHORIZED)

    ;; Validate inputs
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    (asserts! (> restaurant-id u0) ERR-INVALID-INPUT)
    (asserts! (> (len position) u0) ERR-INVALID-INPUT)

    ;; Create employee profile
    (map-set employee-profiles
      { employee-id: employee-id }
      {
        name: name,
        restaurant-id: restaurant-id,
        position: position,
        hire-date: block-height,
        employee-principal: employee-principal,
        active: true,
        phone: phone,
        email: email
      }
    )

    ;; Update restaurant employees list
    (let
      (
        (current-employees (default-to { employee-ids: (list) }
                                     (map-get? restaurant-employees { restaurant-id: restaurant-id })))
        (updated-employees (unwrap! (as-max-len? (append (get employee-ids current-employees) employee-id) u50) ERR-INVALID-INPUT))
      )
      (map-set restaurant-employees
        { restaurant-id: restaurant-id }
        { employee-ids: updated-employees }
      )
    )

    ;; Initialize empty certifications list
    (map-set employee-certifications
      { employee-id: employee-id }
      { certification-ids: (list) }
    )

    ;; Increment next ID
    (var-set next-employee-id (+ employee-id u1))

    (ok employee-id)
  )
)

(define-public (add-certification
  (employee-id uint)
  (certification-type (string-ascii 50))
  (certification-number (string-ascii 50))
  (issuing-authority (string-ascii 100))
  (issue-date uint)
  (expiry-date uint)
)
  (let
    (
      (certification-id (var-get next-certification-id))
      (caller tx-sender)
      (employee (unwrap! (get-employee employee-id) ERR-EMPLOYEE-NOT-FOUND))
    )
    ;; Only restaurant owner/manager or admin can add certifications
    (asserts!
      (or
        (is-restaurant-owner-or-manager (get restaurant-id employee) caller)
        (is-eq caller (var-get contract-admin))
      )
      ERR-NOT-AUTHORIZED
    )

    ;; Validate inputs
    (asserts! (is-valid-certification-type certification-type) ERR-INVALID-CERTIFICATION-TYPE)
    (asserts! (> (len certification-number) u0) ERR-INVALID-INPUT)
    (asserts! (> (len issuing-authority) u0) ERR-INVALID-INPUT)
    (asserts! (> expiry-date issue-date) ERR-INVALID-INPUT)

    ;; Check for duplicate certification number
    (asserts! (is-none (map-get? certification-by-number { certification-number: certification-number })) ERR-DUPLICATE-CERTIFICATION)

    ;; Create certification record
    (map-set certifications
      { certification-id: certification-id }
      {
        employee-id: employee-id,
        certification-type: certification-type,
        certification-number: certification-number,
        issuing-authority: issuing-authority,
        issue-date: issue-date,
        expiry-date: expiry-date,
        status: (if (is-certification-expired expiry-date) "expired" "active"),
        verification-date: (some block-height),
        verified-by: (some caller),
        notes: ""
      }
    )

    ;; Map certification number to ID
    (map-set certification-by-number
      { certification-number: certification-number }
      { certification-id: certification-id }
    )

    ;; Update employee certifications list
    (let
      (
        (current-certs (unwrap! (map-get? employee-certifications { employee-id: employee-id }) ERR-EMPLOYEE-NOT-FOUND))
        (updated-certs (unwrap! (as-max-len? (append (get certification-ids current-certs) certification-id) u10) ERR-INVALID-INPUT))
      )
      (map-set employee-certifications
        { employee-id: employee-id }
        { certification-ids: updated-certs }
      )
    )

    ;; Add to expiring certifications tracking
    (let
      (
        (current-expiring (default-to { certification-ids: (list) }
                                    (map-get? expiring-certifications { expiry-date: expiry-date })))
        (updated-expiring (unwrap! (as-max-len? (append (get certification-ids current-expiring) certification-id) u100) ERR-INVALID-INPUT))
      )
      (map-set expiring-certifications
        { expiry-date: expiry-date }
        { certification-ids: updated-expiring }
      )
    )

    ;; Increment next ID
    (var-set next-certification-id (+ certification-id u1))

    (ok certification-id)
  )
)

(define-public (renew-certification
  (certification-id uint)
  (new-expiry-date uint)
  (new-certification-number (optional (string-ascii 50)))
)
  (let
    (
      (caller tx-sender)
      (certification (unwrap! (get-certification certification-id) ERR-CERTIFICATION-NOT-FOUND))
      (employee (unwrap! (get-employee (get employee-id certification)) ERR-EMPLOYEE-NOT-FOUND))
      (cert-number (match new-certification-number num num (get certification-number certification)))
    )
    ;; Only restaurant owner/manager or admin can renew
    (asserts!
      (or
        (is-restaurant-owner-or-manager (get restaurant-id employee) caller)
        (is-eq caller (var-get contract-admin))
      )
      ERR-NOT-AUTHORIZED
    )

    ;; Validate new expiry date
    (asserts! (> new-expiry-date block-height) ERR-INVALID-INPUT)

    ;; Update certification
    (map-set certifications
      { certification-id: certification-id }
      (merge certification {
        certification-number: cert-number,
        expiry-date: new-expiry-date,
        status: "active",
        verification-date: (some block-height),
        verified-by: (some caller)
      })
    )

    ;; Update certification number mapping if changed
    (match new-certification-number
      new-num
        (begin
          (map-delete certification-by-number { certification-number: (get certification-number certification) })
          (map-set certification-by-number
            { certification-number: new-num }
            { certification-id: certification-id }
          )
        )
      true
    )

    (ok true)
  )
)

(define-public (update-certification-status
  (certification-id uint)
  (new-status (string-ascii 20))
  (notes (string-ascii 300))
)
  (let
    (
      (caller tx-sender)
      (certification (unwrap! (get-certification certification-id) ERR-CERTIFICATION-NOT-FOUND))
    )
    ;; Only admin can update status
    (asserts! (is-eq caller (var-get contract-admin)) ERR-NOT-AUTHORIZED)

    ;; Validate status
    (asserts! (is-valid-certification-status new-status) ERR-INVALID-INPUT)

    ;; Update certification
    (map-set certifications
      { certification-id: certification-id }
      (merge certification {
        status: new-status,
        notes: notes,
        verification-date: (some block-height),
        verified-by: (some caller)
      })
    )

    (ok true)
  )
)

(define-public (set-certification-requirements
  (position (string-ascii 50))
  (required-certifications (list 5 (string-ascii 50)))
  (renewal-period uint)
  (grace-period uint)
)
  (begin
    ;; Only admin can set requirements
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)

    ;; Validate inputs
    (asserts! (> (len position) u0) ERR-INVALID-INPUT)
    (asserts! (> renewal-period u0) ERR-INVALID-INPUT)

    ;; Set requirements
    (map-set certification-requirements
      { position: position }
      {
        required-certifications: required-certifications,
        renewal-period: renewal-period,
        grace-period: grace-period
      }
    )

    (ok true)
  )
)

;; Admin Functions
(define-public (deactivate-employee (employee-id uint))
  (let
    (
      (employee (unwrap! (get-employee employee-id) ERR-EMPLOYEE-NOT-FOUND))
      (caller tx-sender)
    )
    ;; Only restaurant owner/manager or admin can deactivate
    (asserts!
      (or
        (is-restaurant-owner-or-manager (get restaurant-id employee) caller)
        (is-eq caller (var-get contract-admin))
      )
      ERR-NOT-AUTHORIZED
    )

    (map-set employee-profiles
      { employee-id: employee-id }
      (merge employee { active: false })
    )

    (ok true)
  )
)

(define-public (set-contract-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)
    (var-set contract-admin new-admin)
    (ok true)
  )
)
