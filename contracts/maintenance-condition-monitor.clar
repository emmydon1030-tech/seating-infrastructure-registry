;; Maintenance Condition Monitor Contract
;; Track damage reports, vandalism, weather wear, and prioritize repair schedules

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-resolved (err u202))
(define-constant err-invalid-priority (err u203))
(define-constant err-invalid-status (err u204))

;; Status codes
(define-constant status-reported u1)
(define-constant status-assigned u2)
(define-constant status-in-progress u3)
(define-constant status-completed u4)
(define-constant status-verified u5)

;; Issue type codes
(define-constant issue-type-damage u1)
(define-constant issue-type-vandalism u2)
(define-constant issue-type-weather-wear u3)
(define-constant issue-type-structural u4)
(define-constant issue-type-safety u5)

;; Data Variables
(define-data-var report-id-nonce uint u0)

;; Data Maps
(define-map maintenance-reports
  { report-id: uint }
  {
    bench-id: uint,
    reporter: principal,
    issue-type: uint,
    severity: uint,
    priority-score: uint,
    description: (string-ascii 200),
    report-date: uint,
    status: uint,
    assigned-to: (optional principal),
    estimated-cost: uint,
    completion-date: (optional uint),
    verified: bool
  }
)

(define-map bench-reports
  { bench-id: uint, index: uint }
  { report-id: uint }
)

(define-map bench-report-count
  { bench-id: uint }
  { count: uint }
)

(define-map reporter-stats
  { reporter: principal }
  {
    total-reports: uint,
    verified-reports: uint,
    reputation-score: uint
  }
)

(define-map maintenance-worker-assignments
  { worker: principal, index: uint }
  { report-id: uint }
)

(define-map worker-assignment-count
  { worker: principal }
  { count: uint }
)

;; Read-only functions
(define-read-only (get-report (report-id uint))
  (ok (map-get? maintenance-reports { report-id: report-id }))
)

(define-read-only (get-bench-report-count (bench-id uint))
  (default-to { count: u0 } (map-get? bench-report-count { bench-id: bench-id }))
)

(define-read-only (get-bench-report-at-index (bench-id uint) (index uint))
  (map-get? bench-reports { bench-id: bench-id, index: index })
)

(define-read-only (get-reporter-stats (reporter principal))
  (default-to 
    { total-reports: u0, verified-reports: u0, reputation-score: u0 }
    (map-get? reporter-stats { reporter: reporter })
  )
)

(define-read-only (get-worker-assignments (worker principal))
  (ok (default-to { count: u0 } (map-get? worker-assignment-count { worker: worker })))
)

(define-read-only (calculate-priority-score (severity uint) (issue-type uint))
  (ok (* severity (if (is-eq issue-type issue-type-safety) u3 u1)))
)

;; Public functions
(define-public (submit-report
  (bench-id uint)
  (issue-type uint)
  (severity uint)
  (description (string-ascii 200))
  (estimated-cost uint)
)
  (let
    (
      (new-report-id (+ (var-get report-id-nonce) u1))
      (priority-score (* severity (if (is-eq issue-type issue-type-safety) u3 u1)))
      (bench-count (get count (get-bench-report-count bench-id)))
      (reporter-data (get-reporter-stats tx-sender))
    )
    (asserts! (and (>= issue-type u1) (<= issue-type u5)) err-invalid-status)
    (asserts! (and (>= severity u1) (<= severity u10)) err-invalid-priority)
    
    (map-set maintenance-reports
      { report-id: new-report-id }
      {
        bench-id: bench-id,
        reporter: tx-sender,
        issue-type: issue-type,
        severity: severity,
        priority-score: priority-score,
        description: description,
        report-date: burn-block-height,
        status: status-reported,
        assigned-to: none,
        estimated-cost: estimated-cost,
        completion-date: none,
        verified: false
      }
    )
    
    (map-set bench-reports
      { bench-id: bench-id, index: bench-count }
      { report-id: new-report-id }
    )
    
    (map-set bench-report-count
      { bench-id: bench-id }
      { count: (+ bench-count u1) }
    )
    
    (map-set reporter-stats
      { reporter: tx-sender }
      {
        total-reports: (+ (get total-reports reporter-data) u1),
        verified-reports: (get verified-reports reporter-data),
        reputation-score: (get reputation-score reporter-data)
      }
    )
    
    (var-set report-id-nonce new-report-id)
    (ok new-report-id)
  )
)

(define-public (assign-worker (report-id uint) (worker principal))
  (let
    (
      (report (unwrap! (map-get? maintenance-reports { report-id: report-id }) err-not-found))
      (worker-count (default-to { count: u0 } (map-get? worker-assignment-count { worker: worker })))
    )
    (asserts! (is-eq (get status report) status-reported) err-invalid-status)
    
    (map-set maintenance-reports
      { report-id: report-id }
      (merge report { 
        status: status-assigned,
        assigned-to: (some worker)
      })
    )
    
    (map-set maintenance-worker-assignments
      { worker: worker, index: (get count worker-count) }
      { report-id: report-id }
    )
    
    (map-set worker-assignment-count
      { worker: worker }
      { count: (+ (get count worker-count) u1) }
    )
    
    (ok true)
  )
)

(define-public (update-status (report-id uint) (new-status uint))
  (let
    (
      (report (unwrap! (map-get? maintenance-reports { report-id: report-id }) err-not-found))
    )
    (asserts! 
      (or 
        (is-eq (get assigned-to report) (some tx-sender))
        (is-eq tx-sender contract-owner)
      )
      err-owner-only
    )
    (asserts! (and (>= new-status u1) (<= new-status u5)) err-invalid-status)
    
    (map-set maintenance-reports
      { report-id: report-id }
      (merge report { 
        status: new-status,
        completion-date: (if (is-eq new-status status-completed) (some burn-block-height) (get completion-date report))
      })
    )
    (ok true)
  )
)

(define-public (verify-completion (report-id uint))
  (let
    (
      (report (unwrap! (map-get? maintenance-reports { report-id: report-id }) err-not-found))
      (reporter-data (get-reporter-stats (get reporter report)))
    )
    (asserts! (is-eq (get status report) status-completed) err-invalid-status)
    (asserts! (not (get verified report)) err-already-resolved)
    
    (map-set maintenance-reports
      { report-id: report-id }
      (merge report { 
        verified: true,
        status: status-verified
      })
    )
    
    (map-set reporter-stats
      { reporter: (get reporter report) }
      {
        total-reports: (get total-reports reporter-data),
        verified-reports: (+ (get verified-reports reporter-data) u1),
        reputation-score: (+ (get reputation-score reporter-data) u10)
      }
    )
    
    (ok true)
  )
)

(define-public (update-priority (report-id uint) (new-priority uint))
  (let
    (
      (report (unwrap! (map-get? maintenance-reports { report-id: report-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-priority u100) err-invalid-priority)
    
    (map-set maintenance-reports
      { report-id: report-id }
      (merge report { priority-score: new-priority })
    )
    (ok true)
  )
)

;; title: maintenance-condition-monitor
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

