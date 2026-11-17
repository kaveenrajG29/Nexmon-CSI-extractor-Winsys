#!/bin/bash
# Run on the LAPTOP. Streams CSI from the RT-AC86U straight into a file on the Desktop.
# Nothing is stored on the router. Press Ctrl+C to stop.
# Usage: ./capture_csi.sh "sofa zone - clapping"   -> sofa_zone-clapping.pcap
#        ./capture_csi.sh                          -> asks for a name (Enter = date/time)

OUT_DIR="$HOME/Desktop/csi_data"

NAME="$*"
if [ -z "$NAME" ]; then
    read -r -p "File name (e.g. sofa zone - clapping, Enter = date/time): " NAME
fi
# Tidy the name: spaces around '-' removed, other spaces -> '_', drop unsafe characters
NAME=$(echo "$NAME" | sed -E 's/ *- */-/g; s/ +/_/g; s/[^A-Za-z0-9_.-]//g')
[ -z "$NAME" ] && NAME="csi_$(date +%Y%m%d_%H%M%S)"
NAME="${NAME%.pcap}"

FILE="$OUT_DIR/$NAME.pcap"
if [ -e "$FILE" ]; then
    FILE="$OUT_DIR/${NAME}_$(date +%H%M%S).pcap"
    echo "Note: $NAME.pcap already exists, saving as $(basename "$FILE") instead."
fi

if ! ssh asus 'test -x /jffs/tcpdump'; then
    echo "ERROR: /jffs/tcpdump is missing on the router. Install it first (see guide)."
    exit 1
fi

mkdir -p "$OUT_DIR"
echo "Saving CSI to: $FILE"
echo "Press Ctrl+C to stop."
trap 'echo; echo "Saved: $FILE ($(du -h "$FILE" | cut -f1))"; exit 0' INT
ssh asus '/jffs/tcpdump -i eth6 -U -w - dst port 5500' > "$FILE"
echo "Saved: $FILE ($(du -h "$FILE" | cut -f1))"
