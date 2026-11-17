#!/usr/bin/env python3
# Run on the LAPTOP. Quick quality check of a nexmon_csi capture (RT-AC86U, 80 MHz).
# Usage: python3 check_csi.py                     (newest file in ~/Desktop/csi_data)
#        python3 check_csi.py FILE.pcap
import sys, os, glob, struct, collections
import numpy as np

TX_MAC = "a8:5e:45:95:c0:1c"

path = sys.argv[1] if len(sys.argv) > 1 else max(
    glob.glob(os.path.expanduser("~/Desktop/csi_data/*.pcap")), key=os.path.getmtime)
data = open(path, "rb").read()
assert struct.unpack("<I", data[:4])[0] == 0xa1b2c3d4, "not a pcap file"

times, pkts, off = [], [], 24
while off + 16 <= len(data):
    ts, tu, incl, _ = struct.unpack("<IIII", data[off:off + 16])
    off += 16
    times.append(ts + tu / 1e6)
    pkts.append(data[off + 42:off + incl])          # skip Ethernet + IP + UDP headers
    off += incl
pkts = [p for p in pkts if len(p) == 1042 and p[:2] == b"\x11\x11"]
if not pkts:
    sys.exit("FAIL: no CSI packets in " + path)

rssi = np.array([struct.unpack("b", p[2:3])[0] for p in pkts])
macs = collections.Counter(":".join("%02x" % b for b in p[4:10]) for p in pkts)
cores = collections.Counter((struct.unpack("<H", p[12:14])[0] >> 8) & 7 for p in pkts)
chanspec = collections.Counter(struct.unpack("<H", p[14:16])[0] for p in pkts)

H = np.array([np.frombuffer(p[18:], "<u4") for p in pkts]).astype(np.int64)
re, im, e = (H >> 18) & 0x7ff, (H >> 6) & 0x7ff, H & 0x3f
e[e >= 32] -= 64
re[(H & (1 << 29)) != 0] *= -1
im[(H & (1 << 17)) != 0] *= -1
amp = np.abs((re + 1j * im) * np.power(2.0, e))
dur = times[-1] - times[0]
zero = int((amp.sum(1) == 0).sum())

print("File        :", path)
print("CSI packets : %d in %.1f s (%.0f per s)" % (len(pkts), dur, len(pkts) / max(dur, 1e-9)))
print("Source MAC  :", dict(macs))
print("Rx cores    :", dict(sorted(cores.items())))
print("Chanspec    :", {hex(k): v for k, v in chanspec.items()}, "(0xe09b = ch 149, 80 MHz)")
print("RSSI dBm    : mean %.1f" % rssi.mean())
print("Zero packets:", zero)
ok = set(macs) == {TX_MAC} and set(chanspec) == {0xe09b} and zero == 0 and len(cores) == 4
print("RESULT      :", "OK - data looks correct" if ok else "CHECK - see values above")
