// SPDX-License-Identifier: GPL-2.0 OR BSD-2-Clause
struct flow_key_v4 {
__u32 saddr;
__u32 daddr;
__u16 sport;
__u16 dport;
__u8 proto;
__u8 pad;
};


struct backend_v4 {
__u32 ip; // network byte order
__u16 port; // network byte order
__u16 pad;
};


// Service key = VIP + port + proto
struct svc_key_v4 {
__u32 vip;
__u16 dport;
__u8 proto; // 6=tcp,17=udp
__u8 pad;
};


// Simple inline value for demo. In production, use indirection via backend-ID map.
struct svc_val_v4 {
__u32 count; // number of backends in array
struct backend_v4 backends[16]; // demo limit
};


// Network policy key: LPM trie by source CIDR + L4 + proto
// prefixlen applies to src_ip only. dport+proto are exact.
struct policy_lpm_key {
__u32 prefixlen; // 0..32
__u32 src_ip; // network byte order
__u16 dport; // network byte order
__u8 proto; // 6/17
__u8 pad;
};


// Value: 1=allow, 0=deny
struct policy_val { __u8 allow; };


// Observability event payload (ring buffer)
struct flow_event_v4 {
__u64 ts; // ktime_get_ns()
__u32 type; // EVT_*
__u32 saddr;
__u32 daddr;
__u16 sport;
__u16 dport;
__u8 proto;
__u8 pad;
__u32 backend_ip; // set for EVT_LB_SELECTED
__u16 backend_port; // set for EVT_LB_SELECTED
__u16 reason; // set for EVT_DROP
};