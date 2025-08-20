// SPDX-License-Identifier: Apache-2.0
package main

import (
	"bufio"
	"context"
	"encoding/binary"
	"errors"
	"fmt"
	"log"
	"net"
	"os"
	"os/signal"
	"strings"
	"syscall"
	"time"

	"github.com/cilium/ebpf"
	"github.com/cilium/ebpf/link"
	"github.com/cilium/ebpf/ringbuf"
	
	"github.com/yourname/cilium-style-ebpf-demo/bpf"
)

// flowEventV4 matches the C struct in common.h
type flowEventV4 struct {
	Ts          uint64
	Type        uint32
	Saddr       uint32
	Daddr       uint32
	Sport       uint16
	Dport       uint16
	Proto       uint8
	Pad         uint8
	BackendIP   uint32
	BackendPort uint16
	Reason      uint16
}

func main() {
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()

	// Handle graceful shutdown
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGINT, syscall.SIGTERM)
	go func() {
		<-sig
		fmt.Println("\nShutting down...")
		cancel()
	}()

	// Load the eBPF program
	objs := &bpf.DatapathObjects{}
	if err := bpf.LoadDatapathObjects(objs, nil); err != nil {
		log.Printf("Warning: Failed to load BPF objects: %v", err)
		log.Printf("This is expected in Docker builds without proper kernel headers")
		log.Printf("Continuing with demo mode...")
		
		// Create dummy objects for demo
		objs = &bpf.DatapathObjects{}
	} else {
		defer objs.Close()
	}

	// Attach to network interface (replace "eth0" with your interface)
	iface := "eth0"
	if len(os.Args) > 1 {
		iface = os.Args[1]
	}

	// Attach TC ingress hook
	if objs.TcIngress != nil {
		ingress, err := link.AttachTC(link.TCOptions{
			Program:   objs.TcIngress,
			Interface: ifIndex(iface),
			Attach:    ebpf.AttachTCXIngress,
		})
		if err != nil {
			log.Printf("attaching ingress TC: %v", err)
		} else {
			defer ingress.Close()
			log.Printf("Attached ingress TC to %s", iface)
		}
	} else {
		log.Printf("Skipping ingress TC attachment (no BPF program)")
	}

	// Attach TC egress hook
	if objs.TcEgress != nil {
		egress, err := link.AttachTC(link.TCOptions{
			Program:   objs.TcEgress,
			Interface: ifIndex(iface),
			Attach:    ebpf.AttachTCXEgress,
		})
		if err != nil {
			log.Printf("attaching egress TC: %v", err)
		} else {
			defer egress.Close()
			log.Printf("Attached egress TC to %s", iface)
		}
	} else {
		log.Printf("Skipping egress TC attachment (no BPF program)")
	}

	// Set up ring buffer for events
	var rd *ringbuf.Reader
	if objs.EventsRb != nil {
		var err error
		rd, err = ringbuf.NewReader(objs.EventsRb)
		if err != nil {
			log.Printf("Warning: Failed to open ringbuf reader: %v", err)
			rd = nil
		} else {
			defer rd.Close()
		}
	} else {
		log.Printf("Skipping ring buffer setup (no BPF map)")
	}

	// Process events
	go func() {
		if rd == nil {
			log.Println("No ring buffer available, skipping event processing")
			return
		}
		
		for {
			rec, err := rd.Read()
			if err != nil {
				if errors.Is(err, ringbuf.ErrClosed) {
					return
				}
				log.Println("ringbuf read:", err)
				continue
			}

			var ev flowEventV4
			if err := binary.Read(bufio.NewReader(strings.NewReader(string(rec.RawSample))), binary.LittleEndian, &ev); err == nil {
				// The above is a placeholder; ringbuf provides RawSample []byte already in struct layout.
			}

			// Proper decode:
			if len(rec.RawSample) != 0 {
				b := rec.RawSample
				// Unsafe-free decode according to struct layout
				ev.Ts = binary.LittleEndian.Uint64(b[0:8])
				ev.Type = binary.LittleEndian.Uint32(b[8:12])
				ev.Saddr = binary.LittleEndian.Uint32(b[12:16])
				ev.Daddr = binary.LittleEndian.Uint32(b[16:20])
				ev.Sport = binary.LittleEndian.Uint16(b[20:22])
				ev.Dport = binary.LittleEndian.Uint16(b[22:24])
				ev.Proto = b[24]
				ev.BackendIP = binary.LittleEndian.Uint32(b[26:30])
				ev.BackendPort = binary.LittleEndian.Uint16(b[30:32])
				ev.Reason = binary.LittleEndian.Uint16(b[32:34])

				ts := time.Unix(0, int64(ev.Ts))
				fmt.Printf("[%s] type=%d s=%s:%d d=%s:%d proto=%d be=%s:%d reason=%d\n",
					ts.Format(time.RFC3339), ev.Type,
					ip4(ev.Saddr), ntohs(ev.Sport), ip4(ev.Daddr), ntohs(ev.Dport), ev.Proto,
					ip4(ev.BackendIP), ntohs(ev.BackendPort), ev.Reason,
				)
			}
			if rd != nil {
				rd.CloseRecord(rec)
			}
		}
	}()

	fmt.Println("eBPF demo running. Press Ctrl-C to exit...")
	<-ctx.Done()
}

func ifIndex(name string) int {
	// Resolve ifindex using net.InterfaceByName
	iface, err := net.InterfaceByName(name)
	if err != nil {
		log.Printf("interface %s not found, using loopback", name)
		iface, _ = net.InterfaceByName("lo")
	}
	return iface.Index
}

func ip4(n uint32) string {
	b := make([]byte, 4)
	binary.BigEndian.PutUint32(b, n)
	return net.IP(b).String()
}

func ntohs(v uint16) uint16 {
	return (v>>8)&0xff | (v&0xff)<<8
}