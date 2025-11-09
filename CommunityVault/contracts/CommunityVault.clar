;; CommunityVault Smart Contract
;; A decentralized community improvement funding system

;; Constants
(define-constant contract-coordinator tx-sender)
(define-constant err-coordinator-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-vault (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-already-executed (err u105))
(define-constant err-not-endorsed (err u106))
(define-constant err-unauthorized (err u107))

;; Data Variables
(define-data-var vault-balance uint u0)
(define-data-var total-backers uint u0)
(define-data-var total-initiatives-proposed uint u0)
(define-data-var total-initiatives-completed uint u0)
(define-data-var initiative-id-nonce uint u0)

;; Data Maps
(define-map backers principal uint)

(define-map community-initiatives
  uint
  {
    proposer: principal,
    initiative-title: (string-ascii 100),
    impact-level: (string-ascii 20),
    funding-amount: uint,
    progress: (string-ascii 20),
    proposed-at: uint,
    finished-at: (optional uint)
  }
)

(define-map initiative-endorsements
  uint
  {
    endorsed: bool,
    endorsed-by: (optional principal),
    endorsed-at: (optional uint)
  }
)

;; Read-only functions
(define-read-only (get-vault-balance)
  (ok (var-get vault-balance))
)

(define-read-only (get-backer-amount (backer principal))
  (ok (default-to u0 (map-get? backers backer)))
)

(define-read-only (get-total-backers)
  (ok (var-get total-backers))
)

(define-read-only (get-total-initiatives-proposed)
  (ok (var-get total-initiatives-proposed))
)

(define-read-only (get-total-initiatives-completed)
  (ok (var-get total-initiatives-completed))
)

(define-read-only (get-community-initiative (initiative-id uint))
  (ok (map-get? community-initiatives initiative-id))
)

(define-read-only (get-initiative-endorsement (initiative-id uint))
  (ok (map-get? initiative-endorsements initiative-id))
)

(define-read-only (is-contract-coordinator (address principal))
  (ok (is-eq address contract-coordinator))
)

;; Public functions

;; Back the community vault
(define-public (back-vault (amount uint))
  (let
    (
      (backer-current (default-to u0 (map-get? backers tx-sender)))
      (is-new-backer (is-eq backer-current u0))
    )
    (asserts! (> amount u0) err-invalid-amount)
    
    ;; Transfer STX from sender to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Update backer amount
    (map-set backers tx-sender (+ backer-current amount))
    
    ;; Update vault balance
    (var-set vault-balance (+ (var-get vault-balance) amount))
    
    ;; Increment total backers if new
    (if is-new-backer
      (var-set total-backers (+ (var-get total-backers) u1))
      true
    )
    
    (ok amount)
  )
)

;; Propose a community initiative
(define-public (propose-initiative 
  (initiative-title (string-ascii 100)) 
  (impact-level (string-ascii 20))
  (funding-amount uint))
  (let
    (
      (new-initiative-id (+ (var-get initiative-id-nonce) u1))
    )
    (asserts! (> funding-amount u0) err-invalid-amount)
    (asserts! (<= funding-amount (var-get vault-balance)) err-insufficient-vault)
    
    ;; Create community initiative
    (map-set community-initiatives new-initiative-id
      {
        proposer: tx-sender,
        initiative-title: initiative-title,
        impact-level: impact-level,
        funding-amount: funding-amount,
        progress: "pending",
        proposed-at: stacks-block-height,
        finished-at: none
      }
    )
    
    ;; Initialize endorsement status
    (map-set initiative-endorsements new-initiative-id
      {
        endorsed: false,
        endorsed-by: none,
        endorsed-at: none
      }
    )
    
    ;; Update counters
    (var-set initiative-id-nonce new-initiative-id)
    (var-set total-initiatives-proposed (+ (var-get total-initiatives-proposed) u1))
    
    (ok new-initiative-id)
  )
)

;; Endorse a community initiative (coordinator only)
(define-public (endorse-initiative (initiative-id uint))
  (let
    (
      (initiative (unwrap! (map-get? community-initiatives initiative-id) err-not-found))
      (endorsement (unwrap! (map-get? initiative-endorsements initiative-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-coordinator) err-coordinator-only)
    (asserts! (is-eq (get endorsed endorsement) false) err-already-executed)
    (asserts! (is-eq (get progress initiative) "pending") err-already-executed)
    
    ;; Update endorsement status
    (map-set initiative-endorsements initiative-id
      {
        endorsed: true,
        endorsed-by: (some tx-sender),
        endorsed-at: (some stacks-block-height)
      }
    )
    
    ;; Update initiative progress
    (map-set community-initiatives initiative-id
      (merge initiative { progress: "endorsed" })
    )
    
    (ok true)
  )
)

;; Release funding for endorsed initiative
(define-public (release-funding (initiative-id uint))
  (let
    (
      (initiative (unwrap! (map-get? community-initiatives initiative-id) err-not-found))
      (endorsement (unwrap! (map-get? initiative-endorsements initiative-id) err-not-found))
      (funding (get funding-amount initiative))
    )
    (asserts! (is-eq tx-sender (get proposer initiative)) err-unauthorized)
    (asserts! (get endorsed endorsement) err-not-endorsed)
    (asserts! (is-eq (get progress initiative) "endorsed") err-not-endorsed)
    (asserts! (>= (var-get vault-balance) funding) err-insufficient-vault)
    
    ;; Transfer funding to proposer
    (try! (as-contract (stx-transfer? funding tx-sender (get proposer initiative))))
    
    ;; Update vault balance
    (var-set vault-balance (- (var-get vault-balance) funding))
    
    ;; Update initiative progress
    (map-set community-initiatives initiative-id
      (merge initiative { 
        progress: "completed",
        finished-at: (some stacks-block-height)
      })
    )
    
    ;; Update completed counter
    (var-set total-initiatives-completed (+ (var-get total-initiatives-completed) u1))
    
    (ok funding)
  )
)

;; Veto a community initiative (coordinator only)
(define-public (veto-initiative (initiative-id uint))
  (let
    (
      (initiative (unwrap! (map-get? community-initiatives initiative-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-coordinator) err-coordinator-only)
    (asserts! (is-eq (get progress initiative) "pending") err-already-executed)
    
    ;; Update initiative progress
    (map-set community-initiatives initiative-id
      (merge initiative { progress: "vetoed" })
    )
    
    (ok true)
  )
)

;; Withdraw backing (only unallocated funds)
(define-public (withdraw-backing (amount uint))
  (let
    (
      (backer-balance (default-to u0 (map-get? backers tx-sender)))
      (sender tx-sender)
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= backer-balance amount) err-insufficient-vault)
    (asserts! (>= (var-get vault-balance) amount) err-insufficient-vault)
    
    ;; Transfer STX back to backer
    (try! (as-contract (stx-transfer? amount tx-sender sender)))
    
    ;; Update backer balance
    (map-set backers sender (- backer-balance amount))
    
    ;; Update vault balance
    (var-set vault-balance (- (var-get vault-balance) amount))
    
    (ok amount)
  )
)