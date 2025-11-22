;; title: PayoutGov
;; version: 1.0.0
;; summary: Shareholder voting protocol for dividend policy decisions and capital distribution strategies
;; description: This contract enables shareholders to vote on dividend policies, capital distributions,
;;              and manages automated payouts with oracle-fed yield optimization.

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-shareholder (err u101))
(define-constant err-already-voted (err u102))
(define-constant err-proposal-not-found (err u103))
(define-constant err-proposal-expired (err u104))
(define-constant err-proposal-not-passed (err u105))
(define-constant err-insufficient-balance (err u106))
(define-constant err-invalid-amount (err u107))
(define-constant err-proposal-active (err u108))
(define-constant err-not-authorized (err u109))
(define-constant err-already-executed (err u110))

;; Voting parameters
(define-constant voting-period u1440) ;; ~10 days in blocks (assuming 10 min blocks)
(define-constant quorum-percentage u50) ;; 50% quorum required
(define-constant approval-threshold u66) ;; 66% approval required

;; data vars
;;
(define-data-var proposal-nonce uint u0)
(define-data-var total-shares uint u0)
(define-data-var treasury-balance uint u0)
(define-data-var oracle-address (optional principal) none)
(define-data-var current-yield-rate uint u500) ;; basis points (5%)
(define-data-var last-distribution-block uint u0)
(define-data-var auto-distribution-enabled bool false)

;; data maps
;;

;; Shareholder registry
(define-map shareholders
    principal
    {
        shares: uint,
        last-claim-block: uint,
        total-claimed: uint
    }
)

;; Proposal structure
(define-map proposals
    uint
    {
        proposer: principal,
        proposal-type: (string-ascii 20),
        amount: uint,
        recipient: (optional principal),
        description: (string-utf8 256),
        start-block: uint,
        end-block: uint,
        votes-for: uint,
        votes-against: uint,
        executed: bool,
        passed: bool
    }
)

;; Vote tracking
(define-map votes
    { proposal-id: uint, voter: principal }
    { vote: bool, shares: uint }
)

;; Dividend distribution records
(define-map distribution-history
    uint
    {
        block-height: uint,
        total-amount: uint,
        yield-rate: uint,
        shareholders-count: uint
    }
)

;; public functions
;;

;; Initialize shareholder with shares
(define-public (register-shareholder (shareholder principal) (shares uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> shares u0) err-invalid-amount)
        (match (map-get? shareholders shareholder)
            existing-holder
                (begin
                    (map-set shareholders shareholder
                        (merge existing-holder { shares: (+ (get shares existing-holder) shares) }))
                    (var-set total-shares (+ (var-get total-shares) shares))
                    (ok true)
                )
            (begin
                (map-set shareholders shareholder {
                    shares: shares,
                    last-claim-block: stacks-block-height,
                    total-claimed: u0
                })
                (var-set total-shares (+ (var-get total-shares) shares))
                (ok true)
            )
        )
    )
)

;; Create a new proposal
(define-public (create-proposal
    (proposal-type (string-ascii 20))
    (amount uint)
    (recipient (optional principal))
    (description (string-utf8 256)))
    (let
        (
            (proposal-id (var-get proposal-nonce))
            (shareholder-data (unwrap! (map-get? shareholders tx-sender) err-not-shareholder))
        )
        (asserts! (> (get shares shareholder-data) u0) err-not-shareholder)
        (map-set proposals proposal-id {
            proposer: tx-sender,
            proposal-type: proposal-type,
            amount: amount,
            recipient: recipient,
            description: description,
            start-block: stacks-block-height,
            end-block: (+ stacks-block-height voting-period),
            votes-for: u0,
            votes-against: u0,
            executed: false,
            passed: false
        })
        (var-set proposal-nonce (+ proposal-id u1))
        (ok proposal-id)
    )
)

;; Vote on a proposal
(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
            (shareholder-data (unwrap! (map-get? shareholders tx-sender) err-not-shareholder))
            (voter-shares (get shares shareholder-data))
        )
        (asserts! (> voter-shares u0) err-not-shareholder)
        (asserts! (<= stacks-block-height (get end-block proposal)) err-proposal-expired)
        (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: tx-sender }))
            err-already-voted)

        ;; Record the vote
        (map-set votes { proposal-id: proposal-id, voter: tx-sender }
            { vote: vote-for, shares: voter-shares })

        ;; Update proposal vote counts
        (map-set proposals proposal-id
            (merge proposal {
                votes-for: (if vote-for
                    (+ (get votes-for proposal) voter-shares)
                    (get votes-for proposal)),
                votes-against: (if vote-for
                    (get votes-against proposal)
                    (+ (get votes-against proposal) voter-shares))
            })
        )
        (ok true)
    )
)

;; Finalize a proposal after voting period
(define-public (finalize-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
            (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
            (total-supply (var-get total-shares))
        )
        (asserts! (> stacks-block-height (get end-block proposal)) err-proposal-active)
        (asserts! (is-eq (get executed proposal) false) err-already-executed)

        ;; Check if quorum is met and proposal passed
        (let
            (
                (quorum-met (>= (* total-votes u100) (* total-supply quorum-percentage)))
                (approval-met (>= (* (get votes-for proposal) u100)
                    (* total-votes approval-threshold)))
                (passed (and quorum-met approval-met))
            )
            (map-set proposals proposal-id
                (merge proposal { passed: passed }))
            (ok passed)
        )
    )
)

;; Execute a passed proposal
(define-public (execute-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
        )
        (asserts! (get passed proposal) err-proposal-not-passed)
        (asserts! (is-eq (get executed proposal) false) err-already-executed)
        (asserts! (>= (var-get treasury-balance) (get amount proposal))
            err-insufficient-balance)

        ;; Mark as executed
        (map-set proposals proposal-id
            (merge proposal { executed: true }))

        ;; Execute based on proposal type
        (if (is-eq (get proposal-type proposal) "dividend")
            (distribute-dividends (get amount proposal))
            (if (is-eq (get proposal-type proposal) "transfer")
                (transfer-from-treasury
                    (unwrap! (get recipient proposal) err-proposal-not-found)
                    (get amount proposal))
                (ok true)
            )
        )
    )
)

;; Deposit funds to treasury
(define-public (deposit-to-treasury (amount uint))
    (begin
        (asserts! (> amount u0) err-invalid-amount)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set treasury-balance (+ (var-get treasury-balance) amount))
        (ok true)
    )
)

;; Claim dividends for shareholder
(define-public (claim-dividends)
    (let
        (
            (shareholder-data (unwrap! (map-get? shareholders tx-sender) err-not-shareholder))
            (shares (get shares shareholder-data))
            (last-claim (get last-claim-block shareholder-data))
            (blocks-elapsed (- stacks-block-height last-claim))
            (yield-rate (var-get current-yield-rate))
            (dividend-amount (calculate-dividend shares blocks-elapsed yield-rate))
        )
        (asserts! (> dividend-amount u0) err-invalid-amount)
        (asserts! (>= (var-get treasury-balance) dividend-amount) err-insufficient-balance)

        (try! (as-contract (stx-transfer? dividend-amount tx-sender (unwrap! (some tx-sender) err-not-shareholder))))

        (map-set shareholders tx-sender
            (merge shareholder-data {
                last-claim-block: stacks-block-height,
                total-claimed: (+ (get total-claimed shareholder-data) dividend-amount)
            }))

        (var-set treasury-balance (- (var-get treasury-balance) dividend-amount))
        (ok dividend-amount)
    )
)

;; Set oracle address (owner only)
(define-public (set-oracle (oracle principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set oracle-address (some oracle))
        (ok true)
    )
)

;; Update yield rate (oracle only)
(define-public (update-yield-rate (new-rate uint))
    (begin
        (asserts! (is-eq (some tx-sender) (var-get oracle-address)) err-not-authorized)
        (var-set current-yield-rate new-rate)
        (ok true)
    )
)

;; Enable/disable auto distribution
(define-public (toggle-auto-distribution (enabled bool))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set auto-distribution-enabled enabled)
        (ok true)
    )
)

;; read only functions
;;

;; Get shareholder information
(define-read-only (get-shareholder (shareholder principal))
    (map-get? shareholders shareholder)
)

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id)
)

;; Get vote details
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get treasury balance
(define-read-only (get-treasury-balance)
    (ok (var-get treasury-balance))
)

;; Get total shares
(define-read-only (get-total-shares)
    (ok (var-get total-shares))
)

;; Get current yield rate
(define-read-only (get-current-yield-rate)
    (ok (var-get current-yield-rate))
)

;; Get pending dividends for a shareholder
(define-read-only (get-pending-dividends (shareholder principal))
    (match (map-get? shareholders shareholder)
        shareholder-data
            (let
                (
                    (shares (get shares shareholder-data))
                    (last-claim (get last-claim-block shareholder-data))
                    (blocks-elapsed (- stacks-block-height last-claim))
                    (yield-rate (var-get current-yield-rate))
                )
                (ok (calculate-dividend shares blocks-elapsed yield-rate))
            )
        (ok u0)
    )
)

;; Check if proposal has passed
(define-read-only (has-proposal-passed (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal (ok (get passed proposal))
        (ok false)
    )
)

;; Get voting status
(define-read-only (get-voting-status (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
            (let
                (
                    (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
                    (total-supply (var-get total-shares))
                )
                (ok {
                    votes-for: (get votes-for proposal),
                    votes-against: (get votes-against proposal),
                    total-votes: total-votes,
                    quorum-reached: (>= (* total-votes u100) (* total-supply quorum-percentage)),
                    approval-reached: (>= (* (get votes-for proposal) u100)
                        (* total-votes approval-threshold))
                })
            )
        err-proposal-not-found
    )
)

;; private functions
;;

;; Calculate dividend based on shares, time, and yield rate
(define-private (calculate-dividend (shares uint) (blocks uint) (yield-rate uint))
    ;; Formula: (shares * blocks * yield-rate) / (10000 * 52560)
    ;; 52560 blocks per year (assuming 10 min blocks)
    ;; yield-rate in basis points (e.g., 500 = 5%)
    (/ (* (* shares blocks) yield-rate) u525600000)
)

;; Distribute dividends to all shareholders
(define-private (distribute-dividends (amount uint))
    (begin
        (var-set last-distribution-block stacks-block-height)
        (var-set treasury-balance (- (var-get treasury-balance) amount))
        (ok true)
    )
)

;; Transfer from treasury to recipient
(define-private (transfer-from-treasury (recipient principal) (amount uint))
    (begin
        (try! (as-contract (stx-transfer? amount tx-sender recipient)))
        (var-set treasury-balance (- (var-get treasury-balance) amount))
        (ok true)
    )
)
