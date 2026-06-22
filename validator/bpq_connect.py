#!/usr/bin/env python3
"""Drive the linbpq node over Telnet: log in, connect out the AXUDP port to the
F6FBB BBS (Q0FBB-1), and assert F6FBB answers (its FBB [SID] / banner). Exit 0=PASS.

Observed linbpq telnet flow:
  <IAC negotiation>user:  -> admin
  password:              -> changeme
  Connected to Q0BPQ's Telnet Server   (now at the node)
  C 2 Q0FBB-1            -> connect out AXIP port 2 to the BBS
"""
import socket, sys, time, re

HOST   = sys.argv[1] if len(sys.argv) > 1 else "127.0.0.1"
PORT   = int(sys.argv[2]) if len(sys.argv) > 2 else 8010
USER   = sys.argv[3] if len(sys.argv) > 3 else "admin"
PASS   = sys.argv[4] if len(sys.argv) > 4 else "changeme"
TARGET = sys.argv[5] if len(sys.argv) > 5 else "Q0FBB-1"
AXPORT = sys.argv[6] if len(sys.argv) > 6 else "2"

def strip_telnet(b: bytes) -> bytes:
    out = bytearray(); i = 0
    while i < len(b):
        if b[i] == 0xff and i + 2 < len(b):   # IAC + cmd + opt
            i += 3; continue
        out.append(b[i]); i += 1
    return bytes(out)

def expect(s, pats, t=20):
    s.settimeout(1.0); buf = ""; end = time.time() + t
    while time.time() < end:
        try: d = s.recv(4096)
        except socket.timeout: d = b""
        if d:
            txt = strip_telnet(d).decode("latin1", "replace")
            buf += txt; sys.stdout.write(txt); sys.stdout.flush()
            for p in pats:
                if re.search(p, buf, re.I): return buf
    return buf

s = socket.create_connection((HOST, PORT), timeout=20)
expect(s, [r"user:"], 10);     s.sendall((USER + "\r\n").encode())
expect(s, [r"password:"], 10); s.sendall((PASS + "\r\n").encode())
expect(s, [r"Connected to .*Telnet|\)\s*>|}"], 15)

print(f"\n--- C {AXPORT} {TARGET} ---")
s.sendall((f"C {AXPORT} {TARGET}\r\n").encode())
out  = expect(s, [r"\[FBB-", r"Welcome", r"de\s+Q0FBB", r"Q0FBB.*BBS",
                  r"Failure|Busy|Sorry|Invalid|No such|Retried"], 50)
out += expect(s, [r">\s*$", r"\$\s*$"], 8)
s.sendall(b"BYE\r\n"); time.sleep(1); s.close()

if re.search(r"\[FBB-", out) or re.search(r"de\s+Q0FBB", out, re.I) or re.search(r"Welcome", out, re.I):
    print("\n=== VALIDATION PASS: F6FBB answered over AXUDP (FBB SID/banner seen) ===")
    sys.exit(0)
print("\n=== VALIDATION INCONCLUSIVE: no FBB SID/banner observed ===")
sys.exit(2)
