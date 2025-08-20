#!/bin/bash

set -e

echo "🚀 Setting up eBPF Network Utils Development Environment"

# Check if running as root
if [[ $EUID -eq 0 ]]; then
   echo "❌ This script should not be run as root"
   exit 1
fi

# Detect OS
if [[ "$OSTYPE" == "linux-gnu"* ]]; then
    OS="linux"
elif [[ "$OSTYPE" == "darwin"* ]]; then
    OS="macos"
else
    echo "❌ Unsupported OS: $OSTYPE"
    exit 1
fi

echo "📋 Detected OS: $OS"

# Install Go if not present
if ! command -v go &> /dev/null; then
    echo "📦 Installing Go..."
    if [[ "$OS" == "linux" ]]; then
        # Install Go on Linux
        wget https://go.dev/dl/go1.22.0.linux-amd64.tar.gz
        sudo tar -C /usr/local -xzf go1.22.0.linux-amd64.tar.gz
        echo 'export PATH=$PATH:/usr/local/go/bin' >> ~/.bashrc
        export PATH=$PATH:/usr/local/go/bin
        rm go1.22.0.linux-amd64.tar.gz
    elif [[ "$OS" == "macos" ]]; then
        # Install Go on macOS
        brew install go
    fi
else
    echo "✅ Go is already installed: $(go version)"
fi

# Install Docker if not present
if ! command -v docker &> /dev/null; then
    echo "📦 Installing Docker..."
    if [[ "$OS" == "linux" ]]; then
        curl -fsSL https://get.docker.com -o get-docker.sh
        sudo sh get-docker.sh
        sudo usermod -aG docker $USER
        rm get-docker.sh
    elif [[ "$OS" == "macos" ]]; then
        brew install --cask docker
    fi
else
    echo "✅ Docker is already installed: $(docker --version)"
fi

# Install system dependencies (Linux only)
if [[ "$OS" == "linux" ]]; then
    echo "📦 Installing system dependencies..."
    sudo apt-get update
    sudo apt-get install -y \
        clang \
        llvm \
        bpftool \
        make \
        iproute2 \
        libbpf-dev \
        linux-headers-generic \
        wget \
        curl
fi

# Check kernel support
if [[ "$OS" == "linux" ]]; then
    echo "🔍 Checking kernel support..."
    
    # Check kernel version
    KERNEL_VERSION=$(uname -r | cut -d. -f1,2)
    REQUIRED_VERSION="5.4"
    
    if [[ "$(printf '%s\n' "$REQUIRED_VERSION" "$KERNEL_VERSION" | sort -V | head -n1)" != "$REQUIRED_VERSION" ]]; then
        echo "⚠️  Warning: Kernel version $KERNEL_VERSION is older than recommended $REQUIRED_VERSION"
    else
        echo "✅ Kernel version $KERNEL_VERSION is supported"
    fi
    
    # Check BTF support
    if [[ -f "/sys/kernel/btf/vmlinux" ]]; then
        echo "✅ BTF support detected"
    else
        echo "⚠️  Warning: BTF support not detected. Some features may not work."
    fi
fi

# Initialize Go module
echo "📦 Initializing Go module..."
go mod download
go install github.com/cilium/ebpf/cmd/bpf2go@v0.14.0

echo "✅ Setup complete!"
echo ""
echo "🎯 Next steps:"
echo "1. For Docker deployment:"
echo "   docker build -f docker/Dockerfile -t ebpf-network-demo ."
echo "   docker run --privileged --network host ebpf-network-demo"
echo ""
echo "2. For local development:"
echo "   make build"
echo "   sudo ./bin/ebpf-demo"
echo ""
echo "📚 See README.md for detailed usage instructions"
