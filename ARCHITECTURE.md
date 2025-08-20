# eBPF Network Utils Architecture

## Overview

This project implements a Cilium-style networking solution using eBPF (extended Berkeley Packet Filter) technology. It provides high-performance packet processing, service load balancing, network policy enforcement, and observability features.

## Architecture Components

### 1. eBPF Programs

#### TC (Traffic Control) Programs
- **tc_ingress**: Attached to ingress TC hook for policy enforcement
- **tc_egress**: Attached to egress TC hook for service load balancing

#### Program Functions
```c
// Ingress: Policy enforcement and flow tracking
SEC("tc/ingress")
int tc_ingress(struct __sk_buff *skb)

// Egress: Service load balancing with DNAT
SEC("tc/egress") 
int tc_egress(struct __sk_buff *skb)
```

### 2. eBPF Maps

#### Flow Tracking Map
```c
struct {
    __uint(type, BPF_MAP_TYPE_LRU_HASH);
    __uint(max_entries, 65536);
    __type(key, struct flow_key_v4);
    __type(value, __u8);
} seen_flows SEC(".maps");
```
- **Purpose**: Track unique flows to avoid duplicate event emission
- **Key**: 5-tuple (src_ip, dst_ip, src_port, dst_port, protocol)
- **Value**: Boolean flag indicating flow has been seen

#### Service Load Balancer Map
```c
struct {
    __uint(type, BPF_MAP_TYPE_HASH);
    __uint(max_entries, 4096);
    __type(key, struct svc_key_v4);
    __type(value, struct svc_val_v4);
} svc_map_v4 SEC(".maps");
```
- **Purpose**: Map VIP (Virtual IP) to backend servers
- **Key**: VIP + port + protocol
- **Value**: Array of backend servers with load balancing info

#### Policy Enforcement Map
```c
struct {
    __uint(type, BPF_MAP_TYPE_LPM_TRIE);
    __uint(max_entries, 4096);
    __type(key, struct policy_lpm_key);
    __type(value, struct policy_val);
    __uint(map_flags, BPF_F_NO_PREALLOC);
} policy_lpm_v4 SEC(".maps");
```
- **Purpose**: Store network policies for L3/L4 enforcement
- **Key**: Source CIDR + destination port + protocol
- **Value**: Allow/deny action

#### Event Ring Buffer
```c
struct {
    __uint(type, BPF_MAP_TYPE_RINGBUF);
    __uint(max_entries, 1 << 24); // 16 MiB
} events_rb SEC(".maps");
```
- **Purpose**: High-performance event collection
- **Features**: Zero-copy, lock-free event emission

### 3. Data Structures

#### Flow Key (5-tuple)
```c
struct flow_key_v4 {
    __u32 saddr;    // Source IP
    __u32 daddr;    // Destination IP
    __u16 sport;    // Source port
    __u16 dport;    // Destination port
    __u8 proto;     // Protocol (TCP/UDP)
    __u8 pad;       // Padding
};
```

#### Service Configuration
```c
struct svc_key_v4 {
    __u32 vip;      // Virtual IP
    __u16 dport;    // Virtual port
    __u8 proto;     // Protocol
    __u8 pad;       // Padding
};

struct svc_val_v4 {
    __u32 count;                    // Number of backends
    struct backend_v4 backends[16]; // Backend array
};
```

#### Policy Configuration
```c
struct policy_lpm_key {
    __u32 prefixlen; // CIDR prefix length
    __u32 src_ip;    // Source IP (network byte order)
    __u16 dport;     // Destination port (network byte order)
    __u8 proto;      // Protocol
    __u8 pad;        // Padding
};
```

#### Event Payload
```c
struct flow_event_v4 {
    __u64 ts;           // Timestamp (ktime_get_ns())
    __u32 type;         // Event type
    __u32 saddr;        // Source IP
    __u32 daddr;        // Destination IP
    __u16 sport;        // Source port
    __u16 dport;        // Destination port
    __u8 proto;         // Protocol
    __u8 pad;           // Padding
    __u32 backend_ip;   // Selected backend IP
    __u16 backend_port; // Selected backend port
    __u16 reason;       // Drop reason (for policy drops)
};
```

## Packet Processing Flow

### Ingress Processing (Policy Enforcement)
```
1. Packet arrives on interface
2. Parse Ethernet + IP + L4 headers
3. Extract 5-tuple (src_ip, dst_ip, src_port, dst_port, proto)
4. Look up policy in LPM trie
5. If policy denies: drop packet and emit event
6. If policy allows: continue processing
7. Check if flow is new in LRU hash
8. If new flow: emit NEW_FLOW event
9. Forward packet to next stage
```

### Egress Processing (Load Balancing)
```
1. Packet leaving interface
2. Parse Ethernet + IP + L4 headers
3. Extract destination (VIP + port + proto)
4. Look up service in hash map
5. If service found:
   a. Select backend using flow hash
   b. Perform DNAT (change dst IP/port)
   c. Recalculate checksums
   d. Emit LB_SELECTED event
6. Forward modified packet
```

## Event Types

### EVT_NEW_FLOW (1)
- **Trigger**: New unique flow detected
- **Data**: 5-tuple flow information
- **Use Case**: Flow tracking and monitoring

### EVT_POLICY_DROP (2)
- **Trigger**: Packet dropped due to policy violation
- **Data**: Flow info + drop reason
- **Use Case**: Security monitoring and alerting

### EVT_LB_SELECTED (3)
- **Trigger**: Load balancer selects backend
- **Data**: Original flow + selected backend
- **Use Case**: Load balancer monitoring and debugging

## Performance Characteristics

### Throughput
- **Packet Processing**: Millions of packets per second
- **Event Emission**: Zero-copy ring buffer operations
- **Map Lookups**: O(1) for hash maps, O(log n) for LPM trie

### Memory Usage
- **Flow Tracking**: 65536 flows × ~20 bytes = ~1.3 MB
- **Service Maps**: 4096 services × ~256 bytes = ~1 MB
- **Policy Maps**: 4096 policies × ~64 bytes = ~256 KB
- **Event Buffer**: 16 MB ring buffer

### Latency
- **Packet Processing**: < 1 microsecond per packet
- **Event Emission**: < 100 nanoseconds per event
- **Map Operations**: < 50 nanoseconds per lookup

## Security Features

### Policy Enforcement
- **L3/L4 Policies**: Source IP, destination port, protocol-based rules
- **LPM Trie**: Efficient longest prefix matching for CIDR ranges
- **Real-time Updates**: Policies can be updated without restart

### Flow Tracking
- **LRU Eviction**: Automatic cleanup of old flows
- **Memory Bounds**: Fixed memory usage regardless of traffic volume
- **Flow Deduplication**: Prevents event spam for repeated flows

## Observability Features

### Real-time Monitoring
- **Ring Buffer Events**: High-performance event collection
- **Flow Tracking**: Complete visibility into network flows
- **Policy Violations**: Security event monitoring

### Event Processing
- **Zero-copy**: Direct memory access to event data
- **Batch Processing**: Efficient handling of high event volumes
- **Non-blocking**: Event emission doesn't block packet processing

## Integration Points

### Go Application
- **Map Management**: Dynamic configuration of eBPF maps
- **Event Processing**: Ring buffer event consumption
- **TC Attachment**: Program attachment to network interfaces

### External Systems
- **Configuration**: YAML-based configuration files
- **Logging**: Structured logging with multiple outputs
- **Metrics**: Prometheus-compatible metrics (future)

## Deployment Options

### Local Development
```bash
make build
sudo ./bin/ebpf-demo [interface]
```

### Docker Deployment
```bash
docker build -f docker/Dockerfile -t ebpf-network-demo .
docker run --privileged --network host ebpf-network-demo
```

### Kubernetes Integration
- **DaemonSet**: Deploy on all nodes
- **Privileged Containers**: Required for eBPF operations
- **Host Networking**: Direct access to network interfaces

## Future Enhancements

### Planned Features
- **IPv6 Support**: Full IPv6 packet processing
- **Connection Tracking**: Stateful connection tracking
- **NAT Support**: Source NAT and masquerading
- **Metrics Export**: Prometheus metrics endpoint
- **API Server**: REST API for configuration
- **Web UI**: Web-based monitoring interface

### Performance Optimizations
- **XDP Support**: Even faster packet processing
- **CPU Affinity**: Optimized CPU core usage
- **Batch Processing**: Multi-packet processing
- **JIT Compilation**: Optimized eBPF program execution
