;; title: energy_audit_certification_registry
;; version: 1.0.0
;; summary: Smart contract for Energy Audit Certification Registry

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-ALREADY-EXISTS u409)
(define-constant ERR-INVALID-AUDIT u400)

(define-data-var next-audit-id uint u1)
(define-data-var contract-owner principal tx-sender)

(define-map audits
  { audit-id: uint }
  {
    property-address: (string-ascii 100),
    auditor-principal: principal,
    certification-level: (string-ascii 20),
    audit-date: uint,
    expiry-date: uint,
    energy-score: uint,
    status: (string-ascii 15)
  }
)

(define-map auditor-registry
  { auditor: principal }
  {
    name: (string-ascii 50),
    license-number: (string-ascii 30),
    certified: bool,
    active: bool
  }
)

(define-map property-audits
  { property-address: (string-ascii 100) }
  { latest-audit-id: uint }
)

(define-public (register-auditor (name (string-ascii 50)) (license-number (string-ascii 30)))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-UNAUTHORIZED))
    (asserts! (is-none (map-get? auditor-registry { auditor: tx-sender })) (err ERR-ALREADY-EXISTS))
    (ok (map-set auditor-registry
      { auditor: tx-sender }
      {
        name: name,
        license-number: license-number,
        certified: true,
        active: true
      }
    ))
  )
)

(define-public (submit-audit (property-address (string-ascii 100)) (certification-level (string-ascii 20)) (energy-score uint) (validity-years uint))
  (let
    (
      (audit-id (var-get next-audit-id))
      (auditor-info (map-get? auditor-registry { auditor: tx-sender }))
    )
    (asserts! (is-some auditor-info) (err ERR-UNAUTHORIZED))
    (asserts! (<= energy-score u100) (err ERR-INVALID-AUDIT))
    (asserts! (> validity-years u0) (err ERR-INVALID-AUDIT))
    (map-set audits
      { audit-id: audit-id }
      {
        property-address: property-address,
        auditor-principal: tx-sender,
        certification-level: certification-level,
        audit-date: burn-block-height,
        expiry-date: (+ burn-block-height (* validity-years u52560)),
        energy-score: energy-score,
        status: "active"
      }
    )
    (map-set property-audits
      { property-address: property-address }
      { latest-audit-id: audit-id }
    )
    (var-set next-audit-id (+ audit-id u1))
    (ok audit-id)
  )
)

(define-public (revoke-certification (audit-id uint))
  (let
    (
      (audit (map-get? audits { audit-id: audit-id }))
    )
    (asserts! (is-some audit) (err ERR-NOT-FOUND))
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-UNAUTHORIZED))
    (ok (map-set audits
      { audit-id: audit-id }
      (merge (unwrap-panic audit) { status: "revoked" })
    ))
  )
)

(define-read-only (get-audit (audit-id uint))
  (ok (map-get? audits { audit-id: audit-id }))
)

(define-read-only (get-property-latest-audit (property-address (string-ascii 100)))
  (let
    (
      (property-info (map-get? property-audits { property-address: property-address }))
    )
    (match property-info
      info (ok (map-get? audits { audit-id: (get latest-audit-id info) }))
      (err ERR-NOT-FOUND)
    )
  )
)

(define-read-only (is-auditor-certified (auditor principal))
  (let
    (
      (auditor-info (map-get? auditor-registry { auditor: auditor }))
    )
    (ok (match auditor-info
      info (and (get certified info) (get active info))
      false
    ))
  )
)
