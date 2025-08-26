;; Care Plan Tracking Contract
;; Manages resident care plans, medication schedules, and administration records

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-RESIDENT-NOT-FOUND (err u101))
(define-constant ERR-CARE-PLAN-NOT-FOUND (err u102))
(define-constant ERR-MEDICATION-NOT-FOUND (err u103))
(define-constant ERR-INVALID-INPUT (err u104))
(define-constant ERR-ALREADY-EXISTS (err u105))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Data variables
(define-data-var next-resident-id uint u1)
(define-data-var next-care-plan-id uint u1)
(define-data-var next-medication-id uint u1)
(define-data-var next-admin-record-id uint u1)

;; Data maps
(define-map residents
  { resident-id: uint }
  {
    name: (string-ascii 100),
    admission-date: uint,
    care-level: (string-ascii 20),
    emergency-contact: (string-ascii 100),
    medical-conditions: (string-ascii 500),
    allergies: (string-ascii 300),
    active: bool
  }
)

(define-map care-plans
  { care-plan-id: uint }
  {
    resident-id: uint,
    plan-type: (string-ascii 50),
    description: (string-ascii 1000),
    start-date: uint,
    end-date: uint,
    created-by: principal,
    last-updated: uint,
    active: bool
  }
)

(define-map medications
  { medication-id: uint }
  {
    resident-id: uint,
    medication-name: (string-ascii 100),
    dosage: (string-ascii 50),
    frequency: (string-ascii 50),
    route: (string-ascii 30),
    prescriber: (string-ascii 100),
    start-date: uint,
    end-date: (optional uint),
    special-instructions: (string-ascii 500),
    active: bool
  }
)

(define-map administration-records
  { admin-record-id: uint }
  {
    medication-id: uint,
    resident-id: uint,
    administered-by: principal,
    scheduled-time: uint,
    actual-time: uint,
    dosage-given: (string-ascii 50),
    notes: (string-ascii 300),
    status: (string-ascii 20)
  }
)

;; Authorization maps
(define-map authorized-staff principal bool)
(define-map authorized-admins principal bool)

;; Helper functions
(define-private (is-authorized-staff (user principal))
  (default-to false (map-get? authorized-staff user))
)

(define-private (is-authorized-admin (user principal))
  (or (is-eq user CONTRACT-OWNER) (default-to false (map-get? authorized-admins user)))
)

(define-private (is-authorized-user (user principal))
  (or (is-authorized-admin user) (is-authorized-staff user))
)

;; Admin functions
(define-public (add-authorized-staff (staff-member principal))
  (begin
    (asserts! (is-authorized-admin tx-sender) ERR-NOT-AUTHORIZED)
    (ok (map-set authorized-staff staff-member true))
  )
)

(define-public (remove-authorized-staff (staff-member principal))
  (begin
    (asserts! (is-authorized-admin tx-sender) ERR-NOT-AUTHORIZED)
    (ok (map-delete authorized-staff staff-member))
  )
)

(define-public (add-authorized-admin (admin principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (ok (map-set authorized-admins admin true))
  )
)

;; Resident management functions
(define-public (register-resident
  (name (string-ascii 100))
  (admission-date uint)
  (care-level (string-ascii 20))
  (emergency-contact (string-ascii 100))
  (medical-conditions (string-ascii 500))
  (allergies (string-ascii 300))
)
  (let ((resident-id (var-get next-resident-id)))
    (asserts! (is-authorized-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    (asserts! (> admission-date u0) ERR-INVALID-INPUT)

    (map-set residents
      { resident-id: resident-id }
      {
        name: name,
        admission-date: admission-date,
        care-level: care-level,
        emergency-contact: emergency-contact,
        medical-conditions: medical-conditions,
        allergies: allergies,
        active: true
      }
    )
    (var-set next-resident-id (+ resident-id u1))
    (ok resident-id)
  )
)

(define-public (update-resident-info
  (resident-id uint)
  (care-level (string-ascii 20))
  (emergency-contact (string-ascii 100))
  (medical-conditions (string-ascii 500))
  (allergies (string-ascii 300))
)
  (let ((resident (unwrap! (map-get? residents { resident-id: resident-id }) ERR-RESIDENT-NOT-FOUND)))
    (asserts! (is-authorized-user tx-sender) ERR-NOT-AUTHORIZED)

    (map-set residents
      { resident-id: resident-id }
      (merge resident {
        care-level: care-level,
        emergency-contact: emergency-contact,
        medical-conditions: medical-conditions,
        allergies: allergies
      })
    )
    (ok true)
  )
)

;; Care plan management functions
(define-public (create-care-plan
  (resident-id uint)
  (plan-type (string-ascii 50))
  (description (string-ascii 1000))
  (start-date uint)
  (end-date uint)
)
  (let ((care-plan-id (var-get next-care-plan-id)))
    (asserts! (is-authorized-user tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (map-get? residents { resident-id: resident-id })) ERR-RESIDENT-NOT-FOUND)
    (asserts! (> (len plan-type) u0) ERR-INVALID-INPUT)
    (asserts! (> start-date u0) ERR-INVALID-INPUT)
    (asserts! (> end-date start-date) ERR-INVALID-INPUT)

    (map-set care-plans
      { care-plan-id: care-plan-id }
      {
        resident-id: resident-id,
        plan-type: plan-type,
        description: description,
        start-date: start-date,
        end-date: end-date,
        created-by: tx-sender,
        last-updated: block-height,
        active: true
      }
    )
    (var-set next-care-plan-id (+ care-plan-id u1))
    (ok care-plan-id)
  )
)

(define-public (update-care-plan
  (care-plan-id uint)
  (description (string-ascii 1000))
  (end-date uint)
)
  (let ((care-plan (unwrap! (map-get? care-plans { care-plan-id: care-plan-id }) ERR-CARE-PLAN-NOT-FOUND)))
    (asserts! (is-authorized-user tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (get active care-plan) ERR-CARE-PLAN-NOT-FOUND)
    (asserts! (> end-date (get start-date care-plan)) ERR-INVALID-INPUT)

    (map-set care-plans
      { care-plan-id: care-plan-id }
      (merge care-plan {
        description: description,
        end-date: end-date,
        last-updated: block-height
      })
    )
    (ok true)
  )
)

;; Medication management functions
(define-public (add-medication
  (resident-id uint)
  (medication-name (string-ascii 100))
  (dosage (string-ascii 50))
  (frequency (string-ascii 50))
  (route (string-ascii 30))
  (prescriber (string-ascii 100))
  (start-date uint)
  (end-date (optional uint))
  (special-instructions (string-ascii 500))
)
  (let ((medication-id (var-get next-medication-id)))
    (asserts! (is-authorized-user tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (map-get? residents { resident-id: resident-id })) ERR-RESIDENT-NOT-FOUND)
    (asserts! (> (len medication-name) u0) ERR-INVALID-INPUT)
    (asserts! (> start-date u0) ERR-INVALID-INPUT)

    (map-set medications
      { medication-id: medication-id }
      {
        resident-id: resident-id,
        medication-name: medication-name,
        dosage: dosage,
        frequency: frequency,
        route: route,
        prescriber: prescriber,
        start-date: start-date,
        end-date: end-date,
        special-instructions: special-instructions,
        active: true
      }
    )
    (var-set next-medication-id (+ medication-id u1))
    (ok medication-id)
  )
)

(define-public (discontinue-medication (medication-id uint))
  (let ((medication (unwrap! (map-get? medications { medication-id: medication-id }) ERR-MEDICATION-NOT-FOUND)))
    (asserts! (is-authorized-user tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (get active medication) ERR-MEDICATION-NOT-FOUND)

    (map-set medications
      { medication-id: medication-id }
      (merge medication { active: false })
    )
    (ok true)
  )
)

;; Administration record functions
(define-public (record-medication-administration
  (medication-id uint)
  (scheduled-time uint)
  (actual-time uint)
  (dosage-given (string-ascii 50))
  (notes (string-ascii 300))
  (status (string-ascii 20))
)
  (let
    (
      (admin-record-id (var-get next-admin-record-id))
      (medication (unwrap! (map-get? medications { medication-id: medication-id }) ERR-MEDICATION-NOT-FOUND))
    )
    (asserts! (is-authorized-staff tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (get active medication) ERR-MEDICATION-NOT-FOUND)
    (asserts! (> scheduled-time u0) ERR-INVALID-INPUT)
    (asserts! (> actual-time u0) ERR-INVALID-INPUT)

    (map-set administration-records
      { admin-record-id: admin-record-id }
      {
        medication-id: medication-id,
        resident-id: (get resident-id medication),
        administered-by: tx-sender,
        scheduled-time: scheduled-time,
        actual-time: actual-time,
        dosage-given: dosage-given,
        notes: notes,
        status: status
      }
    )
    (var-set next-admin-record-id (+ admin-record-id u1))
    (ok admin-record-id)
  )
)

;; Read-only functions
(define-read-only (get-resident (resident-id uint))
  (map-get? residents { resident-id: resident-id })
)

(define-read-only (get-care-plan (care-plan-id uint))
  (map-get? care-plans { care-plan-id: care-plan-id })
)

(define-read-only (get-medication (medication-id uint))
  (map-get? medications { medication-id: medication-id })
)

(define-read-only (get-administration-record (admin-record-id uint))
  (map-get? administration-records { admin-record-id: admin-record-id })
)

(define-read-only (get-next-resident-id)
  (var-get next-resident-id)
)

(define-read-only (get-next-care-plan-id)
  (var-get next-care-plan-id)
)

(define-read-only (get-next-medication-id)
  (var-get next-medication-id)
)

(define-read-only (get-next-admin-record-id)
  (var-get next-admin-record-id)
)
