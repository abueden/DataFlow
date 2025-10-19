;; DataFlow - Decentralized Bandwidth Trading Protocol

(define-constant protocol-admin tx-sender)
(define-constant err-admin-only (err u100))
(define-constant err-insufficient-bandwidth (err u101))
(define-constant err-transfer-error (err u102))
(define-constant err-price-error (err u103))
(define-constant err-amount-error (err u104))
(define-constant err-percentage-error (err u105))
(define-constant err-cashout-error (err u106))
(define-constant err-identical-user (err u107))
(define-constant err-pool-limit-reached (err u108))
(define-constant err-invalid-pool-limit (err u109))
(define-constant err-no-offer (err u110))
(define-constant err-insufficient-reserve (err u111))

(define-data-var bandwidth-price uint u100)
(define-data-var user-bandwidth-limit uint u10000)
(define-data-var service-charge uint u5)
(define-data-var cashout-percentage uint u90)
(define-data-var bandwidth-pool-limit uint u1000000)
(define-data-var active-bandwidth-pool uint u0)
(define-data-var protocol-paused bool false)

(define-map user-bandwidth-stock principal uint)
(define-map user-token-reserve principal uint)
(define-map bandwidth-marketplace {provider: principal} {stock: uint, asking-price: uint})
(define-map user-transaction-history principal {total-sold: uint, total-bought: uint, total-cashed-out: uint})

(define-private (calculate-service-charge (total uint))
  (/ (* total (var-get service-charge)) u100))

(define-private (calculate-cashout-amount (stock uint))
  (/ (* stock (var-get bandwidth-price) (var-get cashout-percentage)) u100))

(define-private (update-bandwidth-pool (delta int))
  (let ((pool (var-get active-bandwidth-pool))
        (updated-pool (if (< delta 0)
                         (if (>= pool (to-uint (- 0 delta)))
                             (- pool (to-uint (- 0 delta))) u0)
                         (+ pool (to-uint delta)))))
    (asserts! (<= updated-pool (var-get bandwidth-pool-limit)) err-pool-limit-reached)
    (var-set active-bandwidth-pool updated-pool)
    (ok true)))

(define-public (modify-bandwidth-price (price uint))
  (begin
    (asserts! (is-eq tx-sender protocol-admin) err-admin-only)
    (asserts! (> price u0) err-price-error)
    (var-set bandwidth-price price)
    (ok true)))

(define-public (modify-service-charge (charge uint))
  (begin
    (asserts! (is-eq tx-sender protocol-admin) err-admin-only)
    (asserts! (<= charge u100) err-percentage-error)
    (var-set service-charge charge)
    (ok true)))

(define-public (modify-cashout-percentage (percentage uint))
  (begin
    (asserts! (is-eq tx-sender protocol-admin) err-admin-only)
    (asserts! (<= percentage u100) err-percentage-error)
    (var-set cashout-percentage percentage)
    (ok true)))

(define-public (modify-bandwidth-pool-limit (limit uint))
  (begin
    (asserts! (is-eq tx-sender protocol-admin) err-admin-only)
    (asserts! (>= limit (var-get active-bandwidth-pool)) err-invalid-pool-limit)
    (var-set bandwidth-pool-limit limit)
    (ok true)))

(define-public (offer-bandwidth (stock uint) (asking-price uint))
  (let ((available (default-to u0 (map-get? user-bandwidth-stock tx-sender)))
        (current-offer (get stock (default-to {stock: u0, asking-price: u0}
                       (map-get? bandwidth-marketplace {provider: tx-sender}))))
        (new-offer (+ stock current-offer)))
    (asserts! (not (var-get protocol-paused)) err-admin-only)
    (asserts! (> stock u0) err-amount-error)
    (asserts! (> asking-price u0) err-price-error)
    (asserts! (>= available new-offer) err-insufficient-bandwidth)
    (try! (update-bandwidth-pool (to-int stock)))
    (map-set bandwidth-marketplace {provider: tx-sender} {stock: new-offer, asking-price: asking-price})
    (ok true)))

(define-public (withdraw-bandwidth-offer (stock uint))
  (let ((current-offer (get stock (default-to {stock: u0, asking-price: u0}
                        (map-get? bandwidth-marketplace {provider: tx-sender})))))
    (asserts! (>= current-offer stock) err-insufficient-bandwidth)
    (try! (update-bandwidth-pool (to-int (- stock))))
    (map-set bandwidth-marketplace {provider: tx-sender}
             {stock: (- current-offer stock),
              asking-price: (get asking-price (default-to {stock: u0, asking-price: u0}
                            (map-get? bandwidth-marketplace {provider: tx-sender})))})
    (ok true)))

(define-public (acquire-bandwidth (provider principal) (stock uint))
  (let ((offer (default-to {stock: u0, asking-price: u0}
               (map-get? bandwidth-marketplace {provider: provider})))
        (base-cost (* stock (get asking-price offer)))
        (charge (calculate-service-charge base-cost))
        (total-cost (+ base-cost charge))
        (provider-stock (default-to u0 (map-get? user-bandwidth-stock provider)))
        (acquirer-reserve (default-to u0 (map-get? user-token-reserve tx-sender)))
        (provider-reserve (default-to u0 (map-get? user-token-reserve provider)))
        (admin-reserve (default-to u0 (map-get? user-token-reserve protocol-admin)))
        (provider-history (default-to {total-sold: u0, total-bought: u0, total-cashed-out: u0}
                          (map-get? user-transaction-history provider)))
        (acquirer-history (default-to {total-sold: u0, total-bought: u0, total-cashed-out: u0}
                          (map-get? user-transaction-history tx-sender))))
    (asserts! (not (var-get protocol-paused)) err-admin-only)
    (asserts! (not (is-eq tx-sender provider)) err-identical-user)
    (asserts! (> stock u0) err-amount-error)
    (asserts! (>= (get stock offer) stock) err-insufficient-bandwidth)
    (asserts! (>= provider-stock stock) err-insufficient-bandwidth)
    (asserts! (>= acquirer-reserve total-cost) err-insufficient-bandwidth)
    (map-set user-bandwidth-stock provider (- provider-stock stock))
    (map-set bandwidth-marketplace {provider: provider}
             {stock: (- (get stock offer) stock), asking-price: (get asking-price offer)})
    (map-set user-token-reserve tx-sender (- acquirer-reserve total-cost))
    (map-set user-bandwidth-stock tx-sender
             (+ (default-to u0 (map-get? user-bandwidth-stock tx-sender)) stock))
    (map-set user-token-reserve provider (+ provider-reserve base-cost))
    (map-set user-token-reserve protocol-admin (+ admin-reserve charge))
    (map-set user-transaction-history provider
             {total-sold: (+ (get total-sold provider-history) stock),
              total-bought: (get total-bought provider-history),
              total-cashed-out: (get total-cashed-out provider-history)})
    (map-set user-transaction-history tx-sender
             {total-sold: (get total-sold acquirer-history),
              total-bought: (+ (get total-bought acquirer-history) stock),
              total-cashed-out: (get total-cashed-out acquirer-history)})
    (ok true)))

(define-public (cashout-bandwidth (stock uint))
  (let ((user-stock (default-to u0 (map-get? user-bandwidth-stock tx-sender)))
        (cashout-value (calculate-cashout-amount stock))
        (admin-reserve (default-to u0 (map-get? user-token-reserve protocol-admin)))
        (user-history (default-to {total-sold: u0, total-bought: u0, total-cashed-out: u0}
                      (map-get? user-transaction-history tx-sender))))
    (asserts! (not (var-get protocol-paused)) err-admin-only)
    (asserts! (> stock u0) err-amount-error)
    (asserts! (>= user-stock stock) err-insufficient-bandwidth)
    (asserts! (>= admin-reserve cashout-value) err-cashout-error)
    (map-set user-bandwidth-stock tx-sender (- user-stock stock))
    (map-set user-token-reserve tx-sender
             (+ (default-to u0 (map-get? user-token-reserve tx-sender)) cashout-value))
    (map-set user-token-reserve protocol-admin (- admin-reserve cashout-value))
    (map-set user-bandwidth-stock protocol-admin
             (+ (default-to u0 (map-get? user-bandwidth-stock protocol-admin)) stock))
    (map-set user-transaction-history tx-sender
             {total-sold: (get total-sold user-history),
              total-bought: (get total-bought user-history),
              total-cashed-out: (+ (get total-cashed-out user-history) stock)})
    (try! (update-bandwidth-pool (to-int (- stock))))
    (ok true)))

;; NEW FUNCTION 1: Deposit tokens to user reserve
(define-public (deposit-tokens (amount uint))
  (begin
    (asserts! (> amount u0) err-amount-error)
    (map-set user-token-reserve tx-sender
             (+ (default-to u0 (map-get? user-token-reserve tx-sender)) amount))
    (ok true)))

;; NEW FUNCTION 2: Withdraw tokens from user reserve
(define-public (withdraw-tokens (amount uint))
  (let ((user-reserve (default-to u0 (map-get? user-token-reserve tx-sender))))
    (asserts! (> amount u0) err-amount-error)
    (asserts! (>= user-reserve amount) err-insufficient-reserve)
    (map-set user-token-reserve tx-sender (- user-reserve amount))
    (ok true)))

;; NEW FUNCTION 3: Batch transfer bandwidth to multiple users
(define-public (batch-transfer-bandwidth (recipients (list 10 {recipient: principal, amount: uint})))
  (let ((sender-stock (default-to u0 (map-get? user-bandwidth-stock tx-sender)))
        (total-transfer (fold + (map get-amount recipients) u0)))
    (asserts! (not (var-get protocol-paused)) err-admin-only)
    (asserts! (>= sender-stock total-transfer) err-insufficient-bandwidth)
    (map-set user-bandwidth-stock tx-sender (- sender-stock total-transfer))
    (ok (map process-transfer recipients))))

(define-private (get-amount (item {recipient: principal, amount: uint}))
  (get amount item))

(define-private (process-transfer (item {recipient: principal, amount: uint}))
  (let ((recipient (get recipient item))
        (amount (get amount item)))
    (map-set user-bandwidth-stock recipient
             (+ (default-to u0 (map-get? user-bandwidth-stock recipient)) amount))
    true))

;; NEW FUNCTION 4: Toggle protocol pause state (emergency stop)
(define-public (toggle-protocol-pause)
  (begin
    (asserts! (is-eq tx-sender protocol-admin) err-admin-only)
    (var-set protocol-paused (not (var-get protocol-paused)))
    (ok (var-get protocol-paused))))

(define-read-only (fetch-bandwidth-price)
  (ok (var-get bandwidth-price)))

(define-read-only (fetch-service-charge)
  (ok (var-get service-charge)))

(define-read-only (fetch-cashout-percentage)
  (ok (var-get cashout-percentage)))

(define-read-only (fetch-user-bandwidth (user principal))
  (ok (default-to u0 (map-get? user-bandwidth-stock user))))

(define-read-only (fetch-user-reserve (user principal))
  (ok (default-to u0 (map-get? user-token-reserve user))))

(define-read-only (fetch-bandwidth-offer (provider principal))
  (ok (default-to {stock: u0, asking-price: u0} (map-get? bandwidth-marketplace {provider: provider}))))

(define-read-only (fetch-user-limit)
  (ok (var-get user-bandwidth-limit)))

(define-read-only (fetch-active-pool)
  (ok (var-get active-bandwidth-pool)))

(define-read-only (fetch-pool-limit)
  (ok (var-get bandwidth-pool-limit)))

(define-read-only (fetch-user-history (user principal))
  (ok (default-to {total-sold: u0, total-bought: u0, total-cashed-out: u0}
      (map-get? user-transaction-history user))))

(define-read-only (fetch-protocol-status)
  (ok (var-get protocol-paused)))

(define-public (modify-user-limit (limit uint))
  (begin
    (asserts! (is-eq tx-sender protocol-admin) err-admin-only)
    (asserts! (> limit u0) err-amount-error)
    (var-set user-bandwidth-limit limit)
    (ok true)))