;; Seating Infrastructure Registry Contract
;; Maps benches with accessibility features, shade coverage, and structural condition

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-data (err u103))

;; Data Variables
(define-data-var bench-id-nonce uint u0)

;; Data Maps
(define-map benches
  { bench-id: uint }
  {
    location-name: (string-ascii 100),
    latitude: int,
    longitude: int,
    has-armrests: bool,
    has-back-support: bool,
    seat-height-cm: uint,
    shade-coverage-percent: uint,
    material-type: (string-ascii 50),
    structural-condition: uint,
    installation-date: uint,
    expected-lifespan-years: uint,
    owner: principal,
    active: bool
  }
)

(define-map bench-location-index
  { location-name: (string-ascii 100) }
  { bench-id: uint }
)

(define-map owner-benches
  { owner: principal, index: uint }
  { bench-id: uint }
)

(define-map owner-bench-count
  { owner: principal }
  { count: uint }
)

;; Read-only functions
(define-read-only (get-bench (bench-id uint))
  (ok (map-get? benches { bench-id: bench-id }))
)

(define-read-only (get-bench-by-location (location-name (string-ascii 100)))
  (match (map-get? bench-location-index { location-name: location-name })
    location-data (ok (map-get? benches { bench-id: (get bench-id location-data) }))
    (err err-not-found)
  )
)

(define-read-only (get-owner-bench-count (owner principal))
  (default-to { count: u0 } (map-get? owner-bench-count { owner: owner }))
)

(define-read-only (get-owner-bench-at-index (owner principal) (index uint))
  (map-get? owner-benches { owner: owner, index: index })
)

(define-read-only (get-current-bench-id)
  (ok (var-get bench-id-nonce))
)

(define-read-only (is-accessible (bench-id uint))
  (match (map-get? benches { bench-id: bench-id })
    bench-data (ok (and 
      (get has-armrests bench-data)
      (get has-back-support bench-data)
      (and (>= (get seat-height-cm bench-data) u45) (<= (get seat-height-cm bench-data) u50))
    ))
    (err err-not-found)
  )
)

;; Public functions
(define-public (register-bench
  (location-name (string-ascii 100))
  (latitude int)
  (longitude int)
  (has-armrests bool)
  (has-back-support bool)
  (seat-height-cm uint)
  (shade-coverage-percent uint)
  (material-type (string-ascii 50))
  (structural-condition uint)
  (installation-date uint)
  (expected-lifespan-years uint)
)
  (let
    (
      (new-bench-id (+ (var-get bench-id-nonce) u1))
      (owner-count (get count (get-owner-bench-count tx-sender)))
    )
    (asserts! (is-none (map-get? bench-location-index { location-name: location-name })) err-already-exists)
    (asserts! (<= shade-coverage-percent u100) err-invalid-data)
    (asserts! (<= structural-condition u100) err-invalid-data)
    (asserts! (> seat-height-cm u0) err-invalid-data)
    
    (map-set benches
      { bench-id: new-bench-id }
      {
        location-name: location-name,
        latitude: latitude,
        longitude: longitude,
        has-armrests: has-armrests,
        has-back-support: has-back-support,
        seat-height-cm: seat-height-cm,
        shade-coverage-percent: shade-coverage-percent,
        material-type: material-type,
        structural-condition: structural-condition,
        installation-date: installation-date,
        expected-lifespan-years: expected-lifespan-years,
        owner: tx-sender,
        active: true
      }
    )
    
    (map-set bench-location-index
      { location-name: location-name }
      { bench-id: new-bench-id }
    )
    
    (map-set owner-benches
      { owner: tx-sender, index: owner-count }
      { bench-id: new-bench-id }
    )
    
    (map-set owner-bench-count
      { owner: tx-sender }
      { count: (+ owner-count u1) }
    )
    
    (var-set bench-id-nonce new-bench-id)
    (ok new-bench-id)
  )
)

(define-public (update-structural-condition (bench-id uint) (new-condition uint))
  (let
    (
      (bench (unwrap! (map-get? benches { bench-id: bench-id }) err-not-found))
    )
    (asserts! (is-eq (get owner bench) tx-sender) err-owner-only)
    (asserts! (<= new-condition u100) err-invalid-data)
    
    (map-set benches
      { bench-id: bench-id }
      (merge bench { structural-condition: new-condition })
    )
    (ok true)
  )
)

(define-public (update-shade-coverage (bench-id uint) (new-coverage uint))
  (let
    (
      (bench (unwrap! (map-get? benches { bench-id: bench-id }) err-not-found))
    )
    (asserts! (is-eq (get owner bench) tx-sender) err-owner-only)
    (asserts! (<= new-coverage u100) err-invalid-data)
    
    (map-set benches
      { bench-id: bench-id }
      (merge bench { shade-coverage-percent: new-coverage })
    )
    (ok true)
  )
)

(define-public (deactivate-bench (bench-id uint))
  (let
    (
      (bench (unwrap! (map-get? benches { bench-id: bench-id }) err-not-found))
    )
    (asserts! (is-eq (get owner bench) tx-sender) err-owner-only)
    
    (map-set benches
      { bench-id: bench-id }
      (merge bench { active: false })
    )
    (ok true)
  )
)

(define-public (reactivate-bench (bench-id uint))
  (let
    (
      (bench (unwrap! (map-get? benches { bench-id: bench-id }) err-not-found))
    )
    (asserts! (is-eq (get owner bench) tx-sender) err-owner-only)
    
    (map-set benches
      { bench-id: bench-id }
      (merge bench { active: true })
    )
    (ok true)
  )
)

;; title: seating-infrastructure-registry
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

