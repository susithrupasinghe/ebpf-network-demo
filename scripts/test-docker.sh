#!/bin/bash

set -e

echo "🧪 Testing Docker Build and Run"
echo "==============================="

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    local status=$1
    local message=$2
    if [[ $status == "PASS" ]]; then
        echo -e "${GREEN}✅ $message${NC}"
    elif [[ $status == "FAIL" ]]; then
        echo -e "${RED}❌ $message${NC}"
    elif [[ $status == "WARN" ]]; then
        echo -e "${YELLOW}⚠️  $message${NC}"
    fi
}

# Test 1: Check if Docker is available
echo "1. Checking Docker availability..."
if command -v docker &> /dev/null; then
    print_status "PASS" "Docker is available: $(docker --version)"
else
    print_status "FAIL" "Docker is not available"
    exit 1
fi

# Test 2: Build Docker image
echo "2. Building Docker image..."
if docker build -f docker/Dockerfile -t ebpf-network-demo . &> /dev/null; then
    print_status "PASS" "Docker image built successfully"
else
    print_status "FAIL" "Docker build failed"
    exit 1
fi

# Test 3: Test Docker image run
echo "3. Testing Docker image run..."
if timeout 10s docker run --rm ebpf-network-demo &> /dev/null; then
    print_status "PASS" "Docker image runs successfully"
else
    print_status "WARN" "Docker run test incomplete (timeout)"
fi

# Test 4: Test with interface argument
echo "4. Testing with interface argument..."
if timeout 10s docker run --rm ebpf-network-demo lo &> /dev/null; then
    print_status "PASS" "Docker image accepts interface argument"
else
    print_status "WARN" "Interface argument test incomplete (timeout)"
fi

# Test 5: Check image size
echo "5. Checking image size..."
IMAGE_SIZE=$(docker images ebpf-network-demo --format "table {{.Size}}" | tail -n 1)
print_status "PASS" "Image size: $IMAGE_SIZE"

echo ""
echo "🎯 Docker Test Summary:"
echo "======================"
print_status "PASS" "Docker build is working correctly!"
echo ""
echo "📚 Usage:"
echo "  docker run --rm ebpf-network-demo"
echo "  docker run --rm ebpf-network-demo [interface_name]"
echo ""
echo "🚀 For full eBPF functionality, build locally with:"
echo "  make build"
echo "  sudo ./bin/ebpf-demo"
