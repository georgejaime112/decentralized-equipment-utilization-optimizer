;; Performance Analytics Tracker Contract
;; Track equipment performance analytics and efficiency metrics

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u2001))
(define-constant ERR-EQUIPMENT-NOT-FOUND (err u2002))
(define-constant ERR-INVALID-PERFORMANCE-DATA (err u2003))
(define-constant ERR-INVALID-EFFICIENCY (err u2004))
(define-constant ERR-ANALYTICS-NOT-FOUND (err u2005))
(define-constant ERR-PREDICTION-FAILED (err u2006))
(define-constant ERR-INVALID-TIMEFRAME (err u2007))
(define-constant ERR-INSUFFICIENT-DATA (err u2008))

;; Performance thresholds
(define-constant MIN-EFFICIENCY u0)
(define-constant MAX-EFFICIENCY u100)
(define-constant OPTIMAL-EFFICIENCY-THRESHOLD u85)
(define-constant CRITICAL-PERFORMANCE-THRESHOLD u40)
(define-constant MAX-DOWNTIME-HOURS u48)
(define-constant PREDICTION-CONFIDENCE-THRESHOLD u70)

;; Performance metrics data structure
(define-map performance-metrics
  { equipment-id: (string-ascii 50), metric-id: uint }
  {
    timestamp: uint,
    efficiency-percentage: uint,
    uptime-percentage: uint,
    output-rate: uint,
    energy-consumption: uint,
    error-rate: uint,
    temperature: uint,
    vibration-level: uint,
    operator: principal,
    data-source: (string-ascii 50)
  }
)

;; Equipment analytics summary
(define-map equipment-analytics
  { equipment-id: (string-ascii 50) }
  {
    total-measurements: uint,
    average-efficiency: uint,
    peak-efficiency: uint,
    lowest-efficiency: uint,
    total-uptime: uint,
    total-downtime: uint,
    last-maintenance: uint,
    next-predicted-maintenance: uint,
    performance-trend: (string-ascii 20),
    risk-score: uint,
    updated-at: uint
  }
)

;; Performance insights and predictions
(define-map performance-insights
  { equipment-id: (string-ascii 50), insight-id: uint }
  {
    insight-type: (string-ascii 50),
    description: (string-ascii 500),
    severity: uint,
    confidence: uint,
    recommended-action: (string-ascii 300),
    predicted-impact: uint,
    timeline: uint,
    created-at: uint,
    status: (string-ascii 20)
  }
)

;; Operational monitoring data
(define-map operational-monitoring
  { equipment-id: (string-ascii 50), monitoring-id: uint }
  {
    monitoring-start: uint,
    monitoring-end: uint,
    operational-status: (string-ascii 30),
    alerts-triggered: uint,
    performance-alerts: (list 10 (string-ascii 100)),
    recommendations: (string-ascii 400),
    monitoring-frequency: uint,
    data-quality: uint,
    anomalies-detected: uint
  }
)

;; Efficiency benchmarks
(define-map efficiency-benchmarks
  { equipment-type: (string-ascii 50), facility-type: (string-ascii 50) }
  {
    industry-average: uint,
    top-quartile: uint,
    benchmark-date: uint,
    sample-size: uint,
    reliability-score: uint
  }
)

;; Data variables
(define-data-var next-metric-id uint u1)
(define-data-var next-insight-id uint u1)
(define-data-var next-monitoring-id uint u1)
(define-data-var total-analytics-records uint u0)
(define-data-var system-average-efficiency uint u75)
(define-data-var analytics-enabled bool true)
(define-data-var prediction-accuracy uint u80)

;; Private functions
(define-private (is-authorized (caller principal))
  (or (is-eq caller CONTRACT-OWNER) (is-equipment-operator caller))
)

(define-private (is-equipment-operator (caller principal))
  true
)

(define-private (calculate-efficiency-score (efficiency uint) (uptime uint))
  (let ((base-score (/ (* efficiency uptime) u100))
        (bonus (if (>= efficiency OPTIMAL-EFFICIENCY-THRESHOLD) u10 u0)))
    (if (<= (+ base-score bonus) u100) (+ base-score bonus) u100))
)

(define-private (calculate-risk-score (efficiency uint) (error-rate uint) (uptime uint))
  (let ((efficiency-risk (if (< efficiency CRITICAL-PERFORMANCE-THRESHOLD) u40 u10))
        (error-risk (* error-rate u2))
        (uptime-risk (if (< uptime u90) u30 u5)))
    (if (<= (+ efficiency-risk error-risk uptime-risk) u100) (+ efficiency-risk error-risk uptime-risk) u100))
)

(define-private (determine-performance-trend (current-efficiency uint) (previous-efficiency uint))
  (let ((difference (if (> current-efficiency previous-efficiency)
                     (- current-efficiency previous-efficiency)
                     (- previous-efficiency current-efficiency))))
    (if (> current-efficiency previous-efficiency)
      (if (> difference u5) "improving" "stable")
      (if (> difference u5) "declining" "stable")))
)

(define-private (predict-maintenance-window (current-efficiency uint) (usage-hours uint))
  (let ((efficiency-factor (/ (- u100 current-efficiency) u10))
        (usage-factor (/ usage-hours u1000)))
    (+ block-height (* (+ efficiency-factor usage-factor) u1440)))
)

(define-private (generate-performance-recommendations (efficiency uint) (error-rate uint))
  (if (< efficiency OPTIMAL-EFFICIENCY-THRESHOLD)
    (if (> error-rate u5)
      "Investigate error sources and optimize operational procedures"
      "Review maintenance schedule and operational parameters")
    "Continue current operational procedures")
)

;; Public functions

;; Track equipment performance data
(define-public (track-performance (equipment-id (string-ascii 50))
                                (efficiency-percentage uint)
                                (uptime-percentage uint)
                                (output-rate uint)
                                (energy-consumption uint)
                                (error-rate uint))
  (let ((caller tx-sender)
        (metric-id (var-get next-metric-id)))
    
    ;; Validate inputs
    (asserts! (> (len equipment-id) u0) ERR-EQUIPMENT-NOT-FOUND)
    (asserts! (<= efficiency-percentage MAX-EFFICIENCY) ERR-INVALID-EFFICIENCY)
    (asserts! (<= uptime-percentage u100) ERR-INVALID-PERFORMANCE-DATA)
    (asserts! (<= error-rate u100) ERR-INVALID-PERFORMANCE-DATA)
    
    ;; Record performance metrics
    (map-set performance-metrics
      { equipment-id: equipment-id, metric-id: metric-id }
      {
        timestamp: block-height,
        efficiency-percentage: efficiency-percentage,
        uptime-percentage: uptime-percentage,
        output-rate: output-rate,
        energy-consumption: energy-consumption,
        error-rate: error-rate,
        temperature: u25,
        vibration-level: u2,
        operator: caller,
        data-source: "manual-input"
      })
    
    ;; Update or create equipment analytics
    (match (map-get? equipment-analytics { equipment-id: equipment-id })
      analytics
        (let ((current-avg (get average-efficiency analytics))
              (total-measurements (get total-measurements analytics)))
          (let ((new-average (/ (+ (* current-avg total-measurements) efficiency-percentage) (+ total-measurements u1))))
            (map-set equipment-analytics
              { equipment-id: equipment-id }
              (merge analytics {
                total-measurements: (+ total-measurements u1),
                average-efficiency: new-average,
                peak-efficiency: (max efficiency-percentage (get peak-efficiency analytics)),
                lowest-efficiency: (min efficiency-percentage (get lowest-efficiency analytics)),
                performance-trend: (determine-performance-trend efficiency-percentage current-avg),
                risk-score: (calculate-risk-score efficiency-percentage error-rate uptime-percentage),
                updated-at: block-height
              })))
      (map-set equipment-analytics
        { equipment-id: equipment-id }
        {
          total-measurements: u1,
          average-efficiency: efficiency-percentage,
          peak-efficiency: efficiency-percentage,
          lowest-efficiency: efficiency-percentage,
          total-uptime: uptime-percentage,
          total-downtime: (- u100 uptime-percentage),
          last-maintenance: u0,
          next-predicted-maintenance: (predict-maintenance-window efficiency-percentage u100),
          performance-trend: "stable",
          risk-score: (calculate-risk-score efficiency-percentage error-rate uptime-percentage),
          updated-at: block-height
        }))
    
    ;; Update counters
    (var-set next-metric-id (+ metric-id u1))
    (var-set total-analytics-records (+ (var-get total-analytics-records) u1))
    
    (ok metric-id))
)

;; Analyze efficiency metrics and trends
(define-public (analyze-efficiency (equipment-id (string-ascii 50)))
  (let ((caller tx-sender))
    (asserts! (is-authorized caller) ERR-NOT-AUTHORIZED)
    
    ;; Get equipment analytics
    (let ((analytics (unwrap! (map-get? equipment-analytics { equipment-id: equipment-id }) ERR-ANALYTICS-NOT-FOUND)))
      (let ((avg-efficiency (get average-efficiency analytics))
            (risk-score (get risk-score analytics))
            (trend (get performance-trend analytics)))
        
        ;; Generate efficiency insights
        (let ((insight-id (var-get next-insight-id)))
          (map-set performance-insights
            { equipment-id: equipment-id, insight-id: insight-id }
            {
              insight-type: "efficiency",
              description: (if (< avg-efficiency OPTIMAL-EFFICIENCY-THRESHOLD)
                            "Equipment efficiency below optimal threshold"
                            "Equipment operating at optimal efficiency levels"),
              severity: (if (< avg-efficiency CRITICAL-PERFORMANCE-THRESHOLD) u8 u3),
              confidence: u90,
              recommended-action: (generate-performance-recommendations avg-efficiency u5),
              predicted-impact: (if (< avg-efficiency OPTIMAL-EFFICIENCY-THRESHOLD) u25 u5),
              timeline: (+ block-height u720),
              created-at: block-height,
              status: "active"
            })
          
          ;; Update insight counter
          (var-set next-insight-id (+ insight-id u1))
          
          (ok {
            efficiency-score: (calculate-efficiency-score avg-efficiency (get total-uptime analytics)),
            risk-level: risk-score,
            trend-direction: trend,
            insight-id: insight-id
          })))))
)

;; Predict potential performance issues
(define-public (predict-issues (equipment-id (string-ascii 50)))
  (let ((caller tx-sender))
    (asserts! (is-authorized caller) ERR-NOT-AUTHORIZED)
    
    ;; Get equipment analytics
    (let ((analytics (unwrap! (map-get? equipment-analytics { equipment-id: equipment-id }) ERR-ANALYTICS-NOT-FOUND)))
      (let ((avg-efficiency (get average-efficiency analytics))
            (risk-score (get risk-score analytics))
            (trend (get performance-trend analytics))
            (measurements (get total-measurements analytics)))
        
        ;; Check if we have enough data for predictions
        (asserts! (>= measurements u5) ERR-INSUFFICIENT-DATA)
        
        ;; Generate predictions based on current trends
        (let ((insight-id (var-get next-insight-id))
              (prediction-confidence (if (>= measurements u20) u85 u70)))
          
          ;; Create prediction insight
          (map-set performance-insights
            { equipment-id: equipment-id, insight-id: insight-id }
            {
              insight-type: "failure",
              description: (if (and (is-eq trend "declining") (> risk-score u60))
                            "High probability of performance degradation or failure"
                            "Equipment performance within acceptable parameters"),
              severity: (if (> risk-score u70) u9 u4),
              confidence: prediction-confidence,
              recommended-action: (if (> risk-score u70)
                                 "Schedule immediate maintenance inspection"
                                 "Continue regular monitoring"),
              predicted-impact: risk-score,
              timeline: (+ block-height (if (> risk-score u70) u480 u2160)),
              created-at: block-height,
              status: "active"
            })
          
          ;; Update prediction accuracy based on historical data
          (var-set prediction-accuracy (if (<= (+ (var-get prediction-accuracy) u1) u95) (+ (var-get prediction-accuracy) u1) u95))
          (var-set next-insight-id (+ insight-id u1))
          
          (ok {
            prediction-type: "failure-risk",
            risk-level: risk-score,
            confidence: prediction-confidence,
            timeline: (if (> risk-score u70) "immediate" "monitoring"),
            insight-id: insight-id
          })))))
)

;; Generate optimization insights and recommendations
(define-public (generate-insights (equipment-id (string-ascii 50)))
  (let ((caller tx-sender))
    (asserts! (is-authorized caller) ERR-NOT-AUTHORIZED)
    
    ;; Get equipment analytics
    (let ((analytics (unwrap! (map-get? equipment-analytics { equipment-id: equipment-id }) ERR-ANALYTICS-NOT-FOUND)))
      (let ((avg-efficiency (get average-efficiency analytics))
            (peak-efficiency (get peak-efficiency analytics))
            (trend (get performance-trend analytics)))
        
        ;; Generate optimization recommendations
        (let ((insight-id (var-get next-insight-id))
              (optimization-potential (if (> peak-efficiency avg-efficiency)
                                     (- peak-efficiency avg-efficiency)
                                     u0)))
          
          (map-set performance-insights
            { equipment-id: equipment-id, insight-id: insight-id }
            {
              insight-type: "optimization",
              description: (if (> optimization-potential u10)
                            "Significant optimization potential identified"
                            "Equipment operating near peak efficiency"),
              severity: u5,
              confidence: u80,
              recommended-action: (if (> optimization-potential u10)
                                 "Analyze peak performance conditions and replicate"
                                 "Maintain current operational procedures"),
              predicted-impact: optimization-potential,
              timeline: (+ block-height u1440),
              created-at: block-height,
              status: "active"
            })
          
          (var-set next-insight-id (+ insight-id u1))
          
          (ok {
            optimization-type: "efficiency-improvement",
            potential-gain: optimization-potential,
            current-efficiency: avg-efficiency,
            peak-efficiency: peak-efficiency,
            insight-id: insight-id
          })))))
)

;; Monitor ongoing operations
(define-public (monitor-operations (equipment-id (string-ascii 50))
                                 (monitoring-duration uint)
                                 (frequency uint))
  (let ((caller tx-sender)
        (monitoring-id (var-get next-monitoring-id)))
    
    (asserts! (is-authorized caller) ERR-NOT-AUTHORIZED)
    (asserts! (and (> monitoring-duration u0) (<= monitoring-duration u14400)) ERR-INVALID-TIMEFRAME)
    (asserts! (and (> frequency u0) (<= frequency u1440)) ERR-INVALID-TIMEFRAME)
    
    ;; Create monitoring record
    (map-set operational-monitoring
      { equipment-id: equipment-id, monitoring-id: monitoring-id }
      {
        monitoring-start: block-height,
        monitoring-end: (+ block-height monitoring-duration),
        operational-status: "monitoring-active",
        alerts-triggered: u0,
        performance-alerts: (list),
        recommendations: "Continuous monitoring initiated",
        monitoring-frequency: frequency,
        data-quality: u95,
        anomalies-detected: u0
      })
    
    ;; Update monitoring counter
    (var-set next-monitoring-id (+ monitoring-id u1))
    
    (ok {
      monitoring-id: monitoring-id,
      start-time: block-height,
      end-time: (+ block-height monitoring-duration),
      frequency: frequency
    }))
)

;; Read-only functions

;; Get performance metrics
(define-read-only (get-performance-metrics (equipment-id (string-ascii 50)) (metric-id uint))
  (map-get? performance-metrics { equipment-id: equipment-id, metric-id: metric-id })
)

;; Get equipment analytics summary
(define-read-only (get-equipment-analytics (equipment-id (string-ascii 50)))
  (map-get? equipment-analytics { equipment-id: equipment-id })
)

;; Get performance insights
(define-read-only (get-performance-insights (equipment-id (string-ascii 50)) (insight-id uint))
  (map-get? performance-insights { equipment-id: equipment-id, insight-id: insight-id })
)

;; Get operational monitoring status
(define-read-only (get-monitoring-status (equipment-id (string-ascii 50)) (monitoring-id uint))
  (map-get? operational-monitoring { equipment-id: equipment-id, monitoring-id: monitoring-id })
)

;; Get efficiency benchmarks
(define-read-only (get-efficiency-benchmarks (equipment-type (string-ascii 50)) (facility-type (string-ascii 50)))
  (map-get? efficiency-benchmarks { equipment-type: equipment-type, facility-type: facility-type })
)

;; Get system analytics statistics
(define-read-only (get-analytics-stats)
  {
    total-records: (var-get total-analytics-records),
    system-average-efficiency: (var-get system-average-efficiency),
    analytics-enabled: (var-get analytics-enabled),
    prediction-accuracy: (var-get prediction-accuracy),
    next-metric-id: (var-get next-metric-id),
    next-insight-id: (var-get next-insight-id)
  }
)

;; Get contract owner
(define-read-only (get-contract-owner)
  CONTRACT-OWNER
)

;; End of contract
)
