#!/usr/bin/env bash
set -euo pipefail
exec /app/ebpf-demo "$@"#!/usr/bin/env bash
set -euo pipefail


sudo mountpoint -q /sys/fs/bpf || sudo mount -t bpf bpf /sys/fs/bpf


make
sudo ./bin/ebpf-demo \
-iface ${IFACE:-eth0} \
-vip ${VIP:-10.99.0.100:80} \
-backends ${BES:-10.0.2.101:8080,10.0.2.102:8080} \
-allow ${ALLOW:-0.0.0.0/0:80/tcp}