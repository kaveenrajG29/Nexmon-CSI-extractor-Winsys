#!/bin/bash
# Run on the laptop. Streams CSI from the monitor straight into a file. Ctrl+C to stop.
# Usage: ./capture_csi.sh "person 1 - walking"   -> person_1-walking.pcap
#        ./capture_csi.sh                        -> asks for a name (Enter = date and time)
DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd); source "$DIR/config.sh"

NAME="$*"
if [ -z "$NAME" ]; then
    read -r -p "File name (Enter = date and time): " NAME
fi
NAME=$(echo "$NAME" | sed -E 's/ *- */-/g; s/ +/_/g; s/[^A-Za-z0-9_.-]//g')
[ -z "$NAME" ] && NAME="csi_$(date +%Y%m%d_%H%M%S)"
NAME="${NAME%.pcap}"

FILE="$OUT_DIR/$NAME.pcap"
if [ -e "$FILE" ]; then
    FILE="$OUT_DIR/${NAME}_$(date +%Y%m%d_%H%M%S).pcap"
    echo "Note: $NAME.pcap already exists, saving as $(basename "$FILE") instead."
fi
if ! ssh "$MONITOR" 'test -x /jffs/tcpdump'; then
    echo "ERROR: cannot find /jffs/tcpdump on the monitor. Run ./install_monitor.sh"; exit 1
fi

mkdir -p "$OUT_DIR" || exit 1
echo "Saving CSI to: $FILE"
echo "Press Ctrl+C to stop."
trap 'echo; echo "Saved: $FILE ($(du -h "$FILE" | cut -f1))"; exit 0' INT
ssh "$MONITOR" '/jffs/tcpdump -i eth6 -U -w - dst port 5500' > "$FILE"
echo "Saved: $FILE ($(du -h "$FILE" | cut -f1))"
