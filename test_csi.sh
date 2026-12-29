#!/bin/bash
# Run on the laptop, connected to the sender's Wi-Fi, after ./start_csi.sh and ./start_traffic.sh.
# Prints five CSI packets if everything works.
DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd); source "$DIR/config.sh"
OUT=$(timeout 10 ssh "$MONITOR" '/jffs/tcpdump -i eth6 -n -c 5 dst port 5500' 2>/dev/null)
echo "$OUT"
if [ "$(echo "$OUT" | grep -c 'length 1042')" -ge 5 ]; then
    echo "OK: CSI is arriving."
else
    ssh "$MONITOR" 'killall tcpdump 2>/dev/null'
    echo "FAIL: no CSI within 10 seconds. See Troubleshooting in README.md."; exit 1
fi
