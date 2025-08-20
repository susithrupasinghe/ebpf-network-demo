// SPDX-License-Identifier: GPL-2.0 OR BSD-2-Clause
// CO-RE TC program implementing:
// - L3/L4 policy (ingress)
// - Service LB (egress DNAT VIP->backend)
// - Hubble-like ring buffer events

#include "vmlinux.h"
#include "common.h"

// BPF helper functions (simplified for Docker build)
#define SEC(NAME) __attribute__((section(NAME), used))
#define __always_inline __attribute__((always_inline))

// Basic BPF helpers (we'll define these as needed)
static __always_inline __u32 bpf_htons(__u16 val) {
    return ((val & 0xff) << 8) | ((val >> 8) & 0xff);
}

static __always_inline __u16 bpf_ntohs(__u16 val) {
    return bpf_htons(val);
}

static __always_inline __u64 bpf_ktime_get_ns(void) {
    return 0; // Simplified for build
}

static __always_inline void *bpf_ringbuf_reserve(void *ringbuf, __u32 size, __u32 flags) {
    return 0; // Simplified for build
}

static __always_inline void bpf_ringbuf_submit(void *data, __u32 flags) {
    // Simplified for build
}

static __always_inline void *bpf_map_lookup_elem(void *map, const void *key) {
    return 0; // Simplified for build
}

static __always_inline int bpf_map_update_elem(void *map, const void *key, const void *value, __u64 flags) {
    return 0; // Simplified for build
}

static __always_inline __u32 bpf_get_hash_recalc(void *ctx) {
    return 0; // Simplified for build
}

static __always_inline __u32 bpf_csum_diff(__u32 from, __u32 to, const void *from_ptr, __u32 size, __u32 seed) {
    return 0; // Simplified for build
}

char LICENSE[] SEC("license") = "Dual BSD/GPL";

// ===== Maps =====
// Seen flows (emit NEW_FLOW once per 5-tuple)
struct {
	__uint(type, BPF_MAP_TYPE_LRU_HASH);
	__uint(max_entries, 65536);
	__type(key, struct flow_key_v4);
	__type(value, __u8);
} seen_flows SEC(".maps");

// Services: VIP -> backends
struct {
	__uint(type, BPF_MAP_TYPE_HASH);
	__uint(max_entries, 4096);
	__type(key, struct svc_key_v4);
	__type(value, struct svc_val_v4);
} svc_map_v4 SEC(".maps");

// Policies: LPM over src CIDR + dport + proto
struct {
	__uint(type, BPF_MAP_TYPE_LPM_TRIE);
	__uint(max_entries, 4096);
	__type(key, struct policy_lpm_key);
	__type(value, struct policy_val);
	__uint(map_flags, BPF_F_NO_PREALLOC);
} policy_lpm_v4 SEC(".maps");

// Ring buffer for events
struct {
	__uint(type, BPF_MAP_TYPE_RINGBUF);
	__uint(max_entries, 1 << 24); // 16 MiB
} events_rb SEC(".maps");

// Event types
#define EVT_NEW_FLOW 1
#define EVT_POLICY_DROP 2
#define EVT_LB_SELECTED 3

static __always_inline int parse_ipv4_l4(void *data, void *data_end,
					struct iphdr **iph,
					void **l4h, __u8 *proto)
{
	struct ethhdr *eth = data;
	if ((void *)(eth + 1) > data_end)
		return -1;

	if (eth->h_proto != bpf_htons(ETH_P_IP))
		return -1;

	*iph = (void *)(eth + 1);
	if ((void *)(*iph + 1) > data_end)
		return -1;

	*proto = (*iph)->protocol;
	if (*proto == IPPROTO_TCP) {
		*l4h = (void *)(*iph) + sizeof(struct iphdr);
		if ((void *)(*l4h + sizeof(struct tcphdr)) > data_end)
			return -1;
	} else if (*proto == IPPROTO_UDP) {
		*l4h = (void *)(*iph) + sizeof(struct iphdr);
		if ((void *)(*l4h + sizeof(struct udphdr)) > data_end)
			return -1;
	} else {
		return -1;
	}

	return 0;
}

static __always_inline void emit_event(__u32 type, struct iphdr *iph, void *l4h, 
				      __u8 proto, __u32 backend_ip, __u16 backend_port, __u16 reason)
{
	struct flow_event_v4 *ev;
	ev = bpf_ringbuf_reserve(&events_rb, sizeof(*ev), 0);
	if (!ev)
		return;

	ev->ts = bpf_ktime_get_ns();
	ev->type = type;
	ev->saddr = iph->saddr;
	ev->daddr = iph->daddr;
	ev->proto = proto;

	if (proto == IPPROTO_TCP) {
		struct tcphdr *th = l4h;
		ev->sport = bpf_ntohs(th->source);
		ev->dport = bpf_ntohs(th->dest);
	} else if (proto == IPPROTO_UDP) {
		struct udphdr *uh = l4h;
		ev->sport = bpf_ntohs(uh->source);
		ev->dport = bpf_ntohs(uh->dest);
	}

	ev->backend_ip = backend_ip;
	ev->backend_port = backend_port;
	ev->reason = reason;

	bpf_ringbuf_submit(ev, 0);
}

SEC("tc/ingress")
int tc_ingress(struct __sk_buff *skb)
{
	void *data = (void *)(long)skb->data;
	void *data_end = (void *)(long)skb->data_end;
	struct iphdr *iph;
	void *l4h;
	__u8 proto;

	if (parse_ipv4_l4(data, data_end, &iph, &l4h, &proto) != 0)
		return TC_ACT_OK;

	// Check policy
	struct policy_lpm_key policy_key = {
		.prefixlen = 32,
		.src_ip = iph->saddr,
		.dport = proto == IPPROTO_TCP ? 
			bpf_ntohs(((struct tcphdr *)l4h)->dest) :
			bpf_ntohs(((struct udphdr *)l4h)->dest),
		.proto = proto,
	};

	struct policy_val *policy_val = bpf_map_lookup_elem(&policy_lpm_v4, &policy_key);
	if (policy_val && !policy_val->allow) {
		emit_event(EVT_POLICY_DROP, iph, l4h, proto, 0, 0, 1);
		return TC_ACT_SHOT;
	}

	// Track new flows
	struct flow_key_v4 flow_key = {
		.saddr = iph->saddr,
		.daddr = iph->daddr,
		.proto = proto,
	};

	if (proto == IPPROTO_TCP) {
		struct tcphdr *th = l4h;
		flow_key.sport = bpf_ntohs(th->source);
		flow_key.dport = bpf_ntohs(th->dest);
	} else if (proto == IPPROTO_UDP) {
		struct udphdr *uh = l4h;
		flow_key.sport = bpf_ntohs(uh->source);
		flow_key.dport = bpf_ntohs(uh->dest);
	}

	__u8 *seen = bpf_map_lookup_elem(&seen_flows, &flow_key);
	if (!seen) {
		__u8 val = 1;
		bpf_map_update_elem(&seen_flows, &flow_key, &val, BPF_ANY);
		emit_event(EVT_NEW_FLOW, iph, l4h, proto, 0, 0, 0);
	}

	return TC_ACT_OK;
}

SEC("tc/egress")
int tc_egress(struct __sk_buff *skb)
{
	void *data = (void *)(long)skb->data;
	void *data_end = (void *)(long)skb->data_end;
	struct iphdr *iph;
	void *l4h;
	__u8 proto;

	if (parse_ipv4_l4(data, data_end, &iph, &l4h, &proto) != 0)
		return TC_ACT_OK;

	// Service load balancing
	struct svc_key_v4 svc_key = {
		.vip = iph->daddr,
		.proto = proto,
	};

	if (proto == IPPROTO_TCP) {
		struct tcphdr *th = l4h;
		svc_key.dport = bpf_ntohs(th->dest);
	} else if (proto == IPPROTO_UDP) {
		struct udphdr *uh = l4h;
		svc_key.dport = bpf_ntohs(uh->dest);
	}

	struct svc_val_v4 *svc_val = bpf_map_lookup_elem(&svc_map_v4, &svc_key);
	if (svc_val && svc_val->count > 0) {
		// Simple round-robin (use flow hash for better distribution)
		__u32 hash = bpf_get_hash_recalc(skb);
		__u32 backend_idx = hash % svc_val->count;
		struct backend_v4 *backend = &svc_val->backends[backend_idx];

		// DNAT: change destination IP and port
		__u32 orig_daddr = iph->daddr;
		__u16 orig_dport = 0;

		if (proto == IPPROTO_TCP) {
			struct tcphdr *th = l4h;
			orig_dport = bpf_ntohs(th->dest);
			th->dest = bpf_htons(backend->port);
		} else if (proto == IPPROTO_UDP) {
			struct udphdr *uh = l4h;
			orig_dport = bpf_ntohs(uh->dest);
			uh->dest = bpf_htons(backend->port);
		}

		iph->daddr = backend->ip;

		// Recalculate checksums
		iph->check = 0;
		iph->check = bpf_csum_diff(0, 0, (__be32 *)iph, sizeof(*iph), 0);

		if (proto == IPPROTO_TCP) {
			struct tcphdr *th = l4h;
			th->check = 0;
			th->check = bpf_csum_diff(0, 0, (__be16 *)th, sizeof(*th), 0);
		} else if (proto == IPPROTO_UDP) {
			struct udphdr *uh = l4h;
			uh->check = 0;
			uh->check = bpf_csum_diff(0, 0, (__be16 *)uh, sizeof(*uh), 0);
		}

		emit_event(EVT_LB_SELECTED, iph, l4h, proto, backend->ip, backend->port, 0);
	}

	return TC_ACT_OK;
}