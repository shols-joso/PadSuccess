;; title: PadSuccess
;; version: 1.0.0
;; summary: Launchpad Operator Reputation Tracking System
;; description: Tracks the success rate of token launchpad operators and issues
;;              corresponding reputation tokens for performance assessment.

;; traits
;;

;; token definitions
;; Reputation token - non-fungible token representing operator reputation tier
(define-non-fungible-token reputation-token uint)

;; Fungible token for reputation points that can be accumulated
(define-fungible-token reputation-points)

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-OPERATOR-NOT-FOUND (err u101))
(define-constant ERR-LAUNCH-NOT-FOUND (err u102))
(define-constant ERR-INVALID-STATUS (err u103))
(define-constant ERR-ALREADY-REGISTERED (err u104))
(define-constant ERR-INVALID-PARAMETERS (err u105))
(define-constant ERR-LAUNCH-ALREADY-EXISTS (err u106))

;; Reputation tier thresholds (based on success rate percentage * 100)
(define-constant TIER-BRONZE u5000)    ;; 50% success rate
(define-constant TIER-SILVER u7000)    ;; 70% success rate
(define-constant TIER-GOLD u8500)      ;; 85% success rate
(define-constant TIER-PLATINUM u9500)  ;; 95% success rate

;; Launch status constants
(define-constant STATUS-PENDING u0)
(define-constant STATUS-SUCCESSFUL u1)
(define-constant STATUS-FAILED u2)

;; data vars
(define-data-var next-token-id uint u1)
(define-data-var next-launch-id uint u1)
(define-data-var total-operators uint u0)

;; data maps
;; Operator profile data
(define-map operators
    principal
    {
        total-launches: uint,
        successful-launches: uint,
        failed-launches: uint,
        reputation-score: uint,
        reputation-token-id: uint,
        registered-at: uint,
        is-active: bool
    }
)

;; Individual launch records
(define-map launches
    uint
    {
        operator: principal,
        launch-name: (string-ascii 64),
        target-raise: uint,
        actual-raise: uint,
        status: uint,
        created-at: uint,
        completed-at: uint
    }
)

;; Track operator's launches
(define-map operator-launches
    { operator: principal, index: uint }
    uint
)

;; public functions

;; Register a new launchpad operator
(define-public (register-operator)
    (let
        (
            (caller tx-sender)
            (token-id (var-get next-token-id))
        )
        ;; Check if already registered
        (asserts! (is-none (map-get? operators caller)) ERR-ALREADY-REGISTERED)

        ;; Create operator profile
        (map-set operators caller {
            total-launches: u0,
            successful-launches: u0,
            failed-launches: u0,
            reputation-score: u0,
            reputation-token-id: token-id,
            registered-at: stacks-block-height,
            is-active: true
        })

        ;; Mint initial reputation token
        (try! (nft-mint? reputation-token token-id caller))

        ;; Update counters
        (var-set next-token-id (+ token-id u1))
        (var-set total-operators (+ (var-get total-operators) u1))

        (ok token-id)
    )
)

;; Record a new launch
(define-public (create-launch (launch-name (string-ascii 64)) (target-raise uint))
    (let
        (
            (caller tx-sender)
            (launch-id (var-get next-launch-id))
            (operator-data (unwrap! (map-get? operators caller) ERR-OPERATOR-NOT-FOUND))
        )
        ;; Validate parameters
        (asserts! (> target-raise u0) ERR-INVALID-PARAMETERS)
        (asserts! (> (len launch-name) u0) ERR-INVALID-PARAMETERS)
        (asserts! (get is-active operator-data) ERR-NOT-AUTHORIZED)

        ;; Create launch record
        (map-set launches launch-id {
            operator: caller,
            launch-name: launch-name,
            target-raise: target-raise,
            actual-raise: u0,
            status: STATUS-PENDING,
            created-at: stacks-block-height,
            completed-at: u0
        })

        ;; Track operator's launch
        (map-set operator-launches
            { operator: caller, index: (get total-launches operator-data) }
            launch-id
        )

        ;; Update operator's total launches
        (map-set operators caller
            (merge operator-data { total-launches: (+ (get total-launches operator-data) u1) })
        )

        ;; Increment launch counter
        (var-set next-launch-id (+ launch-id u1))

        (ok launch-id)
    )
)

;; Complete a launch with result
(define-public (complete-launch (launch-id uint) (actual-raise uint) (is-successful bool))
    (let
        (
            (caller tx-sender)
            (launch-data (unwrap! (map-get? launches launch-id) ERR-LAUNCH-NOT-FOUND))
            (operator-data (unwrap! (map-get? operators (get operator launch-data)) ERR-OPERATOR-NOT-FOUND))
        )
        ;; Verify caller is the operator
        (asserts! (is-eq caller (get operator launch-data)) ERR-NOT-AUTHORIZED)

        ;; Verify launch is pending
        (asserts! (is-eq (get status launch-data) STATUS-PENDING) ERR-INVALID-STATUS)

        ;; Update launch record
        (map-set launches launch-id
            (merge launch-data {
                actual-raise: actual-raise,
                status: (if is-successful STATUS-SUCCESSFUL STATUS-FAILED),
                completed-at: stacks-block-height
            })
        )

        ;; Update operator stats
        (if is-successful
            (let
                (
                    (new-successful (+ (get successful-launches operator-data) u1))
                    (new-total-completed (+ new-successful (get failed-launches operator-data)))
                    (new-score (calculate-reputation-score new-successful new-total-completed))
                    (points-to-mint (if (>= actual-raise (get target-raise launch-data)) u100 u50))
                )
                ;; Update operator data
                (map-set operators caller
                    (merge operator-data {
                        successful-launches: new-successful,
                        reputation-score: new-score
                    })
                )
                ;; Mint reputation points
                (try! (ft-mint? reputation-points points-to-mint caller))
            )
            ;; Failed launch
            (let
                (
                    (new-failed (+ (get failed-launches operator-data) u1))
                    (new-total-completed (+ (get successful-launches operator-data) new-failed))
                    (new-score (calculate-reputation-score (get successful-launches operator-data) new-total-completed))
                )
                (map-set operators caller
                    (merge operator-data {
                        failed-launches: new-failed,
                        reputation-score: new-score
                    })
                )
            )
        )

        (ok true)
    )
)

;; Deactivate operator (admin only)
(define-public (deactivate-operator (operator principal))
    (let
        (
            (operator-data (unwrap! (map-get? operators operator) ERR-OPERATOR-NOT-FOUND))
        )
        ;; Only contract owner can deactivate
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

        (map-set operators operator
            (merge operator-data { is-active: false })
        )

        (ok true)
    )
)

;; Reactivate operator (admin only)
(define-public (reactivate-operator (operator principal))
    (let
        (
            (operator-data (unwrap! (map-get? operators operator) ERR-OPERATOR-NOT-FOUND))
        )
        ;; Only contract owner can reactivate
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

        (map-set operators operator
            (merge operator-data { is-active: true })
        )

        (ok true)
    )
)

;; Transfer reputation points
(define-public (transfer-reputation-points (amount uint) (recipient principal))
    (ft-transfer? reputation-points amount tx-sender recipient)
)

;; read only functions

;; Get operator profile
(define-read-only (get-operator (operator principal))
    (map-get? operators operator)
)

;; Get launch details
(define-read-only (get-launch (launch-id uint))
    (map-get? launches launch-id)
)

;; Get operator's success rate (returns percentage * 100 for precision)
(define-read-only (get-success-rate (operator principal))
    (match (map-get? operators operator)
        operator-data
            (let
                (
                    (total-completed (+ (get successful-launches operator-data) (get failed-launches operator-data)))
                )
                (if (is-eq total-completed u0)
                    (ok u0)
                    (ok (/ (* (get successful-launches operator-data) u10000) total-completed))
                )
            )
        (err ERR-OPERATOR-NOT-FOUND)
    )
)

;; Get reputation tier based on score
(define-read-only (get-reputation-tier (operator principal))
    (match (map-get? operators operator)
        operator-data
            (let
                (
                    (score (get reputation-score operator-data))
                )
                (if (>= score TIER-PLATINUM)
                    (ok "Platinum")
                    (if (>= score TIER-GOLD)
                        (ok "Gold")
                        (if (>= score TIER-SILVER)
                            (ok "Silver")
                            (if (>= score TIER-BRONZE)
                                (ok "Bronze")
                                (ok "Unranked")
                            )
                        )
                    )
                )
            )
        (err ERR-OPERATOR-NOT-FOUND)
    )
)

;; Get total operators count
(define-read-only (get-total-operators)
    (var-get total-operators)
)

;; Get next launch ID
(define-read-only (get-next-launch-id)
    (var-get next-launch-id)
)

;; Get operator's launch by index
(define-read-only (get-operator-launch-id (operator principal) (index uint))
    (map-get? operator-launches { operator: operator, index: index })
)

;; Check if operator is registered
(define-read-only (is-operator-registered (operator principal))
    (is-some (map-get? operators operator))
)

;; Get reputation points balance
(define-read-only (get-reputation-points-balance (account principal))
    (ft-get-balance reputation-points account)
)

;; Get reputation token owner
(define-read-only (get-reputation-token-owner (token-id uint))
    (nft-get-owner? reputation-token token-id)
)

;; private functions

;; Calculate reputation score based on success rate
(define-private (calculate-reputation-score (successful uint) (total uint))
    (if (is-eq total u0)
        u0
        (/ (* successful u10000) total)
    )
)
