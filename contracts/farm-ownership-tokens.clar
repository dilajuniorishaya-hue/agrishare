;; title: farm-ownership-tokens
;; version:
;; summary:
;; description:
;; AgriShare - Farm Ownership Tokens
;; Enables cooperative farm ownership through tokenized shares with governance and dividend distribution

;; Constants for error handling
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-INSUFFICIENT-SHARES (err u402))
(define-constant ERR-INVALID-AMOUNT (err u400))
(define-constant ERR-INVALID-FARM (err u403))
(define-constant ERR-VOTING-CLOSED (err u405))
(define-constant ERR-ALREADY-VOTED (err u406))
(define-constant ERR-NO-DIVIDENDS (err u407))
(define-constant ERR-TRANSFER-FAILED (err u408))
(define-constant ERR-INVALID-PROPOSAL (err u410))
(define-constant ERR-PROPOSAL-EXPIRED (err u411))
(define-constant ERR-MINIMUM-SHARES-REQUIRED (err u412))

;; Contract management
(define-data-var contract-admin principal tx-sender)
(define-data-var token-id-counter uint u0)
(define-data-var proposal-id-counter uint u0)
(define-data-var distribution-id-counter uint u0)
(define-data-var total-farms-registered uint u0)
(define-data-var platform-fee-percentage uint u25) ;; 2.5% platform fee

;; Proposal types
(define-constant PROPOSAL-TYPE-MANAGEMENT "management")
(define-constant PROPOSAL-TYPE-INVESTMENT "investment")
(define-constant PROPOSAL-TYPE-SALE "asset-sale")
(define-constant PROPOSAL-TYPE-EXPANSION "expansion")
(define-constant PROPOSAL-TYPE-BUDGET "budget")

;; Voting status constants
(define-constant VOTING-ACTIVE "active")
(define-constant VOTING-PASSED "passed")
(define-constant VOTING-REJECTED "rejected")
(define-constant VOTING-EXPIRED "expired")

;; Minimum voting period (blocks)
(define-constant MIN-VOTING-PERIOD u1440) ;; Approximately 1 week
(define-constant VOTING-QUORUM u51) ;; 51% quorum required

;; Data Structures

;; Farm share tokens
(define-map farm-share-tokens
  { token-id: uint }
  {
    farm-id: uint,
    owner: principal,
    shares: uint,
    purchase-price: uint,
    purchase-date: uint,
    voting-power: uint,
    locked-until: uint,
    transfer-restrictions: bool
  }
)

;; Farm registry
(define-map farm-registry
  { farm-id: uint }
  {
    farm-name: (string-ascii 100),
    farm-operator: principal,
    total-shares: uint,
    issued-shares: uint,
    share-price: uint,
    registration-date: uint,
    active-status: bool,
    dividend-pool: uint,
    governance-active: bool
  }
)

;; Shareholder information
(define-map farm-shareholders
  { shareholder: principal, farm-id: uint }
  {
    total-shares: uint,
    investment-amount: uint,
    join-date: uint,
    voting-power: uint,
    dividend-balance: uint,
    governance-participation: uint
  }
)

;; Governance proposals
(define-map governance-proposals
  { proposal-id: uint }
  {
    farm-id: uint,
    proposer: principal,
    proposal-type: (string-ascii 20),
    title: (string-ascii 100),
    description: (string-ascii 500),
    voting-start: uint,
    voting-end: uint,
    votes-for: uint,
    votes-against: uint,
    total-voting-power: uint,
    quorum-met: bool,
    status: (string-ascii 20),
    execution-data: (optional (string-ascii 200))
  }
)

;; Voting records
(define-map proposal-votes
  { proposal-id: uint, voter: principal }
  {
    vote: bool,
    voting-power: uint,
    vote-timestamp: uint
  }
)

;; Dividend distributions
(define-map dividend-distributions
  { distribution-id: uint }
  {
    farm-id: uint,
    total-amount: uint,
    per-share-amount: uint,
    distribution-date: uint,
    source-type: (string-ascii 50),
    processed-shareholders: uint,
    total-shareholders: uint
  }
)

;; Shareholder dividend history
(define-map shareholder-dividends
  { shareholder: principal, distribution-id: uint }
  {
    amount-earned: uint,
    claimed: bool,
    claim-date: (optional uint),
    shares-at-distribution: uint
  }
)

;; Token ownership tracking
(define-map token-ownership
  { token-id: uint }
  {
    current-owner: principal,
    previous-owner: (optional principal),
    transfer-history-count: uint,
    last-transfer-date: uint
  }
)

;; Farm performance metrics
(define-map farm-performance
  { farm-id: uint, period: uint }
  {
    total-revenue: uint,
    total-expenses: uint,
    net-profit: uint,
    dividends-distributed: uint,
    shareholder-count: uint,
    performance-score: uint,
    period-start: uint,
    period-end: uint
  }
)

;; Helper Functions

;; Check if caller is contract admin
(define-private (is-contract-admin)
  (is-eq tx-sender (var-get contract-admin))
)

;; Get next token ID
(define-private (get-next-token-id)
  (begin
    (var-set token-id-counter (+ (var-get token-id-counter) u1))
    (var-get token-id-counter)
  )
)

;; Get next proposal ID
(define-private (get-next-proposal-id)
  (begin
    (var-set proposal-id-counter (+ (var-get proposal-id-counter) u1))
    (var-get proposal-id-counter)
  )
)

;; Get next distribution ID
(define-private (get-next-distribution-id)
  (begin
    (var-set distribution-id-counter (+ (var-get distribution-id-counter) u1))
    (var-get distribution-id-counter)
  )
)

;; Calculate voting power based on shares and time held
(define-private (calculate-voting-power (shares uint) (hold-time uint))
  (let
    (
      (base-power shares)
      (time-bonus (if (>= hold-time u2160) (/ shares u10) u0)) ;; 10% bonus after 15 days
    )
    (+ base-power time-bonus)
  )
)

;; Check if farm exists and is active
(define-private (is-farm-active (farm-id uint))
  (match (map-get? farm-registry { farm-id: farm-id })
    farm-info (get active-status farm-info)
    false
  )
)

;; Calculate dividend amount for shareholder
(define-private (calculate-dividend-amount (shares uint) (per-share-amount uint))
  (* shares per-share-amount)
)

;; Validate proposal type
(define-private (is-valid-proposal-type (proposal-type (string-ascii 20)))
  (or
    (is-eq proposal-type PROPOSAL-TYPE-MANAGEMENT)
    (or
      (is-eq proposal-type PROPOSAL-TYPE-INVESTMENT)
      (or
        (is-eq proposal-type PROPOSAL-TYPE-SALE)
        (or
          (is-eq proposal-type PROPOSAL-TYPE-EXPANSION)
          (is-eq proposal-type PROPOSAL-TYPE-BUDGET)
        )
      )
    )
  )
)

;; Check if voting period is active
(define-private (is-voting-active (voting-start uint) (voting-end uint))
  (and (>= burn-block-height voting-start) (<= burn-block-height voting-end))
)

;; Public Functions

;; Register a new farm for tokenization
(define-public (register-farm
    (farm-name (string-ascii 100))
    (total-shares uint)
    (initial-share-price uint)
  )
  (let
    (
      (farm-id (+ (var-get total-farms-registered) u1))
      (operator tx-sender)
    )
    ;; Validate inputs
    (asserts! (> (len farm-name) u0) ERR-INVALID-AMOUNT)
    (asserts! (> total-shares u0) ERR-INVALID-AMOUNT)
    (asserts! (> initial-share-price u0) ERR-INVALID-AMOUNT)
    
    ;; Register farm
    (map-set farm-registry
      { farm-id: farm-id }
      {
        farm-name: farm-name,
        farm-operator: operator,
        total-shares: total-shares,
        issued-shares: u0,
        share-price: initial-share-price,
        registration-date: burn-block-height,
        active-status: true,
        dividend-pool: u0,
        governance-active: true
      }
    )
    
    ;; Update counter
    (var-set total-farms-registered farm-id)
    
    (ok farm-id)
  )
)

;; Mint farm ownership shares
(define-public (mint-farm-shares
    (farm-id uint)
    (recipient principal)
    (shares uint)
    (payment uint)
  )
  (let
    (
      (token-id (get-next-token-id))
      (current-time burn-block-height)
    )
    ;; Validate inputs
    (asserts! (> shares u0) ERR-INVALID-AMOUNT)
    (asserts! (> payment u0) ERR-INVALID-AMOUNT)
    (asserts! (is-farm-active farm-id) ERR-INVALID-FARM)
    
    ;; Check farm capacity
    (match (map-get? farm-registry { farm-id: farm-id })
      farm-info
        (begin
          (asserts! (<= (+ (get issued-shares farm-info) shares) (get total-shares farm-info))
                   ERR-INSUFFICIENT-SHARES)
          
          ;; Validate payment amount
          (asserts! (>= payment (* shares (get share-price farm-info))) ERR-INVALID-AMOUNT)
          
          ;; Create token
          (map-set farm-share-tokens
            { token-id: token-id }
            {
              farm-id: farm-id,
              owner: recipient,
              shares: shares,
              purchase-price: (/ payment shares),
              purchase-date: current-time,
              voting-power: shares,
              locked-until: u0,
              transfer-restrictions: false
            }
          )
          
          ;; Update token ownership
          (map-set token-ownership
            { token-id: token-id }
            {
              current-owner: recipient,
              previous-owner: none,
              transfer-history-count: u0,
              last-transfer-date: current-time
            }
          )
          
          ;; Update farm registry
          (map-set farm-registry
            { farm-id: farm-id }
            (merge farm-info {
              issued-shares: (+ (get issued-shares farm-info) shares)
            })
          )
          
          ;; Update or create shareholder record
          (match (map-get? farm-shareholders { shareholder: recipient, farm-id: farm-id })
            existing-shareholder
              (map-set farm-shareholders
                { shareholder: recipient, farm-id: farm-id }
                (merge existing-shareholder {
                  total-shares: (+ (get total-shares existing-shareholder) shares),
                  investment-amount: (+ (get investment-amount existing-shareholder) payment),
                  voting-power: (+ (get voting-power existing-shareholder) shares)
                })
              )
            ;; Create new shareholder record
            (map-set farm-shareholders
              { shareholder: recipient, farm-id: farm-id }
              {
                total-shares: shares,
                investment-amount: payment,
                join-date: current-time,
                voting-power: shares,
                dividend-balance: u0,
                governance-participation: u0
              }
            )
          )
          
          (ok token-id)
        )
      ERR-INVALID-FARM
    )
  )
)

;; Transfer farm shares to another owner
(define-public (transfer-shares (token-id uint) (new-owner principal))
  (let
    (
      (current-owner tx-sender)
    )
    ;; Check token exists and ownership
    (match (map-get? farm-share-tokens { token-id: token-id })
      token-info
        (begin
          (asserts! (is-eq current-owner (get owner token-info)) ERR-UNAUTHORIZED)
          (asserts! (not (get transfer-restrictions token-info)) ERR-TRANSFER-FAILED)
          (asserts! (<= (get locked-until token-info) burn-block-height) ERR-TRANSFER-FAILED)
          
          ;; Update token ownership
          (map-set farm-share-tokens
            { token-id: token-id }
            (merge token-info {
              owner: new-owner
            })
          )
          
          ;; Update ownership tracking
          (match (map-get? token-ownership { token-id: token-id })
            ownership-info
              (map-set token-ownership
                { token-id: token-id }
                (merge ownership-info {
                  current-owner: new-owner,
                  previous-owner: (some current-owner),
                  transfer-history-count: (+ (get transfer-history-count ownership-info) u1),
                  last-transfer-date: burn-block-height
                })
              )
            false
          )
          
          ;; Update shareholder records
          (let
            (
              (farm-id (get farm-id token-info))
              (shares (get shares token-info))
            )
            ;; Decrease old owner's shares
            (match (map-get? farm-shareholders { shareholder: current-owner, farm-id: farm-id })
              old-shareholder
                (if (> (get total-shares old-shareholder) shares)
                  (map-set farm-shareholders
                    { shareholder: current-owner, farm-id: farm-id }
                    (merge old-shareholder {
                      total-shares: (- (get total-shares old-shareholder) shares),
                      voting-power: (- (get voting-power old-shareholder) shares)
                    })
                  )
                  (map-delete farm-shareholders { shareholder: current-owner, farm-id: farm-id })
                )
              false
            )
            
            ;; Increase new owner's shares
            (match (map-get? farm-shareholders { shareholder: new-owner, farm-id: farm-id })
              new-shareholder
                (map-set farm-shareholders
                  { shareholder: new-owner, farm-id: farm-id }
                  (merge new-shareholder {
                    total-shares: (+ (get total-shares new-shareholder) shares),
                    voting-power: (+ (get voting-power new-shareholder) shares)
                  })
                )
              ;; Create new shareholder record
              (map-set farm-shareholders
                { shareholder: new-owner, farm-id: farm-id }
                {
                  total-shares: shares,
                  investment-amount: u0, ;; Transfer doesn't count as new investment
                  join-date: burn-block-height,
                  voting-power: shares,
                  dividend-balance: u0,
                  governance-participation: u0
                }
              )
            )
          )
          
          (ok token-id)
        )
      ERR-NOT-FOUND
    )
  )
)

;; Create governance proposal
(define-public (create-proposal
    (farm-id uint)
    (proposal-type (string-ascii 20))
    (title (string-ascii 100))
    (description (string-ascii 500))
    (voting-period uint)
  )
  (let
    (
      (proposal-id (get-next-proposal-id))
      (proposer tx-sender)
      (voting-start burn-block-height)
      (voting-end (+ voting-start (if (>= voting-period MIN-VOTING-PERIOD) voting-period MIN-VOTING-PERIOD)))
    )
    ;; Validate inputs
    (asserts! (is-valid-proposal-type proposal-type) ERR-INVALID-PROPOSAL)
    (asserts! (> (len title) u0) ERR-INVALID-PROPOSAL)
    (asserts! (is-farm-active farm-id) ERR-INVALID-FARM)
    
    ;; Check if proposer has shares in the farm
    (match (map-get? farm-shareholders { shareholder: proposer, farm-id: farm-id })
      shareholder-info
        (begin
          ;; Require minimum shares to create proposal (1% of total)
          (match (map-get? farm-registry { farm-id: farm-id })
            farm-info
              (begin
                (asserts! (>= (get total-shares shareholder-info) (/ (get total-shares farm-info) u100))
                         ERR-MINIMUM-SHARES-REQUIRED)
                
                ;; Create proposal
                (map-set governance-proposals
                  { proposal-id: proposal-id }
                  {
                    farm-id: farm-id,
                    proposer: proposer,
                    proposal-type: proposal-type,
                    title: title,
                    description: description,
                    voting-start: voting-start,
                    voting-end: voting-end,
                    votes-for: u0,
                    votes-against: u0,
                    total-voting-power: (get issued-shares farm-info),
                    quorum-met: false,
                    status: VOTING-ACTIVE,
                    execution-data: none
                  }
                )
                
                (ok proposal-id)
              )
            ERR-INVALID-FARM
          )
        )
      ERR-UNAUTHORIZED
    )
  )
)

;; Vote on governance proposal
(define-public (vote-on-proposal (proposal-id uint) (vote bool))
  (let
    (
      (voter tx-sender)
    )
    ;; Check if proposal exists and voting is active
    (match (map-get? governance-proposals { proposal-id: proposal-id })
      proposal-info
        (begin
          (asserts! (is-voting-active (get voting-start proposal-info) (get voting-end proposal-info))
                   ERR-VOTING-CLOSED)
          
          ;; Check if already voted
          (asserts! (is-none (map-get? proposal-votes { proposal-id: proposal-id, voter: voter }))
                   ERR-ALREADY-VOTED)
          
          ;; Get voter's shares and voting power
          (match (map-get? farm-shareholders 
                  { shareholder: voter, farm-id: (get farm-id proposal-info) })
            shareholder-info
              (let
                (
                  (voting-power (get voting-power shareholder-info))
                )
                (asserts! (> voting-power u0) ERR-UNAUTHORIZED)
                
                ;; Record vote
                (map-set proposal-votes
                  { proposal-id: proposal-id, voter: voter }
                  {
                    vote: vote,
                    voting-power: voting-power,
                    vote-timestamp: burn-block-height
                  }
                )
                
                ;; Update proposal vote counts
                (if vote
                  (map-set governance-proposals
                    { proposal-id: proposal-id }
                    (merge proposal-info {
                      votes-for: (+ (get votes-for proposal-info) voting-power)
                    })
                  )
                  (map-set governance-proposals
                    { proposal-id: proposal-id }
                    (merge proposal-info {
                      votes-against: (+ (get votes-against proposal-info) voting-power)
                    })
                  )
                )
                
                ;; Update shareholder governance participation
                (map-set farm-shareholders
                  { shareholder: voter, farm-id: (get farm-id proposal-info) }
                  (merge shareholder-info {
                    governance-participation: (+ (get governance-participation shareholder-info) u1)
                  })
                )
                
                (ok proposal-id)
              )
            ERR-UNAUTHORIZED
          )
        )
      ERR-NOT-FOUND
    )
  )
)

;; Distribute dividends to farm shareholders
(define-public (distribute-dividends
    (farm-id uint)
    (total-amount uint)
    (source-type (string-ascii 50))
  )
  (let
    (
      (distribution-id (get-next-distribution-id))
      (distributor tx-sender)
    )
    ;; Validate inputs
    (asserts! (> total-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (is-farm-active farm-id) ERR-INVALID-FARM)
    
    ;; Check if distributor is farm operator or admin
    (match (map-get? farm-registry { farm-id: farm-id })
      farm-info
        (begin
          (asserts! (or (is-eq distributor (get farm-operator farm-info)) (is-contract-admin))
                   ERR-UNAUTHORIZED)
          
          (let
            (
              (issued-shares (get issued-shares farm-info))
              (per-share-amount (if (> issued-shares u0) (/ total-amount issued-shares) u0))
            )
            (asserts! (> issued-shares u0) ERR-INSUFFICIENT-SHARES)
            
            ;; Record distribution
            (map-set dividend-distributions
              { distribution-id: distribution-id }
              {
                farm-id: farm-id,
                total-amount: total-amount,
                per-share-amount: per-share-amount,
                distribution-date: burn-block-height,
                source-type: source-type,
                processed-shareholders: u0,
                total-shareholders: u0 ;; Will be calculated during distribution
              }
            )
            
            ;; Update farm dividend pool
            (map-set farm-registry
              { farm-id: farm-id }
              (merge farm-info {
                dividend-pool: (+ (get dividend-pool farm-info) total-amount)
              })
            )
            
            (ok distribution-id)
          )
        )
      ERR-INVALID-FARM
    )
  )
)

;; Claim dividends for a shareholder
(define-public (claim-dividends (distribution-id uint))
  (let
    (
      (claimant tx-sender)
    )
    ;; Check if distribution exists
    (match (map-get? dividend-distributions { distribution-id: distribution-id })
      distribution-info
        (begin
          ;; Check if already claimed
          (asserts! (is-none (map-get? shareholder-dividends 
                              { shareholder: claimant, distribution-id: distribution-id }))
                   ERR-ALREADY-EXISTS)
          
          ;; Get shareholder info at time of distribution
          (match (map-get? farm-shareholders 
                  { shareholder: claimant, farm-id: (get farm-id distribution-info) })
            shareholder-info
              (let
                (
                  (shares (get total-shares shareholder-info))
                  (dividend-amount (* shares (get per-share-amount distribution-info)))
                )
                (asserts! (> dividend-amount u0) ERR-NO-DIVIDENDS)
                
                ;; Record dividend claim
                (map-set shareholder-dividends
                  { shareholder: claimant, distribution-id: distribution-id }
                  {
                    amount-earned: dividend-amount,
                    claimed: true,
                    claim-date: (some burn-block-height),
                    shares-at-distribution: shares
                  }
                )
                
                ;; Update shareholder dividend balance
                (map-set farm-shareholders
                  { shareholder: claimant, farm-id: (get farm-id distribution-info) }
                  (merge shareholder-info {
                    dividend-balance: (+ (get dividend-balance shareholder-info) dividend-amount)
                  })
                )
                
                (ok dividend-amount)
              )
            ERR-UNAUTHORIZED
          )
        )
      ERR-NOT-FOUND
    )
  )
)

;; Burn farm shares (reduce total supply)
(define-public (burn-shares (token-id uint))
  (let
    (
      (burner tx-sender)
    )
    ;; Check token ownership
    (match (map-get? farm-share-tokens { token-id: token-id })
      token-info
        (begin
          (asserts! (is-eq burner (get owner token-info)) ERR-UNAUTHORIZED)
          
          ;; Remove token
          (map-delete farm-share-tokens { token-id: token-id })
          (map-delete token-ownership { token-id: token-id })
          
          ;; Update farm registry
          (match (map-get? farm-registry { farm-id: (get farm-id token-info) })
            farm-info
              (map-set farm-registry
                { farm-id: (get farm-id token-info) }
                (merge farm-info {
                  issued-shares: (- (get issued-shares farm-info) (get shares token-info))
                })
              )
            false
          )
          
          ;; Update shareholder record
          (match (map-get? farm-shareholders 
                  { shareholder: burner, farm-id: (get farm-id token-info) })
            shareholder-info
              (let
                (
                  (remaining-shares (- (get total-shares shareholder-info) (get shares token-info)))
                )
                (if (> remaining-shares u0)
                  (map-set farm-shareholders
                    { shareholder: burner, farm-id: (get farm-id token-info) }
                    (merge shareholder-info {
                      total-shares: remaining-shares,
                      voting-power: remaining-shares
                    })
                  )
                  (map-delete farm-shareholders 
                    { shareholder: burner, farm-id: (get farm-id token-info) })
                )
              )
            false
          )
          
          (ok (get shares token-info))
        )
      ERR-NOT-FOUND
    )
  )
)

;; Read-only Functions

;; Get farm share token details
(define-read-only (get-share-details (token-id uint))
  (map-get? farm-share-tokens { token-id: token-id })
)

;; Get farm registry information
(define-read-only (get-farm-details (farm-id uint))
  (map-get? farm-registry { farm-id: farm-id })
)

;; Get shareholder information
(define-read-only (get-shareholder-info (shareholder principal) (farm-id uint))
  (map-get? farm-shareholders { shareholder: shareholder, farm-id: farm-id })
)

;; Get governance proposal details
(define-read-only (get-proposal-details (proposal-id uint))
  (map-get? governance-proposals { proposal-id: proposal-id })
)

;; Get dividend distribution details
(define-read-only (get-distribution-details (distribution-id uint))
  (map-get? dividend-distributions { distribution-id: distribution-id })
)

;; Get shareholder dividend information
(define-read-only (get-dividend-info (shareholder principal) (distribution-id uint))
  (map-get? shareholder-dividends { shareholder: shareholder, distribution-id: distribution-id })
)

;; Get token ownership information
(define-read-only (get-token-ownership (token-id uint))
  (map-get? token-ownership { token-id: token-id })
)

;; Get farm performance metrics
(define-read-only (get-farm-performance (farm-id uint) (period uint))
  (map-get? farm-performance { farm-id: farm-id, period: period })
)

;; Calculate total dividend balance for a shareholder across all farms
(define-read-only (get-total-dividend-balance (shareholder principal))
  ;; In a full implementation, this would iterate through all farms
  ;; For now, return success with placeholder logic
  (ok u0)
)

;; Get voting power for a shareholder in a specific farm
(define-read-only (get-voting-power (shareholder principal) (farm-id uint))
  (match (map-get? farm-shareholders { shareholder: shareholder, farm-id: farm-id })
    shareholder-info (ok (get voting-power shareholder-info))
    (ok u0)
  )
)

;; Administrative Functions

;; Transfer admin privileges
(define-public (transfer-admin (new-admin principal))
  (begin
    (asserts! (is-contract-admin) ERR-UNAUTHORIZED)
    (var-set contract-admin new-admin)
    (ok new-admin)
  )
)

;; Update platform fee percentage (admin only)
(define-public (update-platform-fee (new-fee-percentage uint))
  (begin
    (asserts! (is-contract-admin) ERR-UNAUTHORIZED)
    (asserts! (<= new-fee-percentage u1000) ERR-INVALID-AMOUNT) ;; Max 10%
    (var-set platform-fee-percentage new-fee-percentage)
    (ok new-fee-percentage)
  )
)
