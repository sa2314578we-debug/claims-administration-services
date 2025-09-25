(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_INVALID_STATUS (err u102))
(define-constant ERR_CLAIM_EXISTS (err u103))

(define-data-var next-claim-id uint u1)
(define-data-var next-investigation-id uint u1)
(define-data-var next-settlement-id uint u1)

(define-map claims
    { claim-id: uint }
    {
        claimant: principal,
        policy-number: (string-ascii 50),
        incident-date: uint,
        claim-amount: uint,
        description: (string-ascii 500),
        status: (string-ascii 20),
        created-at: uint,
        processed-by: (optional principal)
    }
)

(define-map investigations
    { investigation-id: uint }
    {
        claim-id: uint,
        investigator: principal,
        findings: (string-ascii 1000),
        recommendation: (string-ascii 20),
        completed-at: (optional uint),
        created-at: uint
    }
)

(define-map settlements
    { settlement-id: uint }
    {
        claim-id: uint,
        approved-amount: uint,
        payment-method: (string-ascii 50),
        settlement-date: uint,
        processed-by: principal
    }
)

(define-map claim-investigations
    { claim-id: uint }
    { investigation-ids: (list 5 uint) }
)

(define-map claimant-claims
    { claimant: principal }
    { claim-ids: (list 10 uint) }
)

(define-public (submit-claim (claimant principal) (policy-number (string-ascii 50)) (incident-date uint) (amount uint) (description (string-ascii 500)))
    (let
        (
            (claim-id (var-get next-claim-id))
        )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (map-set claims
            { claim-id: claim-id }
            {
                claimant: claimant,
                policy-number: policy-number,
                incident-date: incident-date,
                claim-amount: amount,
                description: description,
                status: "submitted",
                created-at: stacks-block-height,
                processed-by: none
            }
        )
        (map-set claimant-claims
            { claimant: claimant }
            {
                claim-ids: (unwrap-panic (as-max-len?
                    (append (default-to (list) (get claim-ids (map-get? claimant-claims { claimant: claimant }))) claim-id)
                    u10))
            }
        )
        (var-set next-claim-id (+ claim-id u1))
        (ok claim-id)
    )
)

(define-public (assign-investigation (claim-id uint) (investigator principal))
    (let
        (
            (investigation-id (var-get next-investigation-id))
            (claim (unwrap! (map-get? claims { claim-id: claim-id }) ERR_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (map-set investigations
            { investigation-id: investigation-id }
            {
                claim-id: claim-id,
                investigator: investigator,
                findings: "",
                recommendation: "pending",
                completed-at: none,
                created-at: stacks-block-height
            }
        )
        (map-set claim-investigations
            { claim-id: claim-id }
            {
                investigation-ids: (unwrap-panic (as-max-len?
                    (append (default-to (list) (get investigation-ids (map-get? claim-investigations { claim-id: claim-id }))) investigation-id)
                    u5))
            }
        )
        (map-set claims
            { claim-id: claim-id }
            (merge claim { status: "investigating" })
        )
        (var-set next-investigation-id (+ investigation-id u1))
        (ok investigation-id)
    )
)

(define-public (complete-investigation (investigation-id uint) (findings (string-ascii 1000)) (recommendation (string-ascii 20)))
    (let
        (
            (investigation (unwrap! (map-get? investigations { investigation-id: investigation-id }) ERR_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (map-set investigations
            { investigation-id: investigation-id }
            (merge investigation {
                findings: findings,
                recommendation: recommendation,
                completed-at: (some stacks-block-height)
            })
        )
        (ok true)
    )
)

(define-public (process-settlement (claim-id uint) (approved-amount uint) (payment-method (string-ascii 50)))
    (let
        (
            (settlement-id (var-get next-settlement-id))
            (claim (unwrap! (map-get? claims { claim-id: claim-id }) ERR_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (map-set settlements
            { settlement-id: settlement-id }
            {
                claim-id: claim-id,
                approved-amount: approved-amount,
                payment-method: payment-method,
                settlement-date: stacks-block-height,
                processed-by: tx-sender
            }
        )
        (map-set claims
            { claim-id: claim-id }
            (merge claim {
                status: "settled",
                processed-by: (some tx-sender)
            })
        )
        (var-set next-settlement-id (+ settlement-id u1))
        (ok settlement-id)
    )
)

(define-public (update-claim-status (claim-id uint) (new-status (string-ascii 20)))
    (let
        (
            (claim (unwrap! (map-get? claims { claim-id: claim-id }) ERR_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (map-set claims
            { claim-id: claim-id }
            (merge claim { status: new-status })
        )
        (ok true)
    )
)

(define-read-only (get-claim (claim-id uint))
    (map-get? claims { claim-id: claim-id })
)

(define-read-only (get-investigation (investigation-id uint))
    (map-get? investigations { investigation-id: investigation-id })
)

(define-read-only (get-settlement (settlement-id uint))
    (map-get? settlements { settlement-id: settlement-id })
)

(define-read-only (get-claimant-claims (claimant principal))
    (default-to (list) (get claim-ids (map-get? claimant-claims { claimant: claimant })))
)

(define-read-only (get-claim-investigations (claim-id uint))
    (default-to (list) (get investigation-ids (map-get? claim-investigations { claim-id: claim-id })))
)
