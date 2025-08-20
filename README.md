# eBPF Network Utils - Cilium-style Networking

A comprehensive eBPF-based networking solution inspired by Cilium, implementing packet forwarding, service load balancing, network policy enforcement, and observability features.

## Features

### 🚀 Packet Forwarding
- High-performance packet processing using eBPF TC programs
- Support for TCP and UDP protocols
- Efficient packet parsing and routing

### ⚖️ Service Load Balancing
- Layer 4 load balancing with DNAT (Destination Network Address Translation)
- Round-robin backend selection
- Support for multiple backend servers per service
- Automatic checksum recalculation

### 🛡️ Network Policy Enforcement
- L3/L4 policy enforcement using LPM (Longest Prefix Match) trie
- Source IP, destination port, and protocol-based policies
- Real-time policy updates
- Policy violation logging

### 📊 Observability (Hubble-style)
- Ring buffer-based event collection
- Real-time flow tracking
- Policy violation events
- Load balancer selection events
- High-performance event emission

## Architecture

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Ingress TC    │    │   Egress TC     │    │   Ring Buffer   │
│   (Policy)      │    │   (Load Bal.)   │    │   (Events)      │
└─────────────────┘    └─────────────────┘    └─────────────────┘
         │                       │                       │
         ▼                       ▼                       ▼
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│  Policy Maps    │    │  Service Maps   │    │  Flow Tracking  │
│  (LPM Trie)     │    │  (Hash Maps)    │    │  (LRU Hash)     │
└─────────────────┘    └─────────────────┘    └─────────────────┘
```

## Prerequisites

### System Requirements
- Linux kernel 5.4+ with BTF support
- Root/privileged access for eBPF operations
- Go 1.22+ (for local development)
- Docker (for containerized deployment)

### Kernel Features
- BPF Type Format (BTF)
- Traffic Control (TC) hooks
- eBPF maps and programs

## Installation

### Option 1: Docker (Recommended)

```bash
# Build the Docker image
docker build -f docker/Dockerfile -t ebpf-network-demo .

# Run with privileged access
docker run --privileged --network host ebpf-network-demo [interface_name]
```

### Option 2: Local Development

```bash
# Install Go dependencies
go mod download
go install github.com/cilium/ebpf/cmd/bpf2go@latest

# Install system dependencies (Ubuntu/Debian)
sudo apt-get update
sudo apt-get install -y clang llvm bpftool make iproute2 libbpf-dev

# Build the application
make build

# Run with sudo (required for eBPF operations)
sudo ./bin/ebpf-demo [interface_name]
```

## Usage

### Basic Usage

```bash
# Monitor all traffic on eth0
sudo ./bin/ebpf-demo eth0

# Monitor loopback interface
sudo ./bin/ebpf-demo lo

# Use default interface (eth0)
sudo ./bin/ebpf-demo
```

### Configuration

The application uses eBPF maps for configuration:

1. **Policy Configuration**: Add network policies to the LPM trie
2. **Service Configuration**: Configure VIP to backend mappings
3. **Flow Tracking**: Automatic flow tracking with LRU eviction

### Event Types

The application emits three types of events:

1. **EVT_NEW_FLOW (1)**: New flow detected
2. **EVT_POLICY_DROP (2)**: Packet dropped due to policy
3. **EVT_LB_SELECTED (3)**: Load balancer selected backend

## Development

### Project Structure

```
ebpf-network-utils/
├── bpf/                    # eBPF programs and headers
│   ├── datapath.bpf.c     # Main TC programs
│   ├── common.h           # Shared data structures
│   └── vmlinux.h          # Generated kernel headers
├── cmd/ebpf-demo/         # Go application
│   └── main.go           # Main application logic
├── docker/                # Docker configuration
│   └── Dockerfile        # Multi-stage build
├── scripts/               # Utility scripts
├── Makefile              # Build configuration
└── README.md             # This file
```

### Building

```bash
# Install dependencies
make deps

# Build everything
make build

# Clean build artifacts
make clean

# Build Docker image
make docker-build
```

### BPF Development

The BPF programs are written in C and compiled to eBPF bytecode:

```bash
# Generate Go bindings from BPF
make generate

# Build BPF objects only
make build-bpf
```

## Troubleshooting

### Common Issues

1. **Permission Denied**: Ensure running with root privileges
2. **BPF Load Failed**: Check kernel version and BTF support
3. **Interface Not Found**: Verify interface name exists
4. **Docker Build Fails**: Ensure Docker has sufficient resources

### Debug Information

```bash
# Check kernel BTF support
ls /sys/kernel/btf/vmlinux

# Verify BPF support
cat /proc/version
uname -r

# Check interface status
ip link show
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests if applicable
5. Submit a pull request

## License

This project is licensed under the Apache 2.0 License - see the LICENSE file for details.

## Acknowledgments

- Inspired by Cilium's eBPF-based networking
- Uses the excellent cilium/ebpf Go library
- Built with modern eBPF CO-RE (Compile Once, Run Everywhere) techniques
