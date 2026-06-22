# f6fbb-on-kernel

A reproducible **KVM/QEMU virtual machine running the last Linux kernel that
still ships in-kernel AX.25**, with an **F6FBB (LinFBB) packet BBS** wired to the
kernel AX.25 stack and exposed over **AXUDP (AX.25-over-UDP)** — a stable
reference target for interop-testing [`packet-net/pdn-bbs`](https://github.com/packet-net/pdn-bbs).

> **Status:** built and validated end-to-end — linbpq connects to F6FBB over AXUDP
> and receives its FBB **B1F** SID `[FBB-7.0.11-…$]` + BBS banner. Evidence in
> [`docs/VALIDATION.md`](docs/VALIDATION.md).

**TL;DR:** `make all` builds it · `make run` boots it · `make interop` proves it.
(No `/dev/kvm`? It still runs under QEMU/TCG — just slower; all *builds* are native.)

## Why this exists / the kernel pin

The Linux kernel's amateur-radio subsystem (`net/ax25`, `net/netrom`, `net/rose`
and `drivers/net/hamradio`) was **removed in Linux 7.1** (mainline released
2026-06-14; the removal merged in the 7.1 merge window). Verified directly
against the git history: those paths exist at tag `v7.0` and are gone at `v7.1`.

This rig pins **Linux 6.18 LTS** (`6.18.36`) — the newest *long-term* branch that
still contains AX.25, so the test rig stays buildable and patched for years.
(7.0.x is the literal last feature release with AX.25 but is a short-lived
stable branch; set `KVER=7.0.x` if you want it.)

`pdn-bbs` is a C#/.NET app-layer BBS whose interop contract is **FBB B1F
compressed mail forwarding**, so the real interop surface is BBS↔BBS forwarding —
exactly what a genuine F6FBB exercises.

## Architecture

All traffic transits the **kernel** AX.25 stack — the whole point of the pin.

```
[ m0lte/linbpq container ]            <- validator (Q0BPQ); pdn-bbs later
        │  AXUDP / UDP 10093          (bridge f6fbbr0, host 192.168.76.1)
        ▼
┌──────────── QEMU guest: Linux 6.18.36 + AX.25 (Q0FBB) ───────────────┐
│  ax25ipd  ⇄  /dev/ptmx  ⇄  kissattach → ax0   (KERNEL AX.25)         │
│                                          │  Q0FBB-7 (port call)       │
│                                       xfbbd  listening as Q0FBB-1     │
│                                       (F6FBB / LinFBB BBS)            │
└──────────────────────────────────────────────────────────────────────┘
```

* **ax25ipd** (ve7fet) listens on **UDP/10093**, bridges AXUDP ⇄ KISS via a
  Unix98 pty that **kissattach** binds to `ax0`.
* **xfbbd** (LinFBB) listens for **Q0FBB-1** on `ax0` and speaks FBB B1F.
* The **linbpq** container (peer **Q0BPQ**) connects in over AXUDP to validate.

## Components

| Piece            | Source / version                                  |
|------------------|---------------------------------------------------|
| Kernel           | Linux **6.18.36** (kernel.org), AX.25 built-in    |
| AX.25 userland   | **ve7fet/linuxax25** (libax25, ax25-tools, ax25-apps) from source |
| AXUDP transport  | **ax25ipd** (`socket udp 10093`, `mode tnc`)      |
| BBS              | **LinFBB / F6FBB 7.0.11** (SourceForge) from source |
| Guest base       | Debian 13 (trixie) rootfs via debootstrap         |
| Validator        | **m0lte/linbpq** container + BPQMail              |

### Callsigns

| Role                         | Callsign   |
|------------------------------|------------|
| F6FBB BBS (xfbbd)            | `Q0FBB-1`  |
| F6FBB AX.25 port / node slot | `Q0FBB-7`  |
| linbpq peer node             | `Q0BPQ`    |
| linbpq BPQMail (peer BBS)    | `Q0BPQ-1`  |

(`Q` is internationally unallocated → collision-free test calls.)

## Prerequisites

* Linux host with **KVM** (`/dev/kvm`) for native speed — enable *Intel
  Virtualization Technology* in BIOS if absent. Without it, the rig still runs
  under **QEMU/TCG** (software emulation, just slow). All *builds* are native.
* `qemu-system-x86`, `debootstrap`, `e2fsprogs`, kernel build deps, `docker`,
  passwordless `sudo`.

## Build & run

```bash
make all        # fetch -> kernel -> rootfs -> userland -> configure -> image
make run        # boot the guest (NET=tap; KVM if available, else TCG)
make validate   # start the linbpq peer and drive the AXUDP interop check
```

Knobs: `make run NET=user` (simple user-net + UDP/10093 hostfwd, for a boot
check), `KVER=…`, `MEM=…`, `SMP=…`. Guest serial console autologins as root;
`root` password is `fbb`.

## Repo layout

```
build/    05-fetch 10-kernel 40-rootfs 20-build-in-chroot 50-configure 60-image
config/   guest config (axports, ax25ipd.conf, fbb/*, systemd units, ax25-up.sh)
run/      run-vm.sh (QEMU launcher, KVM-or-TCG, tap/user net)
validator/ bpq32.cfg (Q0BPQ), validate.sh, bpq_connect.py
artifacts/ bzImage-<kver>, f6fbb-guest.ext4   (git-ignored)
work/     source checkouts + rootfs            (git-ignored)
```

## Notes / caveats

* **Interactive node:** the classic `node` program is **not** in the maintained
  ve7fet ax25-tools (only `ax25d`, `netromd`, …). The rig answers the BBS
  callsign directly over AXUDP (which is what B1F forwarding uses). To put an
  interactive node in front of the BBS, add **URONode** and route `Q0FBB-7`→node
  via `ax25d`.
* **FBB-initiated forwarding:** inbound B1F from the peer is accepted out of the
  box (permissive `fbbfwd`, FBB auto-detects a BBS from its SID). To have F6FBB
  *initiate* forwarding, declare a partner in `config/etc/ax25/fbb/forward.sys`.
* This is a **test rig**: weak default password, permissive forwarding — do not
  expose it to a real network unchanged.
