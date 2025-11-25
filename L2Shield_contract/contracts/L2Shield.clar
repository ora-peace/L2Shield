;; title: L2Shield
;; version: 1.0.0
;; summary: Pooled protection for L2 users against rollup failures
;; description: This contract provides insurance coverage for L2 users against
;; rollup contract failures, sequencer exploits, and withdrawal processing vulnerabilities

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-claim-expired (err u105))
(define-constant err-claim-already-processed (err u106))
(define-constant err-not-covered (err u107))
(define-constant err-invalid-status (err u108))
(define-constant err-voting-period-active (err u109))
(define-constant err-already-voted (err u110))

;; Minimum coverage period in blocks (approximately 1 week)
(define-constant min-coverage-period u1008)
;; Claim voting period in blocks (approximately 3 days)
(define-constant claim-voting-period u432)
;; Minimum pool contribution
(define-constant min-contribution u1000000) ;; 1 STX

;; data vars
(define-data-var total-pool-balance uint u0)
(define-data-var total-claims-paid uint u0)
(define-data-var claim-nonce uint u0)
(define-data-var paused bool false)

;; data maps

;; Coverage policies for users
(define-map policies
    principal
    {
        coverage-amount: uint,
        premium-paid: uint,
        coverage-start: uint,
        coverage-end: uint,
        active: bool
    }
)

;; Pool contributors and their stakes
(define-map pool-contributors
    principal
    {
        amount: uint,
        join-height: uint,
        rewards-claimed: uint
    }
)

;; Claims submitted by users
(define-map claims
    uint ;; claim-id
    {
        claimant: principal,
        amount: uint,
        reason: (string-ascii 256),
        l2-identifier: (string-ascii 128),
        submission-height: uint,
        status: (string-ascii 20), ;; "pending", "approved", "rejected", "paid"
        votes-for: uint,
        votes-against: uint
    }
)

;; Track votes on claims
(define-map claim-votes
    {claim-id: uint, voter: principal}
    bool ;; true for approve, false for reject
)

;; Track covered L2 protocols
(define-map covered-l2s
    (string-ascii 128) ;; L2 identifier
    {
        active: bool,
        risk-level: uint, ;; 1-10, higher = more risky
        total-coverage: uint
    }
)

;; private functions

(define-private (calculate-premium (coverage-amount uint) (risk-level uint) (duration uint))
    (let
        (
            (base-rate u100) ;; 1% base rate
            (risk-multiplier risk-level)
            (duration-blocks duration)
        )
        ;; Premium = (coverage-amount * base-rate * risk-multiplier * duration) / 1000000
        (/ (* (* (* coverage-amount base-rate) risk-multiplier) duration-blocks) u100000000)
    )
)

;; read only functions

(define-read-only (get-pool-balance)
    (ok (var-get total-pool-balance))
)

(define-read-only (get-total-claims-paid)
    (ok (var-get total-claims-paid))
)

(define-read-only (get-policy (user principal))
    (ok (map-get? policies user))
)

(define-read-only (get-contributor-info (contributor principal))
    (ok (map-get? pool-contributors contributor))
)

(define-read-only (get-claim (claim-id uint))
    (ok (map-get? claims claim-id))
)

(define-read-only (get-l2-info (l2-id (string-ascii 128)))
    (ok (map-get? covered-l2s l2-id))
)

(define-read-only (is-paused)
    (ok (var-get paused))
)

(define-read-only (get-claim-vote (claim-id uint) (voter principal))
    (ok (map-get? claim-votes {claim-id: claim-id, voter: voter}))
)

;; public functions

;; Add an L2 protocol to coverage list (owner only)
(define-public (add-covered-l2 (l2-id (string-ascii 128)) (risk-level uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (and (>= risk-level u1) (<= risk-level u10)) err-invalid-amount)
        (asserts! (is-none (map-get? covered-l2s l2-id)) err-already-exists)
        (ok (map-set covered-l2s l2-id {
            active: true,
            risk-level: risk-level,
            total-coverage: u0
        }))
    )
)

;; Update L2 protocol status (owner only)
(define-public (update-l2-status (l2-id (string-ascii 128)) (active bool))
    (let
        (
            (l2-info (unwrap! (map-get? covered-l2s l2-id) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set covered-l2s l2-id (merge l2-info {active: active})))
    )
)

;; Contribute to the protection pool
(define-public (contribute-to-pool (amount uint))
    (let
        (
            (current-contributor (map-get? pool-contributors tx-sender))
        )
        (asserts! (not (var-get paused)) err-invalid-status)
        (asserts! (>= amount min-contribution) err-invalid-amount)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set total-pool-balance (+ (var-get total-pool-balance) amount))
        (match current-contributor
            contributor
            (map-set pool-contributors tx-sender {
                amount: (+ (get amount contributor) amount),
                join-height: (get join-height contributor),
                rewards-claimed: (get rewards-claimed contributor)
            })
            (map-set pool-contributors tx-sender {
                amount: amount,
                join-height: stacks-block-height,
                rewards-claimed: u0
            })
        )
        (ok true)
    )
)

;; Withdraw from the protection pool
(define-public (withdraw-from-pool (amount uint))
    (let
        (
            (contributor-info (unwrap! (map-get? pool-contributors tx-sender) err-not-found))
            (contributor-amount (get amount contributor-info))
        )
        (asserts! (>= contributor-amount amount) err-insufficient-funds)
        (asserts! (>= (var-get total-pool-balance) amount) err-insufficient-funds)
        (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
        (var-set total-pool-balance (- (var-get total-pool-balance) amount))
        (if (is-eq contributor-amount amount)
            (map-delete pool-contributors tx-sender)
            (map-set pool-contributors tx-sender (merge contributor-info {
                amount: (- contributor-amount amount)
            }))
        )
        (ok true)
    )
)

;; Purchase coverage policy
(define-public (purchase-coverage
    (coverage-amount uint)
    (l2-id (string-ascii 128))
    (duration-blocks uint))
    (let
        (
            (l2-info (unwrap! (map-get? covered-l2s l2-id) err-not-covered))
            (risk-level (get risk-level l2-info))
            (premium (calculate-premium coverage-amount risk-level duration-blocks))
            (existing-policy (map-get? policies tx-sender))
        )
        (asserts! (not (var-get paused)) err-invalid-status)
        (asserts! (get active l2-info) err-not-covered)
        (asserts! (>= duration-blocks min-coverage-period) err-invalid-amount)
        (asserts! (> coverage-amount u0) err-invalid-amount)
        (asserts! (is-none existing-policy) err-already-exists)

        ;; Transfer premium to contract
        (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
        (var-set total-pool-balance (+ (var-get total-pool-balance) premium))

        ;; Create policy
        (map-set policies tx-sender {
            coverage-amount: coverage-amount,
            premium-paid: premium,
            coverage-start: stacks-block-height,
            coverage-end: (+ stacks-block-height duration-blocks),
            active: true
        })

        ;; Update L2 total coverage
        (map-set covered-l2s l2-id (merge l2-info {
            total-coverage: (+ (get total-coverage l2-info) coverage-amount)
        }))

        (ok premium)
    )
)

;; Submit a claim
(define-public (submit-claim
    (amount uint)
    (reason (string-ascii 256))
    (l2-id (string-ascii 128)))
    (let
        (
            (policy (unwrap! (map-get? policies tx-sender) err-not-found))
            (l2-info (unwrap! (map-get? covered-l2s l2-id) err-not-covered))
            (new-claim-id (+ (var-get claim-nonce) u1))
        )
        (asserts! (not (var-get paused)) err-invalid-status)
        (asserts! (get active policy) err-invalid-status)
        (asserts! (<= stacks-block-height (get coverage-end policy)) err-claim-expired)
        (asserts! (>= stacks-block-height (get coverage-start policy)) err-invalid-status)
        (asserts! (<= amount (get coverage-amount policy)) err-invalid-amount)
        (asserts! (> amount u0) err-invalid-amount)

        ;; Create claim
        (map-set claims new-claim-id {
            claimant: tx-sender,
            amount: amount,
            reason: reason,
            l2-identifier: l2-id,
            submission-height: stacks-block-height,
            status: "pending",
            votes-for: u0,
            votes-against: u0
        })

        (var-set claim-nonce new-claim-id)
        (ok new-claim-id)
    )
)

;; Vote on a claim (pool contributors only)
(define-public (vote-on-claim (claim-id uint) (approve bool))
    (let
        (
            (claim (unwrap! (map-get? claims claim-id) err-not-found))
            (contributor (unwrap! (map-get? pool-contributors tx-sender) err-not-found))
            (voting-weight (get amount contributor))
            (existing-vote (map-get? claim-votes {claim-id: claim-id, voter: tx-sender}))
        )
        (asserts! (is-eq (get status claim) "pending") err-claim-already-processed)
        (asserts! (< (- stacks-block-height (get submission-height claim)) claim-voting-period)
                  err-claim-expired)
        (asserts! (is-none existing-vote) err-already-voted)

        ;; Record vote
        (map-set claim-votes {claim-id: claim-id, voter: tx-sender} approve)

        ;; Update vote counts
        (if approve
            (map-set claims claim-id (merge claim {
                votes-for: (+ (get votes-for claim) voting-weight)
            }))
            (map-set claims claim-id (merge claim {
                votes-against: (+ (get votes-against claim) voting-weight)
            }))
        )
        (ok true)
    )
)

;; Process claim after voting period (owner only)
(define-public (process-claim (claim-id uint))
    (let
        (
            (claim (unwrap! (map-get? claims claim-id) err-not-found))
            (voting-ended (>= (- stacks-block-height (get submission-height claim)) claim-voting-period))
            (votes-for (get votes-for claim))
            (votes-against (get votes-against claim))
            (approved (> votes-for votes-against))
            (claim-amount (get amount claim))
            (claimant (get claimant claim))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-eq (get status claim) "pending") err-claim-already-processed)
        (asserts! voting-ended err-voting-period-active)

        (if approved
            (begin
                ;; Approve and pay claim
                (asserts! (>= (var-get total-pool-balance) claim-amount) err-insufficient-funds)
                (try! (as-contract (stx-transfer? claim-amount tx-sender claimant)))
                (var-set total-pool-balance (- (var-get total-pool-balance) claim-amount))
                (var-set total-claims-paid (+ (var-get total-claims-paid) claim-amount))
                (map-set claims claim-id (merge claim {status: "paid"}))
                (ok "paid")
            )
            (begin
                ;; Reject claim
                (map-set claims claim-id (merge claim {status: "rejected"}))
                (ok "rejected")
            )
        )
    )
)

;; Emergency pause (owner only)
(define-public (toggle-pause)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set paused (not (var-get paused)))
        (ok (var-get paused))
    )
)
