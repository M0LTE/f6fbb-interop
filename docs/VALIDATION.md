# Validation evidence

End-to-end validated under **QEMU/TCG** on 2026-06-22 (this host has no `/dev/kvm`
yet — VT-x pending a BIOS enable — so it ran under software emulation; it will be
much faster under KVM, but the result is identical).

Reproduce with: `make all && make interop`

## 1. Guest boot self-test (`rig-selftest.service`)

```
######## RIG-SELFTEST BEGIN ########
-- kernel --        6.18.36
-- ax0 --           ax0  UNKNOWN   (Q0FBB-7, UP)
-- udp/10093 --     OK: ax25ipd udp/10093 listening
-- /proc/net/ax25 --  ax0 Q0FBB-1 *        <- xfbbd LISTENING as Q0FBB-1 on kernel AX.25
-- procs --         ax25ipd -f ... ; xfbbd
-- services --      ax25-up active ; xfbbd active
OK: Q0FBB-1 listening in /proc/net/ax25
######## RIG-SELFTEST RESULT=PASS ########
```

## 2. linbpq (Q0BPQ) → AXUDP → kernel AX.25 → F6FBB (Q0FBB-1)

Driven from the linbpq node over its Telnet interface: `C 2 Q0FBB-1`

```
PDNBPQ:Q0BPQ} Connected to Q0FBB-1
[FBB-7.0.11-AB1FHMRX$]            <- F6FBB SID; trailing '$' = FBB B1F compressed forwarding
Q0FBB BBS, QTH IO91WM.
Hello ???, you are now on channel 1.
Here are 0 active messages, 100 is last message and 80 is the last you have listed.

Assigned channels:
Ch. 1    (AXUDP) :  Q0BPQ-0  - Mon 22/06/26 20:11      <- F6FBB sees the AXUDP peer Q0BPQ-0

This is your first contact with this BBS.
Please enter your first name :
```

The `[FBB-7.0.11-…$]` SID is FBB's compressed-forwarding (B1F) capability
advertisement. A connecting BBS (pdn-bbs / BPQMail) that replies with its own
`[…$]` SID negotiates B1F forwarding from this point — i.e. this proves the
interop surface pdn-bbs targets. Driving a full message transfer additionally
requires configuring a forwarding partner on the peer (see README "Notes").

## Data path proven

```
linbpq Q0BPQ ──AXUDP/UDP10093──▶ f6fbbr0 bridge ──▶ guest:
   ax25ipd ◀▶ /dev/pts/0 ◀▶ kissattach ──▶ ax0 (KERNEL AX.25, 6.18.36) ──▶ xfbbd @ Q0FBB-1
```
