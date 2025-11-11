(define-non-fungible-token gym-membership uint)

(define-data-var last-token-id uint u0)
(define-data-var contract-owner principal tx-sender)

(define-map membership-data uint {
    owner: principal,
    expiry-height: uint,
    membership-type: (string-ascii 20),
    is-active: bool
})

(define-map membership-prices (string-ascii 20) uint)

(define-constant err-owner-only (err u100))
(define-constant err-not-token-owner (err u101))
(define-constant err-membership-expired (err u102))
(define-constant err-membership-not-found (err u103))
(define-constant err-invalid-membership-type (err u104))
(define-constant err-insufficient-payment (err u105))

(define-read-only (get-last-token-id)
    (ok (var-get last-token-id))
)

(define-read-only (get-token-uri (token-id uint))
    (ok (some "https://gym-nft-metadata.com/{id}"))
)

(define-read-only (get-owner (token-id uint))
    (ok (nft-get-owner? gym-membership token-id))
)

(define-read-only (get-membership-data (token-id uint))
    (map-get? membership-data token-id)
)

(define-read-only (is-membership-active (token-id uint))
    (match (map-get? membership-data token-id)
        membership-info (and 
            (get is-active membership-info)
            (> (get expiry-height membership-info) stacks-block-height)
        )
        false
    )
)

(define-read-only (get-membership-expiry (token-id uint))
    (match (map-get? membership-data token-id)
        membership-info (ok (get expiry-height membership-info))
        err-membership-not-found
    )
)

(define-read-only (get-membership-type (token-id uint))
    (match (map-get? membership-data token-id)
        membership-info (ok (get membership-type membership-info))
        err-membership-not-found
    )
)

(define-read-only (get-membership-price (membership-type (string-ascii 20)))
    (map-get? membership-prices membership-type)
)

(define-public (transfer (token-id uint) (sender principal) (recipient principal))
    (begin
        (asserts! (is-eq tx-sender sender) err-not-token-owner)
        (asserts! (is-membership-active token-id) err-membership-expired)
        (map-set membership-data token-id
            (merge (unwrap! (map-get? membership-data token-id) err-membership-not-found)
                {owner: recipient}
            )
        )
        (nft-transfer? gym-membership token-id sender recipient)
    )
)

(define-public (mint-membership (recipient principal) (membership-type (string-ascii 20)) (duration-blocks uint))
    (let 
        (
            (token-id (+ (var-get last-token-id) u1))
            (expiry-height (+ stacks-block-height duration-blocks))
            (price (unwrap! (map-get? membership-prices membership-type) err-invalid-membership-type))
        )
        (asserts! (is-eq tx-sender (var-get contract-owner)) err-owner-only)
        (try! (nft-mint? gym-membership token-id recipient))
        (map-set membership-data token-id {
            owner: recipient,
            expiry-height: expiry-height,
            membership-type: membership-type,
            is-active: true
        })
        (var-set last-token-id token-id)
        (ok token-id)
    )
)

(define-public (purchase-membership (membership-type (string-ascii 20)) (duration-blocks uint))
    (let 
        (
            (token-id (+ (var-get last-token-id) u1))
            (expiry-height (+ stacks-block-height duration-blocks))
            (price (unwrap! (map-get? membership-prices membership-type) err-invalid-membership-type))
        )
        (try! (stx-transfer? price tx-sender (var-get contract-owner)))
        (try! (nft-mint? gym-membership token-id tx-sender))
        (map-set membership-data token-id {
            owner: tx-sender,
            expiry-height: expiry-height,
            membership-type: membership-type,
            is-active: true
        })
        (var-set last-token-id token-id)
        (ok token-id)
    )
)

(define-public (extend-membership (token-id uint) (additional-blocks uint))
    (let 
        (
            (membership-info (unwrap! (map-get? membership-data token-id) err-membership-not-found))
            (membership-type (get membership-type membership-info))
            (extension-price (/ (unwrap! (map-get? membership-prices membership-type) err-invalid-membership-type) u2))
        )
        (asserts! (is-eq tx-sender (get owner membership-info)) err-not-token-owner)
        (try! (stx-transfer? extension-price tx-sender (var-get contract-owner)))
        (map-set membership-data token-id
            (merge membership-info
                {expiry-height: (+ (get expiry-height membership-info) additional-blocks)}
            )
        )
        (ok true)
    )
)

(define-public (revoke-membership (token-id uint))
    (let 
        (
            (membership-info (unwrap! (map-get? membership-data token-id) err-membership-not-found))
        )
        (asserts! (is-eq tx-sender (var-get contract-owner)) err-owner-only)
        (map-set membership-data token-id
            (merge membership-info {is-active: false})
        )
        (ok true)
    )
)

(define-public (set-membership-price (membership-type (string-ascii 20)) (price uint))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) err-owner-only)
        (map-set membership-prices membership-type price)
        (ok true)
    )
)

(define-public (set-contract-owner (new-owner principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) err-owner-only)
        (var-set contract-owner new-owner)
        (ok true)
    )
)

(define-public (check-gym-access (token-id uint))
    (let 
        (
            (membership-info (unwrap! (map-get? membership-data token-id) err-membership-not-found))
        )
        (asserts! (is-eq tx-sender (get owner membership-info)) err-not-token-owner)
        (asserts! (is-membership-active token-id) err-membership-expired)
        (ok {
            access-granted: true,
            membership-type: (get membership-type membership-info),
            expiry-height: (get expiry-height membership-info),
            blocks-remaining: (- (get expiry-height membership-info) stacks-block-height)
        })
    )
)

(map-set membership-prices "basic" u1000000)
(map-set membership-prices "premium" u2000000)
(map-set membership-prices "vip" u5000000)


(define-map loyalty-points uint {
    total-points: uint,
    last-visit-height: uint,
    current-streak: uint,
    max-streak: uint,
    total-visits: uint
})

(define-map redemption-rates (string-ascii 20) uint)

(define-constant err-insufficient-points (err u106))
(define-constant err-invalid-redemption (err u107))
(define-constant err-visit-too-recent (err u108))

(define-read-only (get-member-points (token-id uint))
    (default-to 
        {total-points: u0, last-visit-height: u0, current-streak: u0, max-streak: u0, total-visits: u0}
        (map-get? loyalty-points token-id)
    )
)

(define-read-only (get-redemption-cost (reward-type (string-ascii 20)))
    (map-get? redemption-rates reward-type)
)

(define-public (gym-check-in (token-id uint))
    (let 
        (
            (membership-info (unwrap! (map-get? membership-data token-id) err-membership-not-found))
            (current-points (get-member-points token-id))
            (blocks-since-visit (- stacks-block-height (get last-visit-height current-points)))
            (base-points u10)
            (streak-bonus (if (and (> blocks-since-visit u0) (<= blocks-since-visit u1440)) 
                              (+ u5 (/ (get current-streak current-points) u5)) u0))
            (new-streak (if (<= blocks-since-visit u1440) 
                           (+ (get current-streak current-points) u1) u1))
            (milestone-bonus (if (is-eq (mod (+ (get total-visits current-points) u1) u10) u0) u25 u0))
            (total-earned (+ base-points streak-bonus milestone-bonus))
        )
        (asserts! (is-eq tx-sender (get owner membership-info)) err-not-token-owner)
        (asserts! (is-membership-active token-id) err-membership-expired)
        (asserts! (> blocks-since-visit u10) err-visit-too-recent)
        (map-set loyalty-points token-id {
            total-points: (+ (get total-points current-points) total-earned),
            last-visit-height: stacks-block-height,
            current-streak: new-streak,
            max-streak: (if (> new-streak (get max-streak current-points)) new-streak (get max-streak current-points)),
            total-visits: (+ (get total-visits current-points) u1)
        })
        (ok {points-earned: total-earned, new-total: (+ (get total-points current-points) total-earned)})
    )
)

(define-public (redeem-points (token-id uint) (reward-type (string-ascii 20)))
    (let 
        (
            (membership-info (unwrap! (map-get? membership-data token-id) err-membership-not-found))
            (current-points (get-member-points token-id))
            (cost (unwrap! (map-get? redemption-rates reward-type) err-invalid-redemption))
            (new-expiry (+ (get expiry-height membership-info) 
                          (if (is-eq reward-type "extend-week") u1008
                              (if (is-eq reward-type "extend-month") u4320 u0))))
        )
        (asserts! (is-eq tx-sender (get owner membership-info)) err-not-token-owner)
        (asserts! (>= (get total-points current-points) cost) err-insufficient-points)
        (map-set loyalty-points token-id
            (merge current-points {total-points: (- (get total-points current-points) cost)})
        )
        (if (> new-expiry (get expiry-height membership-info))
            (map-set membership-data token-id (merge membership-info {expiry-height: new-expiry}))
            true
        )
        (ok true)
    )
)

(define-public (set-redemption-rate (reward-type (string-ascii 20)) (points-cost uint))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) err-owner-only)
        (map-set redemption-rates reward-type points-cost)
        (ok true)
    )
)

(map-set redemption-rates "extend-week" u100)
(map-set redemption-rates "extend-month" u350)
(map-set redemption-rates "guest-pass" u150)


(define-map sponsorship-pools uint {
    name: (string-ascii 30),
    balance: uint,
    approvers: (list 5 principal),
    approval-threshold: uint,
    total-distributed: uint,
    is-active: bool
})

(define-map pending-distributions uint {
    pool-id: uint,
    recipient: principal,
    membership-type: (string-ascii 20),
    duration-blocks: uint,
    approvals: (list 5 principal),
    approval-count: uint,
    executed: bool
})

(define-data-var last-pool-id uint u0)
(define-data-var last-distribution-id uint u0)

(define-constant err-unauthorized-approver (err u109))
(define-constant err-pool-not-found (err u110))
(define-constant err-already-approved (err u111))
(define-constant err-insufficient-pool-balance (err u112))
(define-constant err-threshold-not-met (err u113))

(define-read-only (get-pool-info (pool-id uint))
    (map-get? sponsorship-pools pool-id)
)

(define-read-only (get-distribution-status (distribution-id uint))
    (map-get? pending-distributions distribution-id)
)

(define-public (create-sponsorship-pool (name (string-ascii 30)) (approvers (list 5 principal)) (threshold uint))
    (let ((pool-id (+ (var-get last-pool-id) u1)))
        (asserts! (is-eq tx-sender (var-get contract-owner)) err-owner-only)
        (map-set sponsorship-pools pool-id {
            name: name,
            balance: u0,
            approvers: approvers,
            approval-threshold: threshold,
            total-distributed: u0,
            is-active: true
        })
        (var-set last-pool-id pool-id)
        (ok pool-id)
    )
)

(define-public (fund-pool (pool-id uint) (amount uint))
    (let ((pool (unwrap! (map-get? sponsorship-pools pool-id) err-pool-not-found)))
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (map-set sponsorship-pools pool-id (merge pool {balance: (+ (get balance pool) amount)}))
        (ok true)
    )
)

(define-public (propose-distribution (pool-id uint) (recipient principal) (membership-type (string-ascii 20)) (duration-blocks uint))
    (let (
        (pool (unwrap! (map-get? sponsorship-pools pool-id) err-pool-not-found))
        (distribution-id (+ (var-get last-distribution-id) u1))
    )
        (asserts! (is-some (index-of? (get approvers pool) tx-sender)) err-unauthorized-approver)
        (map-set pending-distributions distribution-id {
            pool-id: pool-id,
            recipient: recipient,
            membership-type: membership-type,
            duration-blocks: duration-blocks,
            approvals: (list tx-sender),
            approval-count: u1,
            executed: false
        })
        (var-set last-distribution-id distribution-id)
        (ok distribution-id)
    )
)

(define-public (approve-distribution (distribution-id uint))
    (let (
        (dist (unwrap! (map-get? pending-distributions distribution-id) err-membership-not-found))
        (pool (unwrap! (map-get? sponsorship-pools (get pool-id dist)) err-pool-not-found))
    )
        (asserts! (is-some (index-of? (get approvers pool) tx-sender)) err-unauthorized-approver)
        (asserts! (is-none (index-of? (get approvals dist) tx-sender)) err-already-approved)
        (map-set pending-distributions distribution-id (merge dist {
            approvals: (unwrap-panic (as-max-len? (append (get approvals dist) tx-sender) u5)),
            approval-count: (+ (get approval-count dist) u1)
        }))
        (ok true)
    )
)

(define-public (execute-distribution (distribution-id uint))
    (let (
        (dist (unwrap! (map-get? pending-distributions distribution-id) err-membership-not-found))
        (pool (unwrap! (map-get? sponsorship-pools (get pool-id dist)) err-pool-not-found))
        (price (unwrap! (map-get? membership-prices (get membership-type dist)) err-invalid-membership-type))
        (token-id (+ (var-get last-token-id) u1))
        (expiry-height (+ stacks-block-height (get duration-blocks dist)))
    )
        (asserts! (>= (get approval-count dist) (get approval-threshold pool)) err-threshold-not-met)
        (asserts! (>= (get balance pool) price) err-insufficient-pool-balance)
        (asserts! (not (get executed dist)) err-membership-not-found)
        (try! (as-contract (nft-mint? gym-membership token-id (get recipient dist))))
        (map-set membership-data token-id {
            owner: (get recipient dist),
            expiry-height: expiry-height,
            membership-type: (get membership-type dist),
            is-active: true
        })
        (map-set sponsorship-pools (get pool-id dist) (merge pool {
            balance: (- (get balance pool) price),
            total-distributed: (+ (get total-distributed pool) u1)
        }))
        (map-set pending-distributions distribution-id (merge dist {executed: true}))
        (var-set last-token-id token-id)
        (ok token-id)
    )
)

(define-map referral-stats uint {
    total-referrals: uint,
    total-earned: uint,
    active-referrals: uint
})

(define-map referral-history {referrer: uint, referee: uint} {
    purchase-height: uint,
    reward-amount: uint,
    membership-type: (string-ascii 20)
})

(define-constant referral-reward-percentage u10)
(define-constant err-self-referral (err u114))
(define-constant err-invalid-referrer (err u115))

(define-read-only (get-referral-stats (token-id uint))
    (default-to 
        {total-referrals: u0, total-earned: u0, active-referrals: u0}
        (map-get? referral-stats token-id)
    )
)

(define-read-only (get-referral-history (referrer-id uint) (referee-id uint))
    (map-get? referral-history {referrer: referrer-id, referee: referee-id})
)

(define-public (purchase-with-referral (membership-type (string-ascii 20)) (duration-blocks uint) (referrer-token-id uint))
    (let 
        (
            (token-id (+ (var-get last-token-id) u1))
            (expiry-height (+ stacks-block-height duration-blocks))
            (price (unwrap! (map-get? membership-prices membership-type) err-invalid-membership-type))
            (referrer-info (unwrap! (map-get? membership-data referrer-token-id) err-invalid-referrer))
            (referrer-owner (get owner referrer-info))
            (reward-amount (/ (* price referral-reward-percentage) u100))
            (gym-payment (- price reward-amount))
            (current-stats (get-referral-stats referrer-token-id))
        )
        (asserts! (is-membership-active referrer-token-id) err-invalid-referrer)
        (asserts! (not (is-eq tx-sender referrer-owner)) err-self-referral)
        (try! (stx-transfer? gym-payment tx-sender (var-get contract-owner)))
        (try! (stx-transfer? reward-amount tx-sender referrer-owner))
        (try! (nft-mint? gym-membership token-id tx-sender))
        (map-set membership-data token-id {
            owner: tx-sender,
            expiry-height: expiry-height,
            membership-type: membership-type,
            is-active: true
        })
        (map-set referral-stats referrer-token-id {
            total-referrals: (+ (get total-referrals current-stats) u1),
            total-earned: (+ (get total-earned current-stats) reward-amount),
            active-referrals: (+ (get active-referrals current-stats) u1)
        })
        (map-set referral-history {referrer: referrer-token-id, referee: token-id} {
            purchase-height: stacks-block-height,
            reward-amount: reward-amount,
            membership-type: membership-type
        })
        (var-set last-token-id token-id)
        (ok {new-token-id: token-id, referrer-rewarded: reward-amount})
    )
)