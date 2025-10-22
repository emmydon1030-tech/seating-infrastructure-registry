;; Public Space Rewards Contract
;; Token incentives for bench donors, maintenance volunteers, and accessibility advocates

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u400))
(define-constant err-not-found (err u401))
(define-constant err-insufficient-balance (err u402))
(define-constant err-already-claimed (err u403))
(define-constant err-invalid-amount (err u404))

;; Reward amounts
(define-constant reward-bench-donation u1000)
(define-constant reward-maintenance-report u50)
(define-constant reward-accessibility-report u75)
(define-constant reward-volunteer-work u200)
(define-constant reward-verified-report u100)

;; Activity types
(define-constant activity-donation u1)
(define-constant activity-maintenance u2)
(define-constant activity-accessibility u3)
(define-constant activity-volunteer u4)
(define-constant activity-verification u5)

;; Data Variables
(define-data-var total-rewards-distributed uint u0)
(define-data-var reward-pool-balance uint u1000000)
(define-data-var activity-id-nonce uint u0)

;; Data Maps
(define-map user-balances
  { user: principal }
  { balance: uint, total-earned: uint, last-claim-date: uint }
)

(define-map reward-activities
  { activity-id: uint }
  {
    user: principal,
    activity-type: uint,
    reward-amount: uint,
    bench-id: (optional uint),
    description: (string-ascii 150),
    activity-date: uint,
    claimed: bool,
    verified: bool
  }
)

(define-map user-activities
  { user: principal, index: uint }
  { activity-id: uint }
)

(define-map user-activity-count
  { user: principal }
  { count: uint }
)

(define-map leaderboard-scores
  { user: principal }
  {
    donation-count: uint,
    maintenance-count: uint,
    accessibility-count: uint,
    volunteer-count: uint,
    total-score: uint
  }
)

(define-map donation-records
  { donation-id: uint }
  {
    donor: principal,
    bench-id: uint,
    amount-contributed: uint,
    donation-date: uint,
    reward-claimed: bool
  }
)

(define-map donation-id-nonce
  { counter: uint }
  { value: uint }
)

;; Read-only functions
(define-read-only (get-user-balance (user principal))
  (ok (default-to { balance: u0, total-earned: u0, last-claim-date: u0 } 
    (map-get? user-balances { user: user })))
)

(define-read-only (get-activity (activity-id uint))
  (ok (map-get? reward-activities { activity-id: activity-id }))
)

(define-read-only (get-user-activity-count (user principal))
  (default-to { count: u0 } (map-get? user-activity-count { user: user }))
)

(define-read-only (get-user-activity-at-index (user principal) (index uint))
  (map-get? user-activities { user: user, index: index })
)

(define-read-only (get-leaderboard-score (user principal))
  (ok (default-to 
    { donation-count: u0, maintenance-count: u0, accessibility-count: u0, volunteer-count: u0, total-score: u0 }
    (map-get? leaderboard-scores { user: user })))
)

(define-read-only (get-total-rewards-distributed)
  (ok (var-get total-rewards-distributed))
)

(define-read-only (get-reward-pool-balance)
  (ok (var-get reward-pool-balance))
)

;; Public functions
(define-public (record-donation (bench-id uint) (amount-contributed uint))
  (let
    (
      (new-activity-id (+ (var-get activity-id-nonce) u1))
      (user-count (get count (get-user-activity-count tx-sender)))
      (user-balance-result (get-user-balance tx-sender))
      (user-data (unwrap! user-balance-result err-not-found))
      (leaderboard-result (get-leaderboard-score tx-sender))
      (leaderboard (unwrap! leaderboard-result err-not-found))
    )
    (asserts! (> amount-contributed u0) err-invalid-amount)
    
    (map-set reward-activities
      { activity-id: new-activity-id }
      {
        user: tx-sender,
        activity-type: activity-donation,
        reward-amount: reward-bench-donation,
        bench-id: (some bench-id),
        description: "Bench donation contribution",
        activity-date: burn-block-height,
        claimed: false,
        verified: true
      }
    )
    
    (map-set user-activities
      { user: tx-sender, index: user-count }
      { activity-id: new-activity-id }
    )
    
    (map-set user-activity-count
      { user: tx-sender }
      { count: (+ user-count u1) }
    )
    
    (map-set leaderboard-scores
      { user: tx-sender }
      (merge leaderboard {
        donation-count: (+ (get donation-count leaderboard) u1),
        total-score: (+ (get total-score leaderboard) reward-bench-donation)
      })
    )
    
    (var-set activity-id-nonce new-activity-id)
    (ok new-activity-id)
  )
)

(define-public (record-maintenance-activity (bench-id uint) (description (string-ascii 150)))
  (let
    (
      (new-activity-id (+ (var-get activity-id-nonce) u1))
      (user-count (get count (get-user-activity-count tx-sender)))
      (leaderboard-result (get-leaderboard-score tx-sender))
      (leaderboard (unwrap! leaderboard-result err-not-found))
    )
    (map-set reward-activities
      { activity-id: new-activity-id }
      {
        user: tx-sender,
        activity-type: activity-maintenance,
        reward-amount: reward-maintenance-report,
        bench-id: (some bench-id),
        description: description,
        activity-date: burn-block-height,
        claimed: false,
        verified: false
      }
    )
    
    (map-set user-activities
      { user: tx-sender, index: user-count }
      { activity-id: new-activity-id }
    )
    
    (map-set user-activity-count
      { user: tx-sender }
      { count: (+ user-count u1) }
    )
    
    (map-set leaderboard-scores
      { user: tx-sender }
      (merge leaderboard {
        maintenance-count: (+ (get maintenance-count leaderboard) u1),
        total-score: (+ (get total-score leaderboard) reward-maintenance-report)
      })
    )
    
    (var-set activity-id-nonce new-activity-id)
    (ok new-activity-id)
  )
)

(define-public (record-accessibility-activity (bench-id uint) (description (string-ascii 150)))
  (let
    (
      (new-activity-id (+ (var-get activity-id-nonce) u1))
      (user-count (get count (get-user-activity-count tx-sender)))
      (leaderboard-result (get-leaderboard-score tx-sender))
      (leaderboard (unwrap! leaderboard-result err-not-found))
    )
    (map-set reward-activities
      { activity-id: new-activity-id }
      {
        user: tx-sender,
        activity-type: activity-accessibility,
        reward-amount: reward-accessibility-report,
        bench-id: (some bench-id),
        description: description,
        activity-date: burn-block-height,
        claimed: false,
        verified: false
      }
    )
    
    (map-set user-activities
      { user: tx-sender, index: user-count }
      { activity-id: new-activity-id }
    )
    
    (map-set user-activity-count
      { user: tx-sender }
      { count: (+ user-count u1) }
    )
    
    (map-set leaderboard-scores
      { user: tx-sender }
      (merge leaderboard {
        accessibility-count: (+ (get accessibility-count leaderboard) u1),
        total-score: (+ (get total-score leaderboard) reward-accessibility-report)
      })
    )
    
    (var-set activity-id-nonce new-activity-id)
    (ok new-activity-id)
  )
)

(define-public (claim-reward (activity-id uint))
  (let
    (
      (activity (unwrap! (map-get? reward-activities { activity-id: activity-id }) err-not-found))
      (user-balance-result (get-user-balance (get user activity)))
      (user-data (unwrap! user-balance-result err-not-found))
    )
    (asserts! (is-eq (get user activity) tx-sender) err-owner-only)
    (asserts! (not (get claimed activity)) err-already-claimed)
    (asserts! (get verified activity) err-not-found)
    (asserts! (>= (var-get reward-pool-balance) (get reward-amount activity)) err-insufficient-balance)
    
    (map-set reward-activities
      { activity-id: activity-id }
      (merge activity { claimed: true })
    )
    
    (map-set user-balances
      { user: tx-sender }
      {
        balance: (+ (get balance user-data) (get reward-amount activity)),
        total-earned: (+ (get total-earned user-data) (get reward-amount activity)),
        last-claim-date: burn-block-height
      }
    )
    
    (var-set reward-pool-balance (- (var-get reward-pool-balance) (get reward-amount activity)))
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) (get reward-amount activity)))
    
    (ok true)
  )
)

(define-public (verify-activity (activity-id uint))
  (let
    (
      (activity (unwrap! (map-get? reward-activities { activity-id: activity-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set reward-activities
      { activity-id: activity-id }
      (merge activity { verified: true })
    )
    (ok true)
  )
)

(define-public (fund-reward-pool (amount uint))
  (begin
    (asserts! (> amount u0) err-invalid-amount)
    (var-set reward-pool-balance (+ (var-get reward-pool-balance) amount))
    (ok true)
  )
)

(define-public (withdraw-balance (amount uint))
  (let
    (
      (user-balance-result (get-user-balance tx-sender))
      (user-data (unwrap! user-balance-result err-not-found))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= (get balance user-data) amount) err-insufficient-balance)
    
    (map-set user-balances
      { user: tx-sender }
      (merge user-data { balance: (- (get balance user-data) amount) })
    )
    (ok true)
  )
)

;; title: public-space-rewards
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

