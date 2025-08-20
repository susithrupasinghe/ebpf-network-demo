#!/bin/bash

set -e

echo "🎭 eBPF Network Utils Demo"
echo "=========================="

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_info() {
    echo -e "${BLUE}ℹ️  $1${NC}"
}

print_success() {
    echo -e "${GREEN}✅ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

# Check if running as root
if [[ $EUID -ne 0 ]]; then
   echo "❌ This demo requires root privileges for eBPF operations"
   echo "Please run with: sudo $0"
   exit 1
fi

# Check if the binary exists
if [[ ! -f "bin/ebpf-demo" ]]; then
    echo "❌ Binary not found. Please build first with: make build"
    exit 1
fi

print_info "Starting eBPF Network Utils Demo..."
echo ""

# Show available interfaces
print_info "Available network interfaces:"
ip link show | grep -E "^[0-9]+:" | awk '{print $2}' | sed 's/://'
echo ""

# Get primary interface (default to eth0)
PRIMARY_INTERFACE=${1:-"eth0"}
print_info "Using interface: $PRIMARY_INTERFACE"

# Check if interface exists
if ! ip link show $PRIMARY_INTERFACE &> /dev/null; then
    print_warning "Interface $PRIMARY_INTERFACE not found, using loopback"
    PRIMARY_INTERFACE="lo"
fi

print_info "Starting eBPF monitoring on $PRIMARY_INTERFACE..."
echo ""

# Start the eBPF demo in background
print_info "Launching eBPF Network Utils..."
./bin/ebpf-demo $PRIMARY_INTERFACE &
EBPF_PID=$!

# Wait a moment for the program to start
sleep 2

print_success "eBPF Network Utils is running (PID: $EBPF_PID)"
echo ""

# Demo scenarios
print_info "Demo Scenarios:"
echo "=================="
echo ""

print_info "1. Flow Detection Demo"
echo "   - The program will detect new network flows"
echo "   - Try generating some network traffic:"
echo "     ping google.com"
echo "     curl http://example.com"
echo "     ssh localhost"
echo ""

print_info "2. Policy Enforcement Demo"
echo "   - Network policies are enforced at the eBPF level"
echo "   - Policies can be configured via eBPF maps"
echo "   - Policy violations are logged as events"
echo ""

print_info "3. Service Load Balancing Demo"
echo "   - Load balancing is performed using DNAT"
echo "   - Backend selection uses flow hashing"
echo "   - Service mappings are stored in eBPF maps"
echo ""

print_info "4. Observability Demo"
echo "   - All events are captured in ring buffers"
echo "   - Real-time flow tracking and monitoring"
echo "   - Hubble-style observability features"
echo ""

print_info "Event Types You'll See:"
echo "==========================="
echo "• EVT_NEW_FLOW (1): New network flow detected"
echo "• EVT_POLICY_DROP (2): Packet dropped due to policy"
echo "• EVT_LB_SELECTED (3): Load balancer selected backend"
echo ""

print_info "Generating test traffic..."
echo ""

# Generate some test traffic
print_info "Pinging localhost..."
ping -c 3 127.0.0.1 &> /dev/null &
PING_PID=$!

print_info "Making HTTP request..."
curl -s http://example.com &> /dev/null &
CURL_PID=$!

# Wait for traffic to complete
wait $PING_PID $CURL_PID

print_success "Test traffic generated!"
echo ""

print_info "Monitoring for 10 seconds..."
echo "Press Ctrl+C to stop the demo"
echo ""

# Monitor for 10 seconds
sleep 10

# Stop the eBPF demo
print_info "Stopping eBPF Network Utils..."
kill $EBPF_PID 2>/dev/null || true

print_success "Demo completed!"
echo ""
print_info "What you just saw:"
echo "• Real-time network flow detection"
echo "• eBPF-based packet processing"
echo "• High-performance event collection"
echo "• Cilium-style networking features"
echo ""

print_info "Next steps:"
echo "1. Configure network policies via eBPF maps"
echo "2. Set up service load balancing"
echo "3. Customize observability features"
echo "4. See README.md for detailed configuration"
echo ""

print_success "Demo finished successfully! 🎉"
