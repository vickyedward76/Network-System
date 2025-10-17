# Network Node Performance Smart Contract

## Overview

A blockchain-based infrastructure monitoring system that tracks node performance metrics, validates against configurable thresholds, generates automated alerts for threshold violations, and provides comprehensive health scoring for distributed network infrastructure.

## Features

- Node registration and management
- Real-time performance metrics tracking
- Configurable threshold-based alerting
- Automated health scoring
- Historical metrics storage
- Alert management and resolution
- Bulk operations support
- System-wide health monitoring

## Architecture

### Data Structures

**node-registry**
Stores registered network nodes with configuration details including name, IP address, status, and timestamps.

**performance-metrics**
Time-series storage for node performance measurements including latency, packet loss, bandwidth, CPU, memory, and uptime.

**threshold-settings**
Configurable limits for each node that trigger alerts when exceeded.

**alert-registry**
Tracks all generated alerts with severity levels, categories, resolution status, and timestamps.

## Core Functions

### Administrative Functions

#### register-node
Adds a new node to the monitoring system.

**Parameters:**
- node-id: Unique identifier (max 64 characters)
- node-name: Descriptive name (max 128 characters)
- ip-address: Node IP address (max 45 characters)

**Returns:** node-id on success

**Access:** Admin only

#### unregister-node
Removes a node from the monitoring system.

**Parameters:**
- node-id: Node identifier to remove

**Returns:** true on success

**Access:** Admin only

#### update-node-status
Updates the operational status of a node.

**Parameters:**
- node-id: Node identifier
- new-status: Status string (max 16 characters)

**Returns:** true on success

**Access:** Admin only

#### bulk-update-status
Updates status for multiple nodes simultaneously.

**Parameters:**
- node-list: List of up to 10 node IDs
- new-status: Status to apply to all nodes

**Returns:** Object with updated count

**Access:** Admin only

### Threshold Management

#### set-thresholds
Configures performance thresholds for alert generation.

**Parameters:**
- node-id: Target node identifier
- max-latency: Maximum acceptable latency in milliseconds
- max-packet-loss: Maximum packet loss percentage (0-100)
- min-bandwidth: Minimum bandwidth in Mbps
- max-cpu: Maximum CPU utilization percentage (0-100)
- max-memory: Maximum memory utilization percentage (0-100)
- min-uptime: Minimum required uptime in seconds

**Returns:** true on success

**Access:** Admin only

**Validation:**
- Percentage values must be between 0-100
- All threshold values must be positive
- Node must exist in registry

### Metrics Recording

#### record-metrics
Records performance metrics and automatically validates against configured thresholds.

**Parameters:**
- node-id: Node identifier
- latency-ms: Current latency in milliseconds
- packet-loss-percent: Current packet loss percentage
- bandwidth-mbps: Current bandwidth in Mbps
- cpu-percent: Current CPU utilization percentage
- memory-percent: Current memory utilization percentage
- uptime-seconds: Current uptime in seconds

**Returns:** Timestamp of recorded metrics

**Access:** Admin only

**Behavior:**
- Stores metrics with current block height as timestamp
- Automatically generates alerts if thresholds are violated
- Validates percentage values are within 0-100 range

### Alert Management

#### resolve-alert
Marks an alert as resolved.

**Parameters:**
- alert-id: Identifier of alert to resolve

**Returns:** true on success

**Access:** Admin only

#### count-active-alerts
Counts unresolved alerts for a specific node.

**Parameters:**
- node-id: Node identifier

**Returns:** Count of active alerts

#### get-alert-history
Retrieves complete alert history for a node.

**Parameters:**
- node-id: Node identifier

**Returns:** Object containing list of alert IDs

### Health and Monitoring

#### get-health-score
Calculates health score based on threshold compliance.

**Parameters:**
- node-id: Node identifier

**Returns:** Health score (0-100)

**Scoring:**
- 20 points: Latency within threshold
- 20 points: Packet loss within threshold
- 20 points: Bandwidth meets minimum
- 20 points: CPU within threshold
- 20 points: Memory within threshold

#### get-system-health
Provides comprehensive system health overview.

**Returns:** Object containing:
- node-count: Total registered nodes
- alert-count: Total alerts generated
- active-alerts: Currently unresolved alerts
- health-percent: Overall system health percentage
- status: "healthy", "warning", "critical", or "no-nodes-registered"

**Health Status:**
- healthy: 80% or above
- warning: 50-79%
- critical: Below 50%

#### get-average-metrics
Calculates average metrics over a time period.

**Parameters:**
- node-id: Node identifier
- time-range: Number of blocks to average over

**Returns:** Object with averaged metrics and sample count

### Query Functions

#### get-node-info
Retrieves complete node information.

**Parameters:**
- node-id: Node identifier

**Returns:** Node registry entry or none

#### get-latest-metrics
Gets the most recent metrics for a node.

**Parameters:**
- node-id: Node identifier

**Returns:** Latest metrics or none

#### get-metrics-at-time
Retrieves historical metrics at a specific timestamp.

**Parameters:**
- node-id: Node identifier
- timestamp: Block height timestamp

**Returns:** Metrics at specified time or none

#### get-thresholds
Gets configured thresholds for a node.

**Parameters:**
- node-id: Node identifier

**Returns:** Threshold settings or none

#### get-alert-info
Retrieves detailed information about a specific alert.

**Parameters:**
- alert-id: Alert identifier

**Returns:** Alert details or none

#### get-system-stats
Returns overall system statistics.

**Returns:** Object containing node count, alert count, and next alert ID

#### get-metrics-range
Retrieves metrics within a specified time range.

**Parameters:**
- node-id: Node identifier
- start-time: Starting block height
- end-time: Ending block height

**Returns:** Object containing list of metrics in range

## Alert Categories

The system generates alerts for the following conditions:

- **high-network-latency** (critical): Latency exceeds maximum threshold
- **excessive-packet-loss** (critical): Packet loss exceeds maximum threshold
- **insufficient-bandwidth** (warning): Bandwidth falls below minimum threshold
- **high-cpu-utilization** (warning): CPU usage exceeds maximum threshold
- **high-memory-utilization** (warning): Memory usage exceeds maximum threshold
- **insufficient-uptime** (warning): Uptime falls below minimum threshold

## Error Codes

- **ERR-UNAUTHORIZED-ACCESS (100):** Caller lacks administrative privileges
- **ERR-INVALID-METRIC-DATA (101):** Provided metric data is invalid
- **ERR-NODE-NOT-FOUND (102):** Specified node does not exist
- **ERR-INVALID-THRESHOLD-VALUES (103):** Threshold values are invalid
- **ERR-ALERT-NOT-FOUND (104):** Specified alert does not exist
- **ERR-DUPLICATE-NODE-ID (105):** Node ID already exists in registry

## Usage Example

### 1. Register a Node

```clarity
(register-node "node-001" "Primary Server" "192.168.1.100")
```

### 2. Set Thresholds

```clarity
(set-thresholds 
  "node-001"
  u100    ;; max-latency (100ms)
  u5      ;; max-packet-loss (5%)
  u100    ;; min-bandwidth (100 Mbps)
  u80     ;; max-cpu (80%)
  u85     ;; max-memory (85%)
  u86400  ;; min-uptime (24 hours)
)
```

### 3. Record Metrics

```clarity
(record-metrics 
  "node-001"
  u45     ;; latency-ms
  u2      ;; packet-loss-percent
  u150    ;; bandwidth-mbps
  u65     ;; cpu-percent
  u70     ;; memory-percent
  u90000  ;; uptime-seconds
)
```

### 4. Check Health Score

```clarity
(get-health-score "node-001")
```

### 5. Monitor System Health

```clarity
(get-system-health)
```

## Security Considerations

- All administrative functions require contract owner privileges
- Input validation on all metric values and thresholds
- Percentage values are constrained to 0-100 range
- Node existence is verified before operations
- Duplicate node IDs are prevented

## Limitations

- Maximum 10 nodes in bulk operations
- Alert history limited to 30 entries per node
- Metrics range queries sample up to 10 time points
- Active alert counting limited to 20 alerts per node
- System health calculation processes up to 50 alerts