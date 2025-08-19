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
