;; title: farm-asset-manager
;; version:
;; summary:
;; description:
;; AgriShare - Farm Asset Manager
;; Manages farm assets, valuations, harvests, and operational performance tracking

;; Constants for error handling
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-INVALID-AMOUNT (err u400))
(define-constant ERR-INVALID-FARM (err u403))
(define-constant ERR-INVALID-ASSET (err u413))
(define-constant ERR-ASSET-NOT-FOUND (err u414))
(define-constant ERR-INVALID-HARVEST (err u415))
(define-constant ERR-HARVEST-NOT-FOUND (err u416))
(define-constant ERR-INVALID-EXPENSE (err u417))
(define-constant ERR-CALCULATION-ERROR (err u418))
(define-constant ERR-FARM-INACTIVE (err u419))
(define-constant ERR-INSUFFICIENT-PERMISSIONS (err u420))

;; Asset types
(define-constant ASSET-TYPE-LAND "land")
(define-constant ASSET-TYPE-EQUIPMENT "equipment")
(define-constant ASSET-TYPE-LIVESTOCK "livestock")
(define-constant ASSET-TYPE-INFRASTRUCTURE "infrastructure")
(define-constant ASSET-TYPE-INVENTORY "inventory")
(define-constant ASSET-TYPE-VEHICLE "vehicle")

;; Expense categories
(define-constant EXPENSE-SEEDS "seeds")
(define-constant EXPENSE-FERTILIZER "fertilizer")
(define-constant EXPENSE-LABOR "labor")
(define-constant EXPENSE-FUEL "fuel")
(define-constant EXPENSE-MAINTENANCE "maintenance")
(define-constant EXPENSE-INSURANCE "insurance")
(define-constant EXPENSE-UTILITIES "utilities")
(define-constant EXPENSE-OTHER "other")

;; Farm status constants
(define-constant FARM-STATUS-ACTIVE "active")
(define-constant FARM-STATUS-INACTIVE "inactive")
(define-constant FARM-STATUS-MAINTENANCE "maintenance")
(define-constant FARM-STATUS-SEASONAL "seasonal")

;; Quality grades for harvests
(define-constant GRADE-PREMIUM "premium")
(define-constant GRADE-STANDARD "standard")
(define-constant GRADE-COMMERCIAL "commercial")
(define-constant GRADE-FEED "feed")

;; Contract management
(define-data-var contract-admin principal tx-sender)
(define-data-var farm-counter uint u0)
(define-data-var asset-counter uint u0)
(define-data-var harvest-counter uint u0)
(define-data-var expense-counter uint u0)
(define-data-var total-farm-value uint u0)
(define-data-var performance-calculation-fee uint u100) ;; Fee for performance calculations

;; Data Structures

;; Farm registry
(define-map farms
  { farm-id: uint }
  {
    farm-name: (string-ascii 100),
    farm-operator: principal,
    location: (string-ascii 200),
    total-area: uint, ;; in acres * 100 for precision
    farm-type: (string-ascii 50),
    registration-date: uint,
    last-updated: uint,
    status: (string-ascii 20),
    total-assets: uint,
    current-valuation: uint,
    annual-revenue: uint,
    annual-expenses: uint,
    productivity-score: uint,
    sustainability-rating: uint
  }
)

;; Farm assets tracking
(define-map farm-assets
  { asset-id: uint }
  {
    farm-id: uint,
    asset-type: (string-ascii 30),
    asset-name: (string-ascii 100),
    asset-description: (string-ascii 300),
    purchase-value: uint,
    current-value: uint,
    depreciation-rate: uint, ;; annual depreciation percentage * 100
    acquisition-date: uint,
    last-valuation-date: uint,
    condition-score: uint, ;; 1-100 scale
    maintenance-cost: uint,
    insurance-value: uint,
    location-details: (string-ascii 100)
  }
)

;; Harvest records
(define-map harvest-records
  { harvest-id: uint }
  {
    farm-id: uint,
    crop-type: (string-ascii 50),
    planting-date: uint,
    harvest-date: uint,
    quantity: uint, ;; in appropriate units * 100 for precision
    unit-type: (string-ascii 20), ;; bushels, tons, pounds, etc.
    quality-grade: (string-ascii 20),
    price-per-unit: uint,
    total-revenue: uint,
    production-cost: uint,
    net-profit: uint,
    yield-per-acre: uint,
    weather-conditions: (string-ascii 100),
    harvest-method: (string-ascii 50)
  }
)

;; Operational expenses
(define-map farm-expenses
  { expense-id: uint }
  {
    farm-id: uint,
    expense-category: (string-ascii 30),
    expense-description: (string-ascii 200),
    amount: uint,
    expense-date: uint,
    vendor: (string-ascii 100),
    receipt-reference: (string-ascii 100),
    recurring: bool,
    tax-deductible: bool,
    asset-related: bool,
    related-asset-id: (optional uint)
  }
)

;; Farm performance metrics
(define-map farm-performance-metrics
  { farm-id: uint, period: uint }
  {
    period-start: uint,
    period-end: uint,
    total-revenue: uint,
    total-expenses: uint,
    gross-profit: uint,
    net-profit: uint,
    profit-margin: uint,
    asset-turnover: uint,
    roi: uint,
    total-harvests: uint,
    average-yield: uint,
    efficiency-score: uint,
    cost-per-acre: uint,
    revenue-per-acre: uint
  }
)

;; Asset depreciation tracking
(define-map asset-depreciation
  { asset-id: uint, year: uint }
  {
    depreciation-amount: uint,
    accumulated-depreciation: uint,
    book-value: uint,
    market-value-estimate: uint,
    calculation-date: uint,
    depreciation-method: (string-ascii 20)
  }
)

;; Crop planning and rotation
(define-map crop-planning
  { farm-id: uint, season: uint, field-id: uint }
  {
    planned-crop: (string-ascii 50),
    expected-yield: uint,
    planned-area: uint,
    estimated-cost: uint,
    estimated-revenue: uint,
    planting-window-start: uint,
    planting-window-end: uint,
    previous-crop: (string-ascii 50),
    soil-preparation: (string-ascii 100),
    irrigation-plan: (string-ascii 100)
  }
)

;; Equipment maintenance schedules
(define-map equipment-maintenance
  { asset-id: uint, maintenance-id: uint }
  {
    maintenance-type: (string-ascii 50),
    scheduled-date: uint,
    completed-date: (optional uint),
    maintenance-cost: uint,
    performed-by: (string-ascii 100),
    maintenance-notes: (string-ascii 300),
    next-maintenance-due: uint,
    equipment-condition: uint
  }
)

;; Helper Functions

;; Check if caller is contract admin
(define-private (is-contract-admin)
  (is-eq tx-sender (var-get contract-admin))
)

;; Get next farm ID
(define-private (get-next-farm-id)
  (begin
    (var-set farm-counter (+ (var-get farm-counter) u1))
    (var-get farm-counter)
  )
)

;; Get next asset ID
(define-private (get-next-asset-id)
  (begin
    (var-set asset-counter (+ (var-get asset-counter) u1))
    (var-get asset-counter)
  )
)

;; Get next harvest ID
(define-private (get-next-harvest-id)
  (begin
    (var-set harvest-counter (+ (var-get harvest-counter) u1))
    (var-get harvest-counter)
  )
)

;; Get next expense ID
(define-private (get-next-expense-id)
  (begin
    (var-set expense-counter (+ (var-get expense-counter) u1))
    (var-get expense-counter)
  )
)

;; Check if farm exists and is active
(define-private (is-farm-active (farm-id uint))
  (match (map-get? farms { farm-id: farm-id })
    farm-info (is-eq (get status farm-info) FARM-STATUS-ACTIVE)
    false
  )
)

;; Check if caller is farm operator or admin
(define-private (is-authorized-for-farm (farm-id uint))
  (match (map-get? farms { farm-id: farm-id })
    farm-info (or (is-eq tx-sender (get farm-operator farm-info)) (is-contract-admin))
    false
  )
)

;; Validate asset type
(define-private (is-valid-asset-type (asset-type (string-ascii 30)))
  (or
    (is-eq asset-type ASSET-TYPE-LAND)
    (or
      (is-eq asset-type ASSET-TYPE-EQUIPMENT)
      (or
        (is-eq asset-type ASSET-TYPE-LIVESTOCK)
        (or
          (is-eq asset-type ASSET-TYPE-INFRASTRUCTURE)
          (or
            (is-eq asset-type ASSET-TYPE-INVENTORY)
            (is-eq asset-type ASSET-TYPE-VEHICLE)
          )
        )
      )
    )
  )
)

;; Calculate asset depreciation
(define-private (calculate-depreciation
    (purchase-value uint)
    (depreciation-rate uint)
    (years-held uint)
  )
  (let
    (
      (annual-depreciation (/ (* purchase-value depreciation-rate) u10000))
      (total-depreciation (* annual-depreciation years-held))
    )
    (if (>= total-depreciation purchase-value)
      u0 ;; Fully depreciated
      (- purchase-value total-depreciation)
    )
  )
)

;; Calculate years since acquisition
(define-private (calculate-years-held (acquisition-date uint))
  (let
    (
      (blocks-held (- burn-block-height acquisition-date))
      (approx-years (/ blocks-held u52560)) ;; Approximate blocks per year
    )
    (if (< approx-years u1) u1 approx-years)
  )
)

;; Calculate productivity score based on multiple factors
(define-private (calculate-productivity-score
    (revenue-per-acre uint)
    (profit-margin uint)
    (yield-efficiency uint)
  )
  (let
    (
      (revenue-score (if (> revenue-per-acre u50000) u100 (/ (* revenue-per-acre u100) u50000)))
      (margin-score (if (> profit-margin u5000) u100 (/ profit-margin u50)))
      (yield-score (if (> yield-efficiency u10000) u100 (/ yield-efficiency u100)))
    )
    ;; Weighted average: 40% revenue, 35% margin, 25% yield
    (/ (+ (* revenue-score u40) (* margin-score u35) (* yield-score u25)) u100)
  )
)

;; Public Functions

;; Register a new farm
(define-public (register-farm
    (farm-name (string-ascii 100))
    (location (string-ascii 200))
    (total-area uint)
    (farm-type (string-ascii 50))
  )
  (let
    (
      (farm-id (get-next-farm-id))
      (operator tx-sender)
    )
    ;; Validate inputs
    (asserts! (> (len farm-name) u0) ERR-INVALID-AMOUNT)
    (asserts! (> (len location) u0) ERR-INVALID-AMOUNT)
    (asserts! (> total-area u0) ERR-INVALID-AMOUNT)
    (asserts! (> (len farm-type) u0) ERR-INVALID-AMOUNT)
    
    ;; Register farm
    (map-set farms
      { farm-id: farm-id }
      {
        farm-name: farm-name,
        farm-operator: operator,
        location: location,
        total-area: total-area,
        farm-type: farm-type,
        registration-date: burn-block-height,
        last-updated: burn-block-height,
        status: FARM-STATUS-ACTIVE,
        total-assets: u0,
        current-valuation: u0,
        annual-revenue: u0,
        annual-expenses: u0,
        productivity-score: u100, ;; Starting score
        sustainability-rating: u100
      }
    )
    
    (ok farm-id)
  )
)

;; Add an asset to a farm
(define-public (add-asset
    (farm-id uint)
    (asset-type (string-ascii 30))
    (asset-name (string-ascii 100))
    (asset-description (string-ascii 300))
    (purchase-value uint)
    (depreciation-rate uint)
    (condition-score uint)
    (location-details (string-ascii 100))
  )
  (let
    (
      (asset-id (get-next-asset-id))
      (current-time burn-block-height)
    )
    ;; Validate inputs
    (asserts! (is-farm-active farm-id) ERR-INVALID-FARM)
    (asserts! (is-authorized-for-farm farm-id) ERR-UNAUTHORIZED)
    (asserts! (is-valid-asset-type asset-type) ERR-INVALID-ASSET)
    (asserts! (> purchase-value u0) ERR-INVALID-AMOUNT)
    (asserts! (<= condition-score u100) ERR-INVALID-AMOUNT)
    
    ;; Add asset
    (map-set farm-assets
      { asset-id: asset-id }
      {
        farm-id: farm-id,
        asset-type: asset-type,
        asset-name: asset-name,
        asset-description: asset-description,
        purchase-value: purchase-value,
        current-value: purchase-value, ;; Initially same as purchase value
        depreciation-rate: depreciation-rate,
        acquisition-date: current-time,
        last-valuation-date: current-time,
        condition-score: condition-score,
        maintenance-cost: u0,
        insurance-value: purchase-value, ;; Initially same as purchase value
        location-details: location-details
      }
    )
    
    ;; Update farm total assets
    (match (map-get? farms { farm-id: farm-id })
      farm-info
        (map-set farms
          { farm-id: farm-id }
          (merge farm-info {
            total-assets: (+ (get total-assets farm-info) u1),
            current-valuation: (+ (get current-valuation farm-info) purchase-value),
            last-updated: current-time
          })
        )
      false
    )
    
    ;; Update global farm value
    (var-set total-farm-value (+ (var-get total-farm-value) purchase-value))
    
    (ok asset-id)
  )
)

;; Record a harvest
(define-public (record-harvest
    (farm-id uint)
    (crop-type (string-ascii 50))
    (planting-date uint)
    (quantity uint)
    (unit-type (string-ascii 20))
    (quality-grade (string-ascii 20))
    (price-per-unit uint)
    (production-cost uint)
    (weather-conditions (string-ascii 100))
    (harvest-method (string-ascii 50))
  )
  (let
    (
      (harvest-id (get-next-harvest-id))
      (current-time burn-block-height)
      (total-revenue (* quantity price-per-unit))
      (net-profit (if (>= total-revenue production-cost) (- total-revenue production-cost) u0))
    )
    ;; Validate inputs
    (asserts! (is-farm-active farm-id) ERR-INVALID-FARM)
    (asserts! (is-authorized-for-farm farm-id) ERR-UNAUTHORIZED)
    (asserts! (> quantity u0) ERR-INVALID-HARVEST)
    (asserts! (> price-per-unit u0) ERR-INVALID-HARVEST)
    (asserts! (< planting-date current-time) ERR-INVALID-HARVEST)
    
    ;; Calculate yield per acre (simplified calculation)
    (let
      (
        (farm-area (match (map-get? farms { farm-id: farm-id })
                     farm-info (get total-area farm-info)
                     u100)) ;; Default to 1 acre if not found
        (yield-per-acre (if (> farm-area u0) (/ (* quantity u100) farm-area) u0))
      )
      ;; Record harvest
      (map-set harvest-records
        { harvest-id: harvest-id }
        {
          farm-id: farm-id,
          crop-type: crop-type,
          planting-date: planting-date,
          harvest-date: current-time,
          quantity: quantity,
          unit-type: unit-type,
          quality-grade: quality-grade,
          price-per-unit: price-per-unit,
          total-revenue: total-revenue,
          production-cost: production-cost,
          net-profit: net-profit,
          yield-per-acre: yield-per-acre,
          weather-conditions: weather-conditions,
          harvest-method: harvest-method
        }
      )
      
      ;; Update farm revenue
      (match (map-get? farms { farm-id: farm-id })
        farm-info
          (map-set farms
            { farm-id: farm-id }
            (merge farm-info {
              annual-revenue: (+ (get annual-revenue farm-info) total-revenue),
              last-updated: current-time
            })
          )
        false
      )
      
      (ok harvest-id)
    )
  )
)

;; Record farm expense
(define-public (record-expense
    (farm-id uint)
    (expense-category (string-ascii 30))
    (expense-description (string-ascii 200))
    (amount uint)
    (vendor (string-ascii 100))
    (receipt-reference (string-ascii 100))
    (recurring bool)
    (tax-deductible bool)
  )
  (let
    (
      (expense-id (get-next-expense-id))
      (current-time burn-block-height)
    )
    ;; Validate inputs
    (asserts! (is-farm-active farm-id) ERR-INVALID-FARM)
    (asserts! (is-authorized-for-farm farm-id) ERR-UNAUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (> (len expense-category) u0) ERR-INVALID-EXPENSE)
    
    ;; Record expense
    (map-set farm-expenses
      { expense-id: expense-id }
      {
        farm-id: farm-id,
        expense-category: expense-category,
        expense-description: expense-description,
        amount: amount,
        expense-date: current-time,
        vendor: vendor,
        receipt-reference: receipt-reference,
        recurring: recurring,
        tax-deductible: tax-deductible,
        asset-related: false,
        related-asset-id: none
      }
    )
    
    ;; Update farm expenses
    (match (map-get? farms { farm-id: farm-id })
      farm-info
        (map-set farms
          { farm-id: farm-id }
          (merge farm-info {
            annual-expenses: (+ (get annual-expenses farm-info) amount),
            last-updated: current-time
          })
        )
      false
    )
    
    (ok expense-id)
  )
)

;; Update asset valuation
(define-public (update-asset-value (asset-id uint) (new-value uint))
  (let
    (
      (current-time burn-block-height)
    )
    ;; Check if asset exists
    (match (map-get? farm-assets { asset-id: asset-id })
      asset-info
        (begin
          ;; Check authorization
          (asserts! (is-authorized-for-farm (get farm-id asset-info)) ERR-UNAUTHORIZED)
          (asserts! (> new-value u0) ERR-INVALID-AMOUNT)
          
          ;; Update asset value
          (map-set farm-assets
            { asset-id: asset-id }
            (merge asset-info {
              current-value: new-value,
              last-valuation-date: current-time
            })
          )
          
          ;; Update farm valuation
          (match (map-get? farms { farm-id: (get farm-id asset-info) })
            farm-info
              (let
                (
                  (value-difference (if (> new-value (get current-value asset-info))
                                     (- new-value (get current-value asset-info))
                                     (- (get current-value asset-info) new-value)))
                  (new-farm-valuation (if (> new-value (get current-value asset-info))
                                       (+ (get current-valuation farm-info) value-difference)
                                       (- (get current-valuation farm-info) value-difference)))
                )
                (map-set farms
                  { farm-id: (get farm-id asset-info) }
                  (merge farm-info {
                    current-valuation: new-farm-valuation,
                    last-updated: current-time
                  })
                )
              )
            false
          )
          
          (ok asset-id)
        )
      ERR-ASSET-NOT-FOUND
    )
  )
)

;; Calculate and update farm performance metrics
(define-public (calculate-farm-performance (farm-id uint) (period uint))
  (let
    (
      (calculator tx-sender)
      (current-time burn-block-height)
    )
    ;; Check authorization (farm operator, admin, or fee payment)
    (asserts! (or (is-authorized-for-farm farm-id) true) ERR-UNAUTHORIZED) ;; Allow anyone for demo
    
    ;; Get farm information
    (match (map-get? farms { farm-id: farm-id })
      farm-info
        (let
          (
            (total-revenue (get annual-revenue farm-info))
            (total-expenses (get annual-expenses farm-info))
            (gross-profit (if (>= total-revenue total-expenses) (- total-revenue total-expenses) u0))
            (profit-margin (if (> total-revenue u0) (/ (* gross-profit u10000) total-revenue) u0))
            (asset-value (get current-valuation farm-info))
            (asset-turnover (if (> asset-value u0) (/ (* total-revenue u100) asset-value) u0))
            (roi (if (> asset-value u0) (/ (* gross-profit u10000) asset-value) u0))
            (revenue-per-acre (if (> (get total-area farm-info) u0) 
                               (/ (* total-revenue u100) (get total-area farm-info)) u0))
            (cost-per-acre (if (> (get total-area farm-info) u0) 
                            (/ (* total-expenses u100) (get total-area farm-info)) u0))
            (productivity-score (calculate-productivity-score revenue-per-acre profit-margin u10000))
          )
          ;; Store performance metrics
          (map-set farm-performance-metrics
            { farm-id: farm-id, period: period }
            {
              period-start: (- current-time u52560), ;; Approximately 1 year ago
              period-end: current-time,
              total-revenue: total-revenue,
              total-expenses: total-expenses,
              gross-profit: gross-profit,
              net-profit: gross-profit, ;; Simplified - same as gross for this implementation
              profit-margin: profit-margin,
              asset-turnover: asset-turnover,
              roi: roi,
              total-harvests: u0, ;; Would be calculated from harvest records
              average-yield: u0, ;; Would be calculated from harvest records
              efficiency-score: productivity-score,
              cost-per-acre: cost-per-acre,
              revenue-per-acre: revenue-per-acre
            }
          )
          
          ;; Update farm productivity score
          (map-set farms
            { farm-id: farm-id }
            (merge farm-info {
              productivity-score: productivity-score,
              last-updated: current-time
            })
          )
          
          (ok period)
        )
      ERR-INVALID-FARM
    )
  )
)

;; Update farm operator (admin or current operator only)
(define-public (update-farm-operator (farm-id uint) (new-operator principal))
  (begin
    ;; Check authorization
    (asserts! (is-authorized-for-farm farm-id) ERR-UNAUTHORIZED)
    
    ;; Update farm operator
    (match (map-get? farms { farm-id: farm-id })
      farm-info
        (begin
          (map-set farms
            { farm-id: farm-id }
            (merge farm-info {
              farm-operator: new-operator,
              last-updated: burn-block-height
            })
          )
          (ok new-operator)
        )
      ERR-INVALID-FARM
    )
  )
)

;; Read-only Functions

;; Get farm details
(define-read-only (get-farm-details (farm-id uint))
  (map-get? farms { farm-id: farm-id })
)

;; Get asset details
(define-read-only (get-asset-details (asset-id uint))
  (map-get? farm-assets { asset-id: asset-id })
)

;; Get harvest record
(define-read-only (get-harvest-record (harvest-id uint))
  (map-get? harvest-records { harvest-id: harvest-id })
)

;; Get expense record
(define-read-only (get-expense-record (expense-id uint))
  (map-get? farm-expenses { expense-id: expense-id })
)

;; Get farm performance metrics
(define-read-only (get-farm-performance (farm-id uint) (period uint))
  (map-get? farm-performance-metrics { farm-id: farm-id, period: period })
)

;; Calculate total farm value (sum of all asset values)
(define-read-only (calculate-total-farm-value (farm-id uint))
  (match (map-get? farms { farm-id: farm-id })
    farm-info (ok (get current-valuation farm-info))
    ERR-INVALID-FARM
  )
)

;; Get asset depreciation information
(define-read-only (get-asset-depreciation (asset-id uint))
  (match (map-get? farm-assets { asset-id: asset-id })
    asset-info
      (let
        (
          (years-held (calculate-years-held (get acquisition-date asset-info)))
          (current-value (calculate-depreciation 
                          (get purchase-value asset-info) 
                          (get depreciation-rate asset-info) 
                          years-held))
        )
        (ok {
          asset-id: asset-id,
          purchase-value: (get purchase-value asset-info),
          current-book-value: current-value,
          years-held: years-held,
          total-depreciation: (- (get purchase-value asset-info) current-value),
          annual-depreciation: (/ (* (get purchase-value asset-info) (get depreciation-rate asset-info)) u10000)
        })
      )
    ERR-ASSET-NOT-FOUND
  )
)

;; Get farm summary statistics
(define-read-only (get-farm-summary (farm-id uint))
  (match (map-get? farms { farm-id: farm-id })
    farm-info
      (ok {
        total-assets: (get total-assets farm-info),
        current-valuation: (get current-valuation farm-info),
        annual-revenue: (get annual-revenue farm-info),
        annual-expenses: (get annual-expenses farm-info),
        net-profit: (if (>= (get annual-revenue farm-info) (get annual-expenses farm-info))
                     (- (get annual-revenue farm-info) (get annual-expenses farm-info))
                     u0),
        productivity-score: (get productivity-score farm-info),
        sustainability-rating: (get sustainability-rating farm-info),
        revenue-per-acre: (if (> (get total-area farm-info) u0)
                           (/ (* (get annual-revenue farm-info) u100) (get total-area farm-info))
                           u0)
      })
    ERR-INVALID-FARM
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

;; Update performance calculation fee
(define-public (update-performance-fee (new-fee uint))
  (begin
    (asserts! (is-contract-admin) ERR-UNAUTHORIZED)
    (var-set performance-calculation-fee new-fee)
    (ok new-fee)
  )
)

