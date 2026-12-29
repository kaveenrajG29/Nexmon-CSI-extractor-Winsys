#!/usr/bin/env python3
"""Run on the laptop. Quick quality check of a recording (RT-AC86U, 80 MHz).

Usage: python3 check_csi.py              (newest file in OUT_DIR)
       python3 check_csi.py FILE.pcap
"""
import collections
import glob
import os
import subprocess
import sys

import numpy as np

from read_csi import read_csi, unpack

here = os.path.dirname(os.path.abspath(__file__))
OUT_DIR, TX_MAC, CHANNEL = subprocess.run(
    ["bash", "-c", 'source "$1/config.sh"; printf "%s\\n" "$OUT_DIR" "$TX_MAC" "$CHANNEL"', "_", here],
    check=True, capture_output=True, text=True).stdout.splitlines()

if len(sys.argv) > 1:
    path = sys.argv[1]
else:
    files = glob.glob(os.path.join(OUT_DIR, "*.pcap"))
    if not files:
        sys.exit("No recordings in " + OUT_DIR)
    path = max(files, key=os.path.getmtime)

r = read_csi(path)
if not len(r):
    sys.exit("FAIL: no CSI packets in " + path)


def channel(spec):
    """Broadcom chanspec -> 'primary channel/bandwidth' for 80 MHz channels."""
    if spec & 0x3800 != 0x2000:
        return "not 80 MHz"
    return "%d/80" % ((spec & 0xFF) - 6 + 4 * ((spec >> 8) & 7))


macs, cores, chans = collections.Counter(), collections.Counter(), collections.Counter()
zero, rssi = 0, 0.0
for i in range(0, len(r), 20000):                      # in blocks, so long recordings fit in memory
    b = r[i:i + 20000]
    macs.update(":".join("%02x" % x for x in m) for m in b["mac"])
    cores.update(((b["core"] >> 8) & 7).tolist())
    chans.update(channel(int(c)) for c in b["chanspec"])
    zero += int((np.abs(unpack(b["csi"])).sum(1) == 0).sum())
    rssi += float(b["rssi"].astype(float).sum())
dur = (int(r["sec"][-1]) - int(r["sec"][0])) + (int(r["usec"][-1]) - int(r["usec"][0])) * 1e-6

print("File        :", path)
print("CSI packets : %d in %.1f s (%.0f per s)" % (len(r), dur, len(r) / max(dur, 1e-9)))
print("Source MAC  :", dict(macs))
print("Rx cores    :", dict(sorted(cores.items())))
print("Channel     :", dict(chans))
print("RSSI dBm    : mean %.1f" % (rssi / len(r)))
print("Zero packets:", zero)
ok = set(macs) <= set(TX_MAC.lower().split(",")) and set(chans) == {CHANNEL} and zero == 0 and len(cores) == 4
print("RESULT      :", "OK - data looks correct" if ok else "CHECK - see values above")
