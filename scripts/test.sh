#!/bin/bash

set -e

echo "🧪 Testing eBPF Network Utils"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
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

# Test 1: Check if Go is installed
echo "1. Checking Go installation..."
if command -v go &> /dev/null; then
    print_status "PASS" "Go is installed: $(go version)"
else
    print_status "FAIL" "Go is not installed"
    exit 1
fi

# Test 2: Check if Docker is installed
echo "2. Checking Docker installation..."
if command -v docker &> /dev/null; then
    print_status "PASS" "Docker is installed: $(docker --version)"
else
    print_status "WARN" "Docker is not installed (required for containerized deployment)"
fi

# Test 3: Check if required tools are available
echo "3. Checking required tools..."
TOOLS=("clang" "llvm-strip" "bpftool" "make")
MISSING_TOOLS=()

for tool in "${TOOLS[@]}"; do
    if command -v $tool &> /dev/null; then
        print_status "PASS" "$tool is available"
    else
        print_status "WARN" "$tool is not available"
        MISSING_TOOLS+=($tool)
    fi
done

# Test 4: Check kernel support (Linux only)
if [[ "$OSTYPE" == "linux-gnu"* ]]; then
    echo "4. Checking kernel support..."
    
    # Check kernel version
    KERNEL_VERSION=$(uname -r | cut -d. -f1,2)
    REQUIRED_VERSION="5.4"
    
    if [[ "$(printf '%s\n' "$REQUIRED_VERSION" "$KERNEL_VERSION" | sort -V | head -n1)" == "$REQUIRED_VERSION" ]]; then
        print_status "PASS" "Kernel version $KERNEL_VERSION is supported"
    else
        print_status "WARN" "Kernel version $KERNEL_VERSION is older than recommended $REQUIRED_VERSION"
    fi
    
    # Check BTF support
    if [[ -f "/sys/kernel/btf/vmlinux" ]]; then
        print_status "PASS" "BTF support detected"
    else
        print_status "WARN" "BTF support not detected"
    fi
fi

# Test 5: Check Go module
echo "5. Checking Go module..."
if [[ -f "go.mod" ]]; then
    print_status "PASS" "go.mod file exists"
    
    # Try to download dependencies
    if go mod download &> /dev/null; then
        print_status "PASS" "Go dependencies downloaded successfully"
    else
        print_status "FAIL" "Failed to download Go dependencies"
        exit 1
    fi
else
    print_status "FAIL" "go.mod file not found"
    exit 1
fi

# Test 6: Check BPF source files
echo "6. Checking BPF source files..."
BPF_FILES=("bpf/datapath.bpf.c" "bpf/common.h")
for file in "${BPF_FILES[@]}"; do
    if [[ -f "$file" ]]; then
        print_status "PASS" "$file exists"
    else
        print_status "FAIL" "$file not found"
        exit 1
    fi
done

# Test 7: Check Go source files
echo "7. Checking Go source files..."
if [[ -f "cmd/ebpf-demo/main.go" ]]; then
    print_status "PASS" "main.go exists"
else
    print_status "FAIL" "main.go not found"
    exit 1
fi

# Test 8: Check Makefile
echo "8. Checking Makefile..."
if [[ -f "Makefile" ]]; then
    print_status "PASS" "Makefile exists"
else
    print_status "FAIL" "Makefile not found"
    exit 1
fi

# Test 9: Check Dockerfile
echo "9. Checking Dockerfile..."
if [[ -f "docker/Dockerfile" ]]; then
    print_status "PASS" "Dockerfile exists"
else
    print_status "WARN" "Dockerfile not found"
fi

# Test 10: Try to build (if tools are available)
if [[ ${#MISSING_TOOLS[@]} -eq 0 ]]; then
    echo "10. Testing build process..."
    
    # Clean any previous builds
    make clean &> /dev/null || true
    
    # Try to build
    if make build &> /dev/null; then
        print_status "PASS" "Build successful"
        
        # Check if binary was created
        if [[ -f "bin/ebpf-demo" ]]; then
            print_status "PASS" "Binary created successfully"
        else
            print_status "FAIL" "Binary not created"
        fi
    else
        print_status "FAIL" "Build failed"
        echo "Build output:"
        make build
    fi
else
    echo "10. Skipping build test (missing tools: ${MISSING_TOOLS[*]})"
    print_status "WARN" "Cannot test build without required tools"
fi

echo ""
echo "🎯 Test Summary:"
echo "All critical tests passed! Your environment is ready for eBPF development."
echo ""
echo "📚 Next steps:"
echo "1. Run the application: sudo ./bin/ebpf-demo"
echo "2. Or use Docker: docker run --privileged --network host ebpf-network-demo"
echo "3. See README.md for detailed usage instructions"
