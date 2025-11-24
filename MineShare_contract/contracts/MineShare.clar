;; title: MineShare
;; version: 1.0.0
;; summary: AMM for tokenized Bitcoin mining rewards
;; description: An AMM that tokenizes Bitcoin mining rewards, providing liquidity
;;              and derivatives linked to the underlying hashrate and STX.

;; traits
;;

;; token definitions
(define-fungible-token hashrate-token)
(define-fungible-token lp-token)

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-insufficient-balance (err u101))
(define-constant err-invalid-amount (err u102))
(define-constant err-pool-empty (err u103))
(define-constant err-slippage-exceeded (err u104))
(define-constant err-zero-liquidity (err u105))
(define-constant err-transfer-failed (err u106))
(define-constant err-already-initialized (err u107))
(define-constant err-not-initialized (err u108))
(define-constant err-invalid-oracle (err u109))
(define-constant err-derivative-expired (err u110))
(define-constant err-derivative-not-found (err u111))

;; Fee constants (in basis points, 10000 = 100%)
(define-constant swap-fee u30) ;; 0.3% fee
(define-constant fee-denominator u10000)

;; data vars
(define-data-var pool-stx-balance uint u0)
(define-data-var pool-hashrate-balance uint u0)
(define-data-var total-lp-supply uint u0)
(define-data-var is-initialized bool false)
(define-data-var hashrate-price-oracle uint u1000000) ;; Price in micro-STX per hashrate unit
(define-data-var next-derivative-id uint u0)
(define-data-var protocol-fee-balance uint u0)

;; data maps
(define-map liquidity-providers principal uint)
(define-map mining-rewards principal uint)
(define-map hashrate-derivatives
    uint
    {
        owner: principal,
        amount: uint,
        strike-price: uint,
        expiry-block: uint,
        is-call: bool,
        is-exercised: bool
    }
)
(define-map user-derivatives principal (list 20 uint))

;; private functions (defined early for use in public functions)

;; Integer square root helper - single iteration step
(define-private (sqrt-step (ignored uint) (state {n: uint, x: uint}))
    (let (
        (n (get n state))
        (x (get x state))
        (x-new (/ (+ x (/ n x)) u2))
    )
        (if (>= x-new x)
            state
            {n: n, x: x-new}
        )
    )
)

;; Integer square root (for LP token calculation) - non-recursive using fold
(define-private (sqrt-int (n uint))
    (if (<= n u1)
        n
        (let (
            (initial-guess (/ (+ n u1) u2))
            (result (fold sqrt-step (list u0 u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15) {n: n, x: initial-guess}))
        )
            (get x result)
        )
    )
)

;; public functions

;; Initialize the pool with initial liquidity
(define-public (initialize-pool (stx-amount uint) (hashrate-amount uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (not (var-get is-initialized)) err-already-initialized)
        (asserts! (> stx-amount u0) err-invalid-amount)
        (asserts! (> hashrate-amount u0) err-invalid-amount)

        ;; Transfer STX to contract
        (try! (stx-transfer? stx-amount tx-sender (as-contract tx-sender)))

        ;; Mint hashrate tokens to contract
        (try! (ft-mint? hashrate-token hashrate-amount (as-contract tx-sender)))

        ;; Set initial pool balances
        (var-set pool-stx-balance stx-amount)
        (var-set pool-hashrate-balance hashrate-amount)

        ;; Mint LP tokens to initial provider
        (let ((lp-amount (sqrt-int (* stx-amount hashrate-amount))))
            (try! (ft-mint? lp-token lp-amount tx-sender))
            (var-set total-lp-supply lp-amount)
            (map-set liquidity-providers tx-sender lp-amount)
        )

        (var-set is-initialized true)
        (ok true)
    )
)

;; Add liquidity to the pool
(define-public (add-liquidity (stx-amount uint))
    (let (
        (current-stx (var-get pool-stx-balance))
        (current-hashrate (var-get pool-hashrate-balance))
        (current-lp (var-get total-lp-supply))
    )
        (asserts! (var-get is-initialized) err-not-initialized)
        (asserts! (> stx-amount u0) err-invalid-amount)
        (asserts! (> current-stx u0) err-pool-empty)

        ;; Calculate proportional hashrate needed
        (let (
            (hashrate-needed (/ (* stx-amount current-hashrate) current-stx))
            (lp-to-mint (/ (* stx-amount current-lp) current-stx))
        )
            ;; Transfer STX
            (try! (stx-transfer? stx-amount tx-sender (as-contract tx-sender)))

            ;; Mint hashrate tokens (simulating deposit of mining power)
            (try! (ft-mint? hashrate-token hashrate-needed (as-contract tx-sender)))

            ;; Update pool balances
            (var-set pool-stx-balance (+ current-stx stx-amount))
            (var-set pool-hashrate-balance (+ current-hashrate hashrate-needed))

            ;; Mint LP tokens
            (try! (ft-mint? lp-token lp-to-mint tx-sender))
            (var-set total-lp-supply (+ current-lp lp-to-mint))

            ;; Update provider balance
            (map-set liquidity-providers tx-sender
                (+ (default-to u0 (map-get? liquidity-providers tx-sender)) lp-to-mint))

            (ok lp-to-mint)
        )
    )
)

;; Remove liquidity from the pool
(define-public (remove-liquidity (lp-amount uint))
    (let (
        (current-stx (var-get pool-stx-balance))
        (current-hashrate (var-get pool-hashrate-balance))
        (current-lp (var-get total-lp-supply))
        (provider-balance (default-to u0 (map-get? liquidity-providers tx-sender)))
    )
        (asserts! (var-get is-initialized) err-not-initialized)
        (asserts! (> lp-amount u0) err-invalid-amount)
        (asserts! (>= provider-balance lp-amount) err-insufficient-balance)
        (asserts! (> current-lp u0) err-zero-liquidity)

        ;; Calculate proportional amounts to return
        (let (
            (stx-to-return (/ (* lp-amount current-stx) current-lp))
            (hashrate-to-return (/ (* lp-amount current-hashrate) current-lp))
        )
            ;; Burn LP tokens
            (try! (ft-burn? lp-token lp-amount tx-sender))

            ;; Transfer STX back
            (try! (as-contract (stx-transfer? stx-to-return tx-sender (get-caller))))

            ;; Burn hashrate tokens (simulating withdrawal of mining power)
            (try! (as-contract (ft-burn? hashrate-token hashrate-to-return tx-sender)))

            ;; Update pool balances
            (var-set pool-stx-balance (- current-stx stx-to-return))
            (var-set pool-hashrate-balance (- current-hashrate hashrate-to-return))
            (var-set total-lp-supply (- current-lp lp-amount))

            ;; Update provider balance
            (map-set liquidity-providers tx-sender (- provider-balance lp-amount))

            (ok {stx: stx-to-return, hashrate: hashrate-to-return})
        )
    )
)

;; Swap STX for hashrate tokens
(define-public (swap-stx-for-hashrate (stx-amount uint) (min-hashrate-out uint))
    (let (
        (current-stx (var-get pool-stx-balance))
        (current-hashrate (var-get pool-hashrate-balance))
    )
        (asserts! (var-get is-initialized) err-not-initialized)
        (asserts! (> stx-amount u0) err-invalid-amount)
        (asserts! (> current-hashrate u0) err-pool-empty)

        ;; Calculate output using constant product formula (x * y = k)
        (let (
            (fee-amount (/ (* stx-amount swap-fee) fee-denominator))
            (stx-after-fee (- stx-amount fee-amount))
            (hashrate-out (/ (* stx-after-fee current-hashrate) (+ current-stx stx-after-fee)))
        )
            (asserts! (>= hashrate-out min-hashrate-out) err-slippage-exceeded)

            ;; Transfer STX to pool
            (try! (stx-transfer? stx-amount tx-sender (as-contract tx-sender)))

            ;; Transfer hashrate tokens to user
            (try! (as-contract (ft-transfer? hashrate-token hashrate-out tx-sender (get-caller))))

            ;; Update pool balances
            (var-set pool-stx-balance (+ current-stx stx-amount))
            (var-set pool-hashrate-balance (- current-hashrate hashrate-out))
            (var-set protocol-fee-balance (+ (var-get protocol-fee-balance) fee-amount))

            (ok hashrate-out)
        )
    )
)

;; Swap hashrate tokens for STX
(define-public (swap-hashrate-for-stx (hashrate-amount uint) (min-stx-out uint))
    (let (
        (current-stx (var-get pool-stx-balance))
        (current-hashrate (var-get pool-hashrate-balance))
    )
        (asserts! (var-get is-initialized) err-not-initialized)
        (asserts! (> hashrate-amount u0) err-invalid-amount)
        (asserts! (> current-stx u0) err-pool-empty)

        ;; Calculate output using constant product formula
        (let (
            (stx-out-raw (/ (* hashrate-amount current-stx) (+ current-hashrate hashrate-amount)))
            (fee-amount (/ (* stx-out-raw swap-fee) fee-denominator))
            (stx-out (- stx-out-raw fee-amount))
        )
            (asserts! (>= stx-out min-stx-out) err-slippage-exceeded)

            ;; Transfer hashrate tokens to pool
            (try! (ft-transfer? hashrate-token hashrate-amount tx-sender (as-contract tx-sender)))

            ;; Transfer STX to user
            (try! (as-contract (stx-transfer? stx-out tx-sender (get-caller))))

            ;; Update pool balances
            (var-set pool-stx-balance (- current-stx stx-out-raw))
            (var-set pool-hashrate-balance (+ current-hashrate hashrate-amount))
            (var-set protocol-fee-balance (+ (var-get protocol-fee-balance) fee-amount))

            (ok stx-out)
        )
    )
)

;; Create a hashrate derivative (call or put option)
(define-public (create-derivative (hashrate-amount uint) (strike-price uint) (blocks-until-expiry uint) (is-call bool))
    (let (
        (derivative-id (var-get next-derivative-id))
        (expiry-block (+ stacks-block-height blocks-until-expiry))
        (premium (calculate-premium hashrate-amount strike-price blocks-until-expiry is-call))
    )
        (asserts! (var-get is-initialized) err-not-initialized)
        (asserts! (> hashrate-amount u0) err-invalid-amount)
        (asserts! (> strike-price u0) err-invalid-amount)

        ;; Pay premium in STX
        (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))

        ;; Create derivative
        (map-set hashrate-derivatives derivative-id {
            owner: tx-sender,
            amount: hashrate-amount,
            strike-price: strike-price,
            expiry-block: expiry-block,
            is-call: is-call,
            is-exercised: false
        })

        ;; Update user's derivatives list
        (let ((current-derivatives (default-to (list) (map-get? user-derivatives tx-sender))))
            (map-set user-derivatives tx-sender
                (unwrap! (as-max-len? (append current-derivatives derivative-id) u20) err-invalid-amount))
        )

        (var-set next-derivative-id (+ derivative-id u1))
        (ok derivative-id)
    )
)

;; Exercise a derivative
(define-public (exercise-derivative (derivative-id uint))
    (let (
        (derivative (unwrap! (map-get? hashrate-derivatives derivative-id) err-derivative-not-found))
        (current-price (var-get hashrate-price-oracle))
    )
        (asserts! (is-eq (get owner derivative) tx-sender) err-owner-only)
        (asserts! (<= stacks-block-height (get expiry-block derivative)) err-derivative-expired)
        (asserts! (not (get is-exercised derivative)) err-derivative-expired)

        (let (
            (amount (get amount derivative))
            (strike (get strike-price derivative))
            (is-call (get is-call derivative))
        )
            ;; Check if exercise is profitable
            (if is-call
                ;; Call option: profitable if current price > strike
                (if (> current-price strike)
                    (let ((profit (/ (* amount (- current-price strike)) u1000000)))
                        (try! (as-contract (stx-transfer? profit tx-sender (get-caller))))
                        (map-set hashrate-derivatives derivative-id (merge derivative {is-exercised: true}))
                        (ok profit)
                    )
                    (ok u0)
                )
                ;; Put option: profitable if strike > current price
                (if (> strike current-price)
                    (let ((profit (/ (* amount (- strike current-price)) u1000000)))
                        (try! (as-contract (stx-transfer? profit tx-sender (get-caller))))
                        (map-set hashrate-derivatives derivative-id (merge derivative {is-exercised: true}))
                        (ok profit)
                    )
                    (ok u0)
                )
            )
        )
    )
)

;; Deposit mining rewards (only owner can distribute rewards)
(define-public (deposit-mining-rewards (recipient principal) (amount uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> amount u0) err-invalid-amount)

        ;; Mint hashrate tokens as rewards
        (try! (ft-mint? hashrate-token amount recipient))

        ;; Track rewards
        (map-set mining-rewards recipient
            (+ (default-to u0 (map-get? mining-rewards recipient)) amount))

        (ok true)
    )
)

;; Update hashrate price oracle (owner only)
(define-public (update-oracle-price (new-price uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> new-price u0) err-invalid-amount)
        (var-set hashrate-price-oracle new-price)
        (ok true)
    )
)

;; Withdraw protocol fees (owner only)
(define-public (withdraw-protocol-fees)
    (let ((fees (var-get protocol-fee-balance)))
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> fees u0) err-invalid-amount)

        (try! (as-contract (stx-transfer? fees tx-sender contract-owner)))
        (var-set protocol-fee-balance u0)
        (ok fees)
    )
)

;; read only functions

;; Get pool info
(define-read-only (get-pool-info)
    {
        stx-balance: (var-get pool-stx-balance),
        hashrate-balance: (var-get pool-hashrate-balance),
        lp-supply: (var-get total-lp-supply),
        is-initialized: (var-get is-initialized)
    }
)

;; Get exchange rate (STX per hashrate token)
(define-read-only (get-exchange-rate)
    (let (
        (stx-balance (var-get pool-stx-balance))
        (hashrate-balance (var-get pool-hashrate-balance))
    )
        (if (> hashrate-balance u0)
            (ok (/ (* stx-balance u1000000) hashrate-balance))
            err-pool-empty
        )
    )
)

;; Get LP token balance for a user
(define-read-only (get-lp-balance (user principal))
    (default-to u0 (map-get? liquidity-providers user))
)

;; Get mining rewards for a user
(define-read-only (get-mining-rewards (user principal))
    (default-to u0 (map-get? mining-rewards user))
)

;; Get derivative info
(define-read-only (get-derivative (derivative-id uint))
    (map-get? hashrate-derivatives derivative-id)
)

;; Get user's derivatives
(define-read-only (get-user-derivatives (user principal))
    (default-to (list) (map-get? user-derivatives user))
)

;; Get current oracle price
(define-read-only (get-oracle-price)
    (var-get hashrate-price-oracle)
)

;; Get protocol fee balance
(define-read-only (get-protocol-fees)
    (var-get protocol-fee-balance)
)

;; Calculate swap output (for UI preview)
(define-read-only (get-swap-stx-to-hashrate-output (stx-amount uint))
    (let (
        (current-stx (var-get pool-stx-balance))
        (current-hashrate (var-get pool-hashrate-balance))
        (fee-amount (/ (* stx-amount swap-fee) fee-denominator))
        (stx-after-fee (- stx-amount fee-amount))
    )
        (if (> current-stx u0)
            (ok (/ (* stx-after-fee current-hashrate) (+ current-stx stx-after-fee)))
            err-pool-empty
        )
    )
)

;; Calculate swap output (for UI preview)
(define-read-only (get-swap-hashrate-to-stx-output (hashrate-amount uint))
    (let (
        (current-stx (var-get pool-stx-balance))
        (current-hashrate (var-get pool-hashrate-balance))
        (stx-out-raw (/ (* hashrate-amount current-stx) (+ current-hashrate hashrate-amount)))
        (fee-amount (/ (* stx-out-raw swap-fee) fee-denominator))
    )
        (if (> current-hashrate u0)
            (ok (- stx-out-raw fee-amount))
            err-pool-empty
        )
    )
)

;; private functions

;; Get the original caller (for use in as-contract blocks)
(define-private (get-caller)
    tx-sender
)

;; Calculate option premium (simplified Black-Scholes approximation)
(define-private (calculate-premium (amount uint) (strike uint) (time-to-expiry uint) (is-call bool))
    (let (
        (current-price (var-get hashrate-price-oracle))
        (time-factor (/ (* time-to-expiry u100) u1000)) ;; Normalize time
        (price-diff (if (> current-price strike)
                        (- current-price strike)
                        (- strike current-price)))
        (intrinsic-value (/ (* amount price-diff) u1000000))
        (time-value (/ (* amount time-factor) u100))
    )
        (+ intrinsic-value time-value)
    )
)

