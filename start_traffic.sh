#!/bin/bash
# Run on the laptop. Pings the sender so that it transmits frames. Ctrl+C to stop.
# Usage: ./start_traffic.sh        (500 frames per second)
#        ./start_traffic.sh 50     (50 frames per second)
DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd); source "$DIR/config.sh"
RATE=${1:-500}
[[ "$RATE" =~ ^[1-9][0-9]*$ ]] || { echo "Usage: ./start_traffic.sh [frames per second]"; exit 1; }
sudo ping -I "$WIFI_IF" -i "$(awk -v r="$RATE" 'BEGIN{printf "%.4f", 1/r}')" "$TX_IP"
