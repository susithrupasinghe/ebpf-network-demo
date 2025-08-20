# Use real TABs for recipe lines below. If you copied this file and see
# "missing separator" errors, run:  sed -i 's/^  \{4\}/	/' Makefile
# or convert CRLF to LF:  dos2unix Makefile

SHELL := /bin/bash
BPF_CLANG ?= clang
BPF_LLVM_STRIP ?= llvm-strip
BPF_CFLAGS := -O2 -g -target bpf -D__TARGET_ARCH_x86

# BPF headers path - adjust based on your system
BPF_HEADERS ?= /usr/include
LIBBPF_HEADERS ?= /usr/include

.PHONY: all clean vmlinux build generate

all: build

# Optional: generate vmlinux.h only if missing AND /sys/kernel/btf/vmlinux exists.
# During docker build, this path usually doesn't exist, so we skip quietly.
vmlinux:
	@if [ ! -f bpf/vmlinux.h ]; then \
	  if [ -r /sys/kernel/btf/vmlinux ]; then \
	    echo "Generating bpf/vmlinux.h"; \
	    bpftool btf dump file /sys/kernel/btf/vmlinux format c > bpf/vmlinux.h; \
	  else \
	    echo "Skipping vmlinux.h generation (no /sys/kernel/btf/vmlinux)."; \
	  fi; \
	fi

# Generate Go code from BPF
generate: vmlinux
	@echo "Generating Go code from BPF..."
	@mkdir -p bpf
	bpf2go -cc $(BPF_CLANG) -cflags "$(BPF_CFLAGS) -I$(BPF_HEADERS) -I$(LIBBPF_HEADERS) -I./bpf" -target bpfel64 -type datapath datapath ./bpf/datapath.bpf.c || echo "BPF generation failed, using fallback..."

# Build BPF object files
build-bpf: vmlinux
	@echo "Building BPF object files..."
	@mkdir -p bpf
	$(BPF_CLANG) $(BPF_CFLAGS) -I$(BPF_HEADERS) -I$(LIBBPF_HEADERS) -I./bpf -c bpf/datapath.bpf.c -o bpf/datapath.bpf.o
	$(BPF_LLVM_STRIP) -g bpf/datapath.bpf.o || true

# Build Go application
build: generate build-bpf
	@echo "Building Go application..."
	@mkdir -p bin
	GO111MODULE=on go build -o bin/ebpf-demo ./cmd/ebpf-demo

# Install dependencies
deps:
	go mod download
	go install github.com/cilium/ebpf/cmd/bpf2go@v0.14.0

clean:
	rm -f bpf/datapath.bpf.o bpf/vmlinux.h bin/ebpf-demo
	rm -f bpf/datapath_bpfel*.go
	rm -f bpf/datapath_bpfel*.o

# Docker build
docker-build:
	docker build -f docker/Dockerfile -t ebpf-network-demo .

# Run locally
run: build
	sudo ./bin/ebpf-demo

# Run demo
demo: build
	sudo ./scripts/demo.sh

# Setup environment
setup:
	./scripts/setup.sh

# Test environment
test:
	./scripts/test.sh

# Test Docker
test-docker:
	./scripts/test-docker.sh

# Help
help:
	@echo "Available targets:"
	@echo "  build        - Build the application"
	@echo "  clean        - Clean build artifacts"
	@echo "  deps         - Install dependencies"
	@echo "  generate     - Generate Go code from BPF"
	@echo "  docker-build - Build Docker image"
	@echo "  run          - Run the application"
	@echo "  demo         - Run the demo script"
	@echo "  setup        - Setup development environment"
	@echo "  test         - Test the environment"
	@echo "  test-docker  - Test Docker build and run"
	@echo "  help         - Show this help"
