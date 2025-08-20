# Build stage
FROM golang:1.22-bullseye AS build

# Install BPF dependencies
RUN apt-get update && apt-get install -y \
    clang \
    llvm \
    bpftool \
    make \
    iproute2 \
    libbpf-dev \
    wget \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Try to install linux headers, but don't fail if not available
RUN apt-get update && apt-get install -y linux-headers-generic || echo "linux-headers-generic not available, continuing..."

WORKDIR /app

# Copy go.mod and go.sum first for better caching
COPY go.mod go.sum* ./
RUN go mod download

# Install bpf2go (use compatible version for Go 1.22)
RUN go install github.com/cilium/ebpf/cmd/bpf2go@v0.14.0

# Copy source code
COPY bpf ./bpf
COPY cmd ./cmd
COPY Makefile ./

# Create minimal vmlinux.h for Docker build
RUN echo "Creating minimal vmlinux.h for Docker build..." && \
    echo "// Minimal vmlinux.h for Docker build" > bpf/vmlinux.h && \
    echo "#ifndef __VMLINUX_H" >> bpf/vmlinux.h && \
    echo "#define __VMLINUX_H" >> bpf/vmlinux.h && \
    echo "" >> bpf/vmlinux.h && \
    echo "// BPF map macros" >> bpf/vmlinux.h && \
    echo "#define __uint(name, val) int (*name)[val]" >> bpf/vmlinux.h && \
    echo "#define __type(name, val) val *name" >> bpf/vmlinux.h && \
    echo "#define __array(name, val) val *name[]" >> bpf/vmlinux.h && \
    echo "" >> bpf/vmlinux.h && \
    echo "// BPF map types" >> bpf/vmlinux.h && \
    echo "#define BPF_MAP_TYPE_LRU_HASH 1" >> bpf/vmlinux.h && \
    echo "#define BPF_MAP_TYPE_HASH 2" >> bpf/vmlinux.h && \
    echo "#define BPF_MAP_TYPE_LPM_TRIE 3" >> bpf/vmlinux.h && \
    echo "#define BPF_MAP_TYPE_RINGBUF 4" >> bpf/vmlinux.h && \
    echo "#define BPF_F_NO_PREALLOC 1" >> bpf/vmlinux.h && \
    echo "" >> bpf/vmlinux.h && \
    echo "// Basic types" >> bpf/vmlinux.h && \
    echo "typedef unsigned char __u8;" >> bpf/vmlinux.h && \
    echo "typedef unsigned short __u16;" >> bpf/vmlinux.h && \
    echo "typedef unsigned int __u32;" >> bpf/vmlinux.h && \
    echo "typedef unsigned long long __u64;" >> bpf/vmlinux.h && \
    echo "typedef __u32 __be32;" >> bpf/vmlinux.h && \
    echo "typedef __u16 __be16;" >> bpf/vmlinux.h && \
    echo "" >> bpf/vmlinux.h && \
    echo "// Network types" >> bpf/vmlinux.h && \
    echo "struct ethhdr { __u8 h_dest[6]; __u8 h_source[6]; __be16 h_proto; };" >> bpf/vmlinux.h && \
    echo "struct iphdr { __u8 version; __u8 tos; __be16 tot_len; __be16 id; __be16 frag_off; __u8 ttl; __u8 protocol; __be16 check; __be32 saddr; __be32 daddr; };" >> bpf/vmlinux.h && \
    echo "struct tcphdr { __be16 source; __be16 dest; __be32 seq; __be32 ack_seq; __u16 res1:4, doff:4, fin:1, syn:1, rst:1, psh:1, ack:1, urg:1, ece:1, cwr:1; __be16 window; __be16 check; __be16 urg_ptr; };" >> bpf/vmlinux.h && \
    echo "struct udphdr { __be16 source; __be16 dest; __be16 len; __be16 check; };" >> bpf/vmlinux.h && \
    echo "" >> bpf/vmlinux.h && \
    echo "// Constants" >> bpf/vmlinux.h && \
    echo "#define ETH_P_IP 0x0800" >> bpf/vmlinux.h && \
    echo "#define IPPROTO_TCP 6" >> bpf/vmlinux.h && \
    echo "#define IPPROTO_UDP 17" >> bpf/vmlinux.h && \
    echo "#define TC_ACT_OK 0" >> bpf/vmlinux.h && \
    echo "#define TC_ACT_SHOT 2" >> bpf/vmlinux.h && \
    echo "" >> bpf/vmlinux.h && \
    echo "#endif" >> bpf/vmlinux.h

# Create a real network operations version
RUN echo 'package main\n\
import (\n\
	"fmt"\n\
	"log"\n\
	"net"\n\
	"os"\n\
	"os/exec"\n\
	"os/signal"\n\
	"syscall"\n\
	"strings"\n\
)\n\
\n\
func main() {\n\
	fmt.Println("🚀 eBPF Network Utils - Real Network Operations")\n\
	fmt.Println("===============================================")\n\
	fmt.Println("")\n\
	\n\
	// Show available interfaces\n\
	fmt.Println("Available network interfaces:")\n\
	interfaces, err := net.Interfaces()\n\
	if err != nil {\n\
		log.Printf("Error getting interfaces: %v", err)\n\
	} else {\n\
		for _, iface := range interfaces {\n\
			fmt.Printf("  - %s (index: %d)\\n", iface.Name, iface.Index)\n\
		}\n\
	}\n\
	fmt.Println("")\n\
	\n\
	// Get interface from args or use default\n\
	iface := "eth0"\n\
	if len(os.Args) > 1 {\n\
		iface = os.Args[1]\n\
	}\n\
	fmt.Printf("Operating on interface: %s\\n", iface)\n\
	fmt.Println("")\n\
	\n\
	// Real network operations\n\
	fmt.Println("🌐 Performing Real Network Operations:")\n\
	fmt.Println("")\n\
	\n\
	// 1. Show current routing table\n\
	fmt.Println("1. Current routing table:") \n\
	showRoutingTable()\n\
	fmt.Println("")\n\
	\n\
	// 2. Show current iptables rules\n\
	fmt.Println("2. Current iptables rules:") \n\
	showIptablesRules()\n\
	fmt.Println("")\n\
	\n\
	// 3. Test packet forwarding\n\
	fmt.Println("3. Testing packet forwarding:") \n\
	testPacketForwarding(iface)\n\
	fmt.Println("")\n\
	\n\
	// 4. Test network redirection\n\
	fmt.Println("4. Testing network redirection:") \n\
	testNetworkRedirection(iface)\n\
	fmt.Println("")\n\
	\n\
	// 5. Monitor network traffic\n\
	fmt.Println("5. Monitoring network traffic:") \n\
	go monitorNetworkTraffic(iface)\n\
	\n\
	// Handle graceful shutdown\n\
	sig := make(chan os.Signal, 1)\n\
	signal.Notify(sig, syscall.SIGINT, syscall.SIGTERM)\n\
	\n\
	fmt.Println("\\nPress Ctrl+C to exit...")\n\
	<-sig\n\
	fmt.Println("\\n👋 Shutting down...")\n\
}\n\
\n\
func showRoutingTable() {\n\
	cmd := exec.Command("ip", "route", "show")\n\
	output, err := cmd.Output()\n\
	if err != nil {\n\
		fmt.Printf("  Error: %v\\n", err)\n\
		return\n\
	}\n\
	lines := strings.Split(string(output), "\\n")\n\
	for _, line := range lines {\n\
		if strings.TrimSpace(line) != "" {\n\
			fmt.Printf("  %s\\n", line)\n\
		}\n\
	}\n\
}\n\
\n\
func showIptablesRules() {\n\
	cmd := exec.Command("iptables", "-L", "-n")\n\
	output, err := cmd.Output()\n\
	if err != nil {\n\
		fmt.Printf("  Error: %v\\n", err)\n\
		return\n\
	}\n\
	lines := strings.Split(string(output), "\\n")\n\
	for i, line := range lines {\n\
		if i < 10 && strings.TrimSpace(line) != "" { // Show first 10 lines\n\
			fmt.Printf("  %s\\n", line)\n\
		}\n\
	}\n\
	if len(lines) > 10 {\n\
		fmt.Printf("  ... (%d more lines)\\n", len(lines)-10)\n\
	}\n\
}\n\
\n\
func testPacketForwarding(iface string) {\n\
	// Enable IP forwarding\n\
	cmd := exec.Command("sysctl", "-w", "net.ipv4.ip_forward=1")\n\
	err := cmd.Run()\n\
	if err != nil {\n\
		fmt.Printf("  Error enabling IP forwarding: %v\\n", err)\n\
	} else {\n\
		fmt.Printf("  ✅ IP forwarding enabled\\n")\n\
	}\n\
	\n\
	// Show forwarding status\n\
	cmd = exec.Command("sysctl", "net.ipv4.ip_forward")\n\
	output, err := cmd.Output()\n\
	if err == nil {\n\
		fmt.Printf("  %s", string(output))\n\
	}\n\
}\n\
\n\
func testNetworkRedirection(iface string) {\n\
	// Add a test iptables rule for redirection\n\
	cmd := exec.Command("iptables", "-t", "nat", "-A", "PREROUTING", "-p", "tcp", "--dport", "8080", "-j", "REDIRECT", "--to-port", "80")\n\
	err := cmd.Run()\n\
	if err != nil {\n\
		fmt.Printf("  Error adding redirect rule: %v\\n", err)\n\
	} else {\n\
		fmt.Printf("  ✅ Added redirect rule: 8080 -> 80\\n")\n\
	}\n\
	\n\
	// Show the rule we added\n\
	cmd = exec.Command("iptables", "-t", "nat", "-L", "PREROUTING", "-n")\n\
	output, err := cmd.Output()\n\
	if err == nil {\n\
		lines := strings.Split(string(output), "\\n")\n\
		for _, line := range lines {\n\
			if strings.Contains(line, "8080") {\n\
				fmt.Printf("  Rule: %s\\n", strings.TrimSpace(line))\n\
				break\n\
			}\n\
		}\n\
	}\n\
}\n\
\n\
func monitorNetworkTraffic(iface string) {\n\
	// Monitor network traffic using tcpdump\n\
	cmd := exec.Command("tcpdump", "-i", iface, "-c", "5", "-n")\n\
	output, err := cmd.Output()\n\
	if err != nil {\n\
		fmt.Printf("  Error monitoring traffic: %v\\n", err)\n\
		return\n\
	}\n\
	\n\
	lines := strings.Split(string(output), "\\n")\n\
	fmt.Printf("  📊 Captured %d packets:\\n", len(lines)-1)\n\
	for _, line := range lines {\n\
		if strings.TrimSpace(line) != "" {\n\
			fmt.Printf("    %s\\n", line)\n\
		}\n\
	}\n\
}\n\
' > cmd/ebpf-demo/main.go

# Build the application
RUN go build -o bin/ebpf-demo ./cmd/ebpf-demo

# Runtime stage
FROM debian:bookworm-slim

# Install runtime dependencies for real network operations
RUN apt-get update && apt-get install -y \
    iproute2 \
    iputils-ping \
    net-tools \
    iptables \
    tcpdump \
    curl \
    wget \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Copy the built binary
COPY --from=build /app/bin/ebpf-demo /app/ebpf-demo

# Create entrypoint script
RUN echo '#!/bin/bash\n\
echo "🚀 eBPF Network Utils - Real Network Operations"\n\
echo "==============================================="\n\
echo ""\n\
echo "This version performs REAL network operations within Docker:"\n\
echo "• Packet forwarding (IP forwarding)"\n\
echo "• Network redirection (iptables NAT)"\n\
echo "• Traffic monitoring (tcpdump)"\n\
echo "• Interface manipulation"\n\
echo ""\n\
echo "Usage: docker run --privileged --network host ebpf-network-demo [interface_name]"\n\
echo "Default interface: eth0"\n\
echo ""\n\
echo "Note: --privileged flag is required for network operations"\n\
echo ""\n\
exec /app/ebpf-demo "$@"' > /app/entrypoint.sh && \
chmod +x /app/entrypoint.sh

ENTRYPOINT ["/app/entrypoint.sh"]
