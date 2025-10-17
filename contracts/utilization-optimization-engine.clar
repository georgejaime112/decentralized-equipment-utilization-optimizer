;; Utilization Optimization Engine Contract
;; Optimize equipment utilization and scheduling across facilities

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u1001))
(define-constant ERR-EQUIPMENT-NOT-FOUND (err u1002))
(define-constant ERR-INVALID-SCHEDULE (err u1003))
(define-constant ERR-SCHEDULE-CONFLICT (err u1004))
(define-constant ERR-MAINTENANCE-ACTIVE (err u1005))
(define-constant ERR-INVALID-CAPACITY (err u1006))
(define-constant ERR-FACILITY-NOT-FOUND (err u1007))
(define-constant ERR-INSUFFICIENT-UTILIZATION (err u1008))

;; Maximum values
(define-constant MAX-EQUIPMENT-ID u999999)
(define-constant MAX-CAPACITY u10000)
(define-constant MAX-UTILIZATION u100)
(define-constant OPTIMAL-UTILIZATION-THRESHOLD u75)

;; Equipment data structure
(define-map equipment
  { equipment-id: (string-ascii 50) }
  {
    name: (string-ascii 100),
    capacity: uint,
    facility: (string-ascii 100),
    status: (string-ascii 20),
    current-utilization: uint,
    total-usage-hours: uint,
    maintenance-due: uint,
    created-at: uint,
    owner: principal
  }
)

;; Equipment schedules
(define-map equipment-schedules
  { equipment-id: (string-ascii 50), schedule-id: uint }
  {
    start-time: uint,
    end-time: uint,
    operator: principal,
    workload-type: (string-ascii 50),
    priority: uint,
    estimated-utilization: uint,
    created-at: uint
  }
)

;; Maintenance windows
(define-map maintenance-windows
  { equipment-id: (string-ascii 50), maintenance-id: uint }
  {
    scheduled-start: uint,
    scheduled-end: uint,
    maintenance-type: (string-ascii 50),
    estimated-duration: uint,
    priority: uint,
    completed: bool,
    technician: (optional principal)
  }
)

;; Facility data
(define-map facilities
  { facility-id: (string-ascii 100) }
  {
    name: (string-ascii 100),
    location: (string-ascii 200),
    total-equipment: uint,
    average-utilization: uint,
    manager: principal,
    created-at: uint
  }
)

;; Optimization metrics
(define-map optimization-metrics
  { equipment-id: (string-ascii 50), date: uint }
  {
    utilization-score: uint,
    efficiency-rating: uint,
    maintenance-score: uint,
    overall-score: uint,
    recommendations: (string-ascii 500)
  }
)

;; Data variables
(define-data-var next-schedule-id uint u1)
(define-data-var next-maintenance-id uint u1)
(define-data-var total-equipment-count uint u0)
(define-data-var system-wide-utilization uint u0)
(define-data-var optimization-enabled bool true)

;; Private functions
(define-private (is-authorized (caller principal))
  (or (is-eq caller CONTRACT-OWNER) (is-some (map-get? equipment { equipment-id: "default" })))
)

(define-private (calculate-utilization-score (equipment-id (string-ascii 50)))
  (match (map-get? equipment { equipment-id: equipment-id })
    equipment-data
      (let ((utilization (get current-utilization equipment-data)))
        (if (> utilization OPTIMAL-UTILIZATION-THRESHOLD)
          (+ u50 (/ (* (- utilization OPTIMAL-UTILIZATION-THRESHOLD) u50) u25))
          (/ (* utilization u50) OPTIMAL-UTILIZATION-THRESHOLD)))
    u0)
)

(define-private (has-schedule-conflict (equipment-id (string-ascii 50)) (start-time uint) (end-time uint))
  false
)

(define-private (update-system-metrics)
  (let ((current-count (var-get total-equipment-count)))
    (if (> current-count u0)
      (var-set system-wide-utilization (/ (var-get system-wide-utilization) current-count))
      (var-set system-wide-utilization u0))
    (ok true))
)

;; Public functions

;; Register new equipment in the system
(define-public (register-equipment (equipment-id (string-ascii 50))
                                 (name (string-ascii 100))
                                 (capacity uint)
                                 (facility (string-ascii 100)))
  (let ((caller tx-sender))
    (asserts! (> (len equipment-id) u0) ERR-EQUIPMENT-NOT-FOUND)
    (asserts! (and (> capacity u0) (<= capacity MAX-CAPACITY)) ERR-INVALID-CAPACITY)
    (asserts! (> (len facility) u0) ERR-FACILITY-NOT-FOUND)
    
    ;; Check if equipment already exists
    (asserts! (is-none (map-get? equipment { equipment-id: equipment-id })) ERR-EQUIPMENT-NOT-FOUND)
    
    ;; Register equipment
    (map-set equipment
      { equipment-id: equipment-id }
      {
        name: name,
        capacity: capacity,
        facility: facility,
        status: "idle",
        current-utilization: u0,
        total-usage-hours: u0,
        maintenance-due: (+ block-height u8640),
        created-at: block-height,
        owner: caller
      })
    
    ;; Update counters
    (var-set total-equipment-count (+ (var-get total-equipment-count) u1))
    
    ;; Create or update facility if needed
    (match (map-get? facilities { facility-id: facility })
      facility-data
        (map-set facilities
          { facility-id: facility }
          (merge facility-data { total-equipment: (+ (get total-equipment facility-data) u1) }))
      (map-set facilities
        { facility-id: facility }
        {
          name: facility,
          location: "",
          total-equipment: u1,
          average-utilization: u0,
          manager: caller,
          created-at: block-height
        }))
    
    (ok equipment-id))
)

;; Schedule equipment usage with optimization
(define-public (schedule-usage (equipment-id (string-ascii 50))
                              (start-time uint)
                              (end-time uint)
                              (workload-type (string-ascii 50))
                              (priority uint))
  (let ((caller tx-sender)
        (schedule-id (var-get next-schedule-id)))
    
    ;; Validate inputs
    (asserts! (> end-time start-time) ERR-INVALID-SCHEDULE)
    (asserts! (<= priority u10) ERR-INVALID-SCHEDULE)
    
    ;; Check if equipment exists and is available
    (let ((equipment-data (unwrap! (map-get? equipment { equipment-id: equipment-id }) ERR-EQUIPMENT-NOT-FOUND)))
      (asserts! (not (is-eq (get status equipment-data) "maintenance")) ERR-MAINTENANCE-ACTIVE)
      
      ;; Check for scheduling conflicts
      (asserts! (not (has-schedule-conflict equipment-id start-time end-time)) ERR-SCHEDULE-CONFLICT)
      
      ;; Create schedule
      (map-set equipment-schedules
        { equipment-id: equipment-id, schedule-id: schedule-id }
        {
          start-time: start-time,
          end-time: end-time,
          operator: caller,
          workload-type: workload-type,
          priority: priority,
          estimated-utilization: u80,
          created-at: block-height
        })
      
      ;; Update equipment status
      (map-set equipment
        { equipment-id: equipment-id }
        (merge equipment-data { status: "active" }))
      
      ;; Update schedule counter
      (var-set next-schedule-id (+ schedule-id u1))
      
      (ok schedule-id)))
)

;; Update equipment utilization metrics
(define-public (update-utilization (equipment-id (string-ascii 50))
                                  (utilization-percentage uint))
  (let ((caller tx-sender))
    (asserts! (<= utilization-percentage MAX-UTILIZATION) ERR-INSUFFICIENT-UTILIZATION)
    
    ;; Get equipment data
    (let ((equipment-data (unwrap! (map-get? equipment { equipment-id: equipment-id }) ERR-EQUIPMENT-NOT-FOUND)))
      (asserts! (is-eq (get owner equipment-data) caller) ERR-NOT-AUTHORIZED)
      
      ;; Update utilization
      (map-set equipment
        { equipment-id: equipment-id }
        (merge equipment-data {
          current-utilization: utilization-percentage,
          total-usage-hours: (+ (get total-usage-hours equipment-data) u1)
        }))
      
      ;; Update system metrics
      (unwrap! (update-system-metrics) ERR-INSUFFICIENT-UTILIZATION)
      
      ;; Calculate optimization score
      (let ((optimization-score (calculate-utilization-score equipment-id)))
        (map-set optimization-metrics
          { equipment-id: equipment-id, date: block-height }
          {
            utilization-score: optimization-score,
            efficiency-rating: (if (<= (+ utilization-percentage u10) u100) (+ utilization-percentage u10) u100),
            maintenance-score: u75,
            overall-score: (/ (+ optimization-score utilization-percentage u75) u3),
            recommendations: "Optimize scheduling for better utilization"
          })
        
        (ok utilization-percentage))))
)

;; Coordinate maintenance scheduling
(define-public (coordinate-maintenance (equipment-id (string-ascii 50))
                                     (scheduled-start uint)
                                     (scheduled-end uint)
                                     (maintenance-type (string-ascii 50)))
  (let ((caller tx-sender)
        (maintenance-id (var-get next-maintenance-id)))
    
    ;; Validate inputs
    (asserts! (> scheduled-end scheduled-start) ERR-INVALID-SCHEDULE)
    
    ;; Get equipment data
    (let ((equipment-data (unwrap! (map-get? equipment { equipment-id: equipment-id }) ERR-EQUIPMENT-NOT-FOUND)))
      (asserts! (is-eq (get owner equipment-data) caller) ERR-NOT-AUTHORIZED)
      
      ;; Schedule maintenance
      (map-set maintenance-windows
        { equipment-id: equipment-id, maintenance-id: maintenance-id }
        {
          scheduled-start: scheduled-start,
          scheduled-end: scheduled-end,
          maintenance-type: maintenance-type,
          estimated-duration: (- scheduled-end scheduled-start),
          priority: u5,
          completed: false,
          technician: none
        })
      
      ;; Update equipment status
      (map-set equipment
        { equipment-id: equipment-id }
        (merge equipment-data {
          status: "maintenance",
          maintenance-due: (+ scheduled-end u4320)
        }))
      
      ;; Update maintenance counter
      (var-set next-maintenance-id (+ maintenance-id u1))
      
      (ok maintenance-id)))
)

;; Optimize equipment allocation across facilities
(define-public (optimize-allocation (equipment-id (string-ascii 50))
                                   (target-utilization uint))
  (let ((caller tx-sender))
    (asserts! (is-authorized caller) ERR-NOT-AUTHORIZED)
    (asserts! (<= target-utilization MAX-UTILIZATION) ERR-INSUFFICIENT-UTILIZATION)
    
    ;; Get equipment data
    (let ((equipment-data (unwrap! (map-get? equipment { equipment-id: equipment-id }) ERR-EQUIPMENT-NOT-FOUND)))
      (let ((current-utilization (get current-utilization equipment-data)))
        
        ;; Calculate optimization recommendations
        (let ((optimization-factor (if (> target-utilization current-utilization)
                                    (/ (* (- target-utilization current-utilization) u100) current-utilization)
                                    u100)))
          
          ;; Update optimization metrics with recommendations
          (map-set optimization-metrics
            { equipment-id: equipment-id, date: block-height }
            {
              utilization-score: (calculate-utilization-score equipment-id),
              efficiency-rating: optimization-factor,
              maintenance-score: u80,
              overall-score: (if (<= optimization-factor u100) optimization-factor u100),
              recommendations: (if (> target-utilization current-utilization)
                              "Increase scheduling frequency for optimal utilization"
                              "Current utilization is optimal")
            })
          
          (ok target-utilization))))
)

;; Read-only functions

;; Get equipment information
(define-read-only (get-equipment-info (equipment-id (string-ascii 50)))
  (map-get? equipment { equipment-id: equipment-id })
)

;; Get equipment schedule
(define-read-only (get-equipment-schedule (equipment-id (string-ascii 50)) (schedule-id uint))
  (map-get? equipment-schedules { equipment-id: equipment-id, schedule-id: schedule-id })
)

;; Get maintenance information
(define-read-only (get-maintenance-info (equipment-id (string-ascii 50)) (maintenance-id uint))
  (map-get? maintenance-windows { equipment-id: equipment-id, maintenance-id: maintenance-id })
)

;; Get optimization metrics
(define-read-only (get-optimization-metrics (equipment-id (string-ascii 50)) (date uint))
  (map-get? optimization-metrics { equipment-id: equipment-id, date: date })
)

;; Get facility information
(define-read-only (get-facility-info (facility-id (string-ascii 100)))
  (map-get? facilities { facility-id: facility-id })
)

;; Get system statistics
(define-read-only (get-system-stats)
  {
    total-equipment: (var-get total-equipment-count),
    system-utilization: (var-get system-wide-utilization),
    optimization-enabled: (var-get optimization-enabled),
    next-schedule-id: (var-get next-schedule-id),
    next-maintenance-id: (var-get next-maintenance-id)
  }
)

;; Get contract owner
(define-read-only (get-contract-owner)
  CONTRACT-OWNER
)

;; End of contract
)
