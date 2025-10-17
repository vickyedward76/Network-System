;; Network Node Performance Smart Contract
;; Blockchain-based infrastructure monitoring system that tracks node performance metrics,
;; validates against configurable thresholds, generates automated alerts for threshold violations,
;; and provides comprehensive health scoring for distributed network infrastructure.

;; Error constants for access control and validation
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INVALID-METRIC-DATA (err u101))
(define-constant ERR-NODE-NOT-FOUND (err u102))
(define-constant ERR-INVALID-THRESHOLD-VALUES (err u103))
(define-constant ERR-ALERT-NOT-FOUND (err u104))
(define-constant ERR-DUPLICATE-NODE-ID (err u105))

;; Contract owner who can perform administrative operations
(define-constant contract-owner tx-sender)

;; Registry storing all monitored network nodes with their configuration
(define-map node-registry
  { node-id: (string-ascii 64) }
  {
    node-name: (string-ascii 128),
    ip-address: (string-ascii 45),
    status: (string-ascii 16),
    registered-at: uint,
    updated-at: uint
  }
)

;; Time-series storage for node performance measurements
(define-map performance-metrics
  { node-id: (string-ascii 64), timestamp: uint }
  {
    latency-ms: uint,
    packet-loss-percent: uint,
    bandwidth-mbps: uint,
    cpu-percent: uint,
    memory-percent: uint,
    uptime-seconds: uint
  }
)

;; Configurable threshold limits for triggering alerts
(define-map threshold-settings
  { node-id: (string-ascii 64) }
  {
    max-latency: uint,
    max-packet-loss: uint,
    min-bandwidth: uint,
    max-cpu: uint,
    max-memory: uint,
    min-uptime: uint
  }
)

;; Alert tracking system for performance violations
(define-map alert-registry
  { alert-id: uint }
  {
    node-id: (string-ascii 64),
    category: (string-ascii 32),
    severity: (string-ascii 16),
    message: (string-ascii 256),
    created-at: uint,
    resolved: bool,
    resolved-at: (optional uint)
  }
)

;; Global counters for system state tracking
(define-data-var next-alert-id uint u1)
(define-data-var node-count uint u0)
(define-data-var alert-count uint u0)

;; Retrieves complete node information from registry
(define-read-only (get-node-info (node-id (string-ascii 64)))
  (map-get? node-registry { node-id: node-id })
)

;; Gets the most recent metrics for a specific node
(define-read-only (get-latest-metrics (node-id (string-ascii 64)))
  (let ((current-height block-height))
    (map-get? performance-metrics { node-id: node-id, timestamp: current-height })
  )
)

;; Retrieves historical metrics at a specific timestamp
(define-read-only (get-metrics-at-time (node-id (string-ascii 64)) (timestamp uint))
  (map-get? performance-metrics { node-id: node-id, timestamp: timestamp })
)

;; Gets configured thresholds for a node
(define-read-only (get-thresholds (node-id (string-ascii 64)))
  (map-get? threshold-settings { node-id: node-id })
)

;; Retrieves detailed information about a specific alert
(define-read-only (get-alert-info (alert-id uint))
  (map-get? alert-registry { alert-id: alert-id })
)

;; Returns overall system statistics and counters
(define-read-only (get-system-stats)
  {
    node-count: (var-get node-count),
    alert-count: (var-get alert-count),
    next-alert-id: (var-get next-alert-id)
  }
)

;; Verifies if caller has administrative privileges
(define-read-only (is-admin (caller principal))
  (is-eq caller contract-owner)
)

;; Creates a new alert record in the system
(define-private (create-alert 
    (node-id (string-ascii 64)) 
    (category (string-ascii 32)) 
    (severity (string-ascii 16)) 
    (message (string-ascii 256)))
  (let ((alert-id (var-get next-alert-id))
        (current-height block-height))
    (begin
      (map-set alert-registry
        { alert-id: alert-id }
        {
          node-id: node-id,
          category: category,
          severity: severity,
          message: message,
          created-at: current-height,
          resolved: false,
          resolved-at: none
        }
      )
      (var-set next-alert-id (+ alert-id u1))
      (var-set alert-count (+ (var-get alert-count) u1))
      (ok alert-id)
    )
  )
)

;; Validates metrics against thresholds and generates alerts for violations
(define-private (check-thresholds 
    (node-id (string-ascii 64)) 
    (metrics {
      latency-ms: uint,
      packet-loss-percent: uint,
      bandwidth-mbps: uint,
      cpu-percent: uint,
      memory-percent: uint,
      uptime-seconds: uint
    }))
  (let ((thresholds (unwrap! (get-thresholds node-id) (err u0))))
    (begin
      ;; Check if latency exceeds maximum allowed
      (if (> (get latency-ms metrics) (get max-latency thresholds))
        (begin 
          (unwrap-panic (create-alert node-id "high-network-latency" "critical" 
            "Network latency has exceeded the configured threshold"))
          u0)
        u0)
      
      ;; Check if packet loss is too high
      (if (> (get packet-loss-percent metrics) (get max-packet-loss thresholds))
        (begin
          (unwrap-panic (create-alert node-id "excessive-packet-loss" "critical"
            "Packet loss percentage has exceeded the configured threshold"))
          u0)
        u0)
      
      ;; Check if bandwidth falls below minimum
      (if (< (get bandwidth-mbps metrics) (get min-bandwidth thresholds))
        (begin
          (unwrap-panic (create-alert node-id "insufficient-bandwidth" "warning"
            "Network bandwidth has fallen below the minimum threshold"))
          u0)
        u0)
      
      ;; Check if CPU usage is too high
      (if (> (get cpu-percent metrics) (get max-cpu thresholds))
        (begin
          (unwrap-panic (create-alert node-id "high-cpu-utilization" "warning"
            "CPU utilization has exceeded the configured threshold"))
          u0)
        u0)
      
      ;; Check if memory usage exceeds limit
      (if (> (get memory-percent metrics) (get max-memory thresholds))
        (begin
          (unwrap-panic (create-alert node-id "high-memory-utilization" "warning"
            "Memory utilization has exceeded the configured threshold"))
          u0)
        u0)
      
      ;; Check if uptime is below minimum requirement
      (if (< (get uptime-seconds metrics) (get min-uptime thresholds))
        (begin
          (unwrap-panic (create-alert node-id "insufficient-uptime" "warning"
            "System uptime has fallen below the minimum threshold"))
          u0)
        u0)
      
      (ok true)
    )
  )
)

;; Adds a new node to the monitoring system
(define-public (register-node 
    (node-id (string-ascii 64)) 
    (node-name (string-ascii 128)) 
    (ip-address (string-ascii 45)))
  (let ((current-height block-height))
    (begin
      (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (> (len node-id) u0) ERR-INVALID-METRIC-DATA)
      (asserts! (> (len node-name) u0) ERR-INVALID-METRIC-DATA)
      (asserts! (> (len ip-address) u0) ERR-INVALID-METRIC-DATA)
      (asserts! (is-none (get-node-info node-id)) ERR-DUPLICATE-NODE-ID)
      
      (map-set node-registry
        { node-id: node-id }
        {
          node-name: node-name,
          ip-address: ip-address,
          status: "active",
          registered-at: current-height,
          updated-at: current-height
        }
      )
      (var-set node-count (+ (var-get node-count) u1))
      (ok node-id)
    )
  )
)

;; Updates the operational status of a node
(define-public (update-node-status 
    (node-id (string-ascii 64)) 
    (new-status (string-ascii 16)))
  (let ((current-height block-height))
    (begin
      (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (> (len node-id) u0) ERR-INVALID-METRIC-DATA)
      (asserts! (> (len new-status) u0) ERR-INVALID-METRIC-DATA)
      
      (let ((node-info (unwrap! (get-node-info node-id) ERR-NODE-NOT-FOUND)))
        (begin
          (map-set node-registry
            { node-id: node-id }
            {
              node-name: (get node-name node-info),
              ip-address: (get ip-address node-info),
              status: new-status,
              registered-at: (get registered-at node-info),
              updated-at: current-height
            }
          )
          (ok true)
        )
      )
    )
  )
)

;; Sets performance thresholds for alert generation
(define-public (set-thresholds 
    (node-id (string-ascii 64))
    (max-latency uint) 
    (max-packet-loss uint) 
    (min-bandwidth uint)
    (max-cpu uint) 
    (max-memory uint) 
    (min-uptime uint))
  (begin
    (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-some (get-node-info node-id)) ERR-NODE-NOT-FOUND)
    (asserts! (and (<= max-packet-loss u100) 
                   (<= max-cpu u100)
                   (<= max-memory u100)) ERR-INVALID-THRESHOLD-VALUES)
    (asserts! (> max-latency u0) ERR-INVALID-THRESHOLD-VALUES)
    (asserts! (> min-bandwidth u0) ERR-INVALID-THRESHOLD-VALUES)
    (asserts! (> min-uptime u0) ERR-INVALID-THRESHOLD-VALUES)
    
    (map-set threshold-settings
      { node-id: node-id }
      {
        max-latency: max-latency,
        max-packet-loss: max-packet-loss,
        min-bandwidth: min-bandwidth,
        max-cpu: max-cpu,
        max-memory: max-memory,
        min-uptime: min-uptime
      }
    )
    (ok true)
  )
)

;; Records performance metrics and validates against thresholds
(define-public (record-metrics 
    (node-id (string-ascii 64))
    (latency-ms uint) 
    (packet-loss-percent uint) 
    (bandwidth-mbps uint)
    (cpu-percent uint) 
    (memory-percent uint) 
    (uptime-seconds uint))
  (let ((current-height block-height)
        (metrics {
          latency-ms: latency-ms,
          packet-loss-percent: packet-loss-percent,
          bandwidth-mbps: bandwidth-mbps,
          cpu-percent: cpu-percent,
          memory-percent: memory-percent,
          uptime-seconds: uptime-seconds
        }))
    (begin
      (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (is-some (get-node-info node-id)) ERR-NODE-NOT-FOUND)
      (asserts! (and (<= packet-loss-percent u100)
                     (<= cpu-percent u100)
                     (<= memory-percent u100)) ERR-INVALID-METRIC-DATA)
      
      (map-set performance-metrics
        { node-id: node-id, timestamp: current-height }
        metrics
      )
      
      ;; Automatically check thresholds if configured
      (if (is-some (get-thresholds node-id))
        (try! (check-thresholds node-id metrics))
        true)
      
      (ok current-height)
    )
  )
)

;; Marks an alert as resolved with resolution timestamp
(define-public (resolve-alert (alert-id uint))
  (let ((alert-info (unwrap! (get-alert-info alert-id) ERR-ALERT-NOT-FOUND))
        (current-height block-height))
    (begin
      (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (is-eq (get resolved alert-info) false) ERR-ALERT-NOT-FOUND)
      
      (map-set alert-registry
        { alert-id: alert-id }
        (merge alert-info {
          resolved: true,
          resolved-at: (some current-height)
        })
      )
      (ok true)
    )
  )
)

;; Removes a node from the monitoring system
(define-public (unregister-node (node-id (string-ascii 64)))
  (begin
    (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-some (get-node-info node-id)) ERR-NODE-NOT-FOUND)
    
    (map-delete node-registry { node-id: node-id })
    (map-delete threshold-settings { node-id: node-id })
    (var-set node-count (- (var-get node-count) u1))
    (ok true)
  )
)

;; Calculates health score based on threshold compliance
(define-public (get-health-score (node-id (string-ascii 64)))
  (let ((metrics (unwrap! (get-latest-metrics node-id) ERR-NODE-NOT-FOUND))
        (thresholds (unwrap! (get-thresholds node-id) ERR-NODE-NOT-FOUND)))
    (let ((latency-score (if (<= (get latency-ms metrics) 
          (get max-latency thresholds)) u20 u0))
          (packet-loss-score (if (<= (get packet-loss-percent metrics) 
            (get max-packet-loss thresholds)) u20 u0))
          (bandwidth-score (if (>= (get bandwidth-mbps metrics) 
            (get min-bandwidth thresholds)) u20 u0))
          (cpu-score (if (<= (get cpu-percent metrics) 
            (get max-cpu thresholds)) u20 u0))
          (memory-score (if (<= (get memory-percent metrics) 
            (get max-memory thresholds)) u20 u0)))
      (ok (+ latency-score packet-loss-score bandwidth-score cpu-score memory-score))
    )
  )
)

;; Counts unresolved alerts for a specific node
(define-public (count-active-alerts (node-id (string-ascii 64)))
  (begin
    (asserts! (is-some (get-node-info node-id)) ERR-NODE-NOT-FOUND)
    (ok (fold count-node-alerts 
         (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20) 
         { node-id: node-id, count: u0 }))
  )
)

;; Helper function to accumulate unresolved alert count
(define-private (count-node-alerts 
    (alert-id uint) 
    (acc { node-id: (string-ascii 64), count: uint }))
  (let ((alert (map-get? alert-registry { alert-id: alert-id })))
    (match alert
      alert-data (if (and (is-eq (get node-id alert-data) (get node-id acc))
                     (is-eq (get resolved alert-data) false))
              (merge acc { count: (+ (get count acc) u1) })
              acc)
      acc)
  )
)

;; Retrieves metrics within a specified time range
(define-public (get-metrics-range 
    (node-id (string-ascii 64)) 
    (start-time uint) 
    (end-time uint))
  (begin
    (asserts! (is-some (get-node-info node-id)) ERR-NODE-NOT-FOUND)
    (asserts! (> end-time start-time) ERR-INVALID-METRIC-DATA)
    (ok (fold collect-range-metrics 
         (list start-time (+ start-time u300) (+ start-time u600) (+ start-time u900) 
               (+ start-time u1200) (+ start-time u1500) (+ start-time u1800) (+ start-time u2100))
         { node-id: node-id, metrics: (list), end-time: end-time }))
  )
)

;; Helper function to collect metrics in time range
(define-private (collect-range-metrics 
    (timestamp uint) 
    (acc { 
      node-id: (string-ascii 64), 
      metrics: (list 10 (optional {
        latency-ms: uint, 
        packet-loss-percent: uint, 
        bandwidth-mbps: uint,
        cpu-percent: uint, 
        memory-percent: uint, 
        uptime-seconds: uint
      })), 
      end-time: uint 
    }))
  (if (<= timestamp (get end-time acc))
    (let ((data (map-get? performance-metrics 
          { node-id: (get node-id acc), timestamp: timestamp })))
      (merge acc { 
        metrics: (unwrap-panic (as-max-len? 
          (append (get metrics acc) data) u10))
      }))
    acc)
)

;; Provides comprehensive system health overview
(define-public (get-system-health)
  (let ((total-nodes (var-get node-count))
        (total-alerts (var-get alert-count)))
    (if (> total-nodes u0)
      (let ((active-alerts (fold count-unresolved-alerts 
             (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20 
                   u21 u22 u23 u24 u25 u26 u27 u28 u29 u30 u31 u32 u33 u34 u35 u36 u37 u38 u39 u40
                   u41 u42 u43 u44 u45 u46 u47 u48 u49 u50) u0))
            (health-percent (if (> active-alerts u0)
                               (if (>= (* active-alerts u100) (* total-nodes u20))
                                 u0
                                 (- u100 (/ (* active-alerts u100) (* total-nodes u5))))
                               u100)))
        (ok {
          node-count: total-nodes,
          alert-count: total-alerts,
          active-alerts: active-alerts,
          health-percent: health-percent,
          status: (if (>= health-percent u80) "healthy" 
                    (if (>= health-percent u50) "warning" "critical"))
        }))
      (ok {
        node-count: u0,
        alert-count: u0,
        active-alerts: u0,
        health-percent: u100,
        status: "no-nodes-registered"
      }))
  )
)

;; Helper function to count all unresolved alerts
(define-private (count-unresolved-alerts (alert-id uint) (current uint))
  (let ((alert (map-get? alert-registry { alert-id: alert-id })))
    (match alert
      alert-data (if (is-eq (get resolved alert-data) false)
              (+ current u1)
              current)
      current)
  )
)

;; Gets complete alert history for a node
(define-public (get-alert-history (node-id (string-ascii 64)))
  (begin
    (asserts! (is-some (get-node-info node-id)) ERR-NODE-NOT-FOUND)
    (ok (fold collect-node-alerts 
         (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20
               u21 u22 u23 u24 u25 u26 u27 u28 u29 u30)
         { node-id: node-id, history: (list) }))
  )
)

;; Helper function to collect alerts for a specific node
(define-private (collect-node-alerts 
    (alert-id uint) 
    (acc { node-id: (string-ascii 64), history: (list 30 uint) }))
  (let ((alert (map-get? alert-registry { alert-id: alert-id })))
    (match alert
      alert-data (if (is-eq (get node-id alert-data) (get node-id acc))
              (merge acc { 
                history: (unwrap-panic (as-max-len? 
                  (append (get history acc) alert-id) u30))
              })
              acc)
      acc)
  )
)

;; Batch updates status for multiple nodes
(define-public (bulk-update-status 
    (node-list (list 10 (string-ascii 64))) 
    (new-status (string-ascii 16)))
  (let ((current-height block-height))
    (begin
      (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (> (len new-status) u0) ERR-INVALID-METRIC-DATA)
      (ok (fold update-node-status-helper node-list 
           { status: new-status, 
             updated-count: u0, 
             height: current-height }))
    )
  )
)

;; Helper function for bulk status updates
(define-private (update-node-status-helper 
    (node-id (string-ascii 64)) 
    (acc { 
      status: (string-ascii 16), 
      updated-count: uint, 
      height: uint 
    }))
  (let ((node-info (map-get? node-registry { node-id: node-id })))
    (match node-info
      info (begin
        (map-set node-registry
          { node-id: node-id }
          (merge info {
            status: (get status acc),
            updated-at: (get height acc)
          })
        )
        (merge acc { updated-count: (+ (get updated-count acc) u1) }))
      acc)
  )
)

;; Calculates average metrics over time period
(define-public (get-average-metrics 
    (node-id (string-ascii 64)) 
    (time-range uint))
  (let ((current-height block-height)
        (start-time (- current-height time-range)))
    (begin
      (asserts! (is-some (get-node-info node-id)) ERR-NODE-NOT-FOUND)
      (ok (fold calculate-averages
           (list start-time (+ start-time u300) (+ start-time u600) 
                 (+ start-time u900) (+ start-time u1200) (+ start-time u1500) 
                 (+ start-time u1800) (+ start-time u2100) (+ start-time u2400) 
                 (+ start-time u2700))
           { 
             node-id: node-id, 
             latency-sum: u0, 
             cpu-sum: u0, 
             memory-sum: u0, 
             sample-count: u0,
             end-time: current-height
           }))
    )
  )
)

;; Helper function to accumulate metrics for averaging
(define-private (calculate-averages 
    (timestamp uint) 
    (acc { 
      node-id: (string-ascii 64), 
      latency-sum: uint, 
      cpu-sum: uint, 
      memory-sum: uint, 
      sample-count: uint, 
      end-time: uint 
    }))
  (if (<= timestamp (get end-time acc))
    (let ((metrics (map-get? performance-metrics 
          { node-id: (get node-id acc), timestamp: timestamp })))
      (match metrics
        data (merge acc {
          latency-sum: (+ (get latency-sum acc) (get latency-ms data)),
          cpu-sum: (+ (get cpu-sum acc) (get cpu-percent data)),
          memory-sum: (+ (get memory-sum acc) (get memory-percent data)),
          sample-count: (+ (get sample-count acc) u1)
        })
        acc))
    acc)
)