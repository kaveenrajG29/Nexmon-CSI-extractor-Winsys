#!/bin/bash
# Run on the LAPTOP. Unattended CSI test: joins winsys, sends traffic, checks for CSI
# with and without the MAC filter, logs everything, then switches back to iitmwifi.
# Usage: ./test_csi.sh      (asks for the sudo password once at the start)

TX_SSID=winsys
HOME_SSID=iitmwifi
MAC=a8:5e:45:95:c0:1c
CHAN=149/80
DIR=$HOME/Desktop/router_setup
OUT=$DIR/csi_test_log.txt

sudo -v || exit 1
exec > >(tee "$OUT") 2>&1
echo "=== test_csi $(date) ==="

# Count CSI packets on the router for N seconds
count_csi() {
    ssh asus "/jffs/tcpdump -i eth6 -n -c 20 dst port 5500 > /tmp/csi_t.txt 2>&1 & P=\$!; sleep $1; kill \$P 2>/dev/null; sleep 1; cat /tmp/csi_t.txt"
}

echo "--- 1. Monitor router state"
ssh asus '/usr/sbin/wl -i eth6 ver | tail -1; echo "monitor=$(/usr/sbin/wl -i eth6 monitor)"; /jffs/nexutil -I eth6 -k'

echo "--- 2. Joining $TX_SSID"
pkill -f "ping -I wlo1" 2>/dev/null; sudo pkill -f "ping -I wlo1" 2>/dev/null
nmcli con up "$TX_SSID"
sleep 6
iw dev wlo1 link | grep -E "Connected|SSID|freq|bitrate"
iw dev wlo1 info | grep channel
ip -4 addr show wlo1 | grep inet
ip route show dev wlo1
GW=$(ip route show dev wlo1 | awk '/default/ {print $3; exit}')
TARGET=${GW:-192.168.10.1}
echo "Traffic target: $TARGET (gateway from DHCP: ${GW:-none})"

echo "--- 3. Can we reach the transmitter?"
ping -c 3 -W 1 -I wlo1 "$TARGET"
ip neigh show dev wlo1

echo "--- 4. Starting traffic"
sudo ping -q -I wlo1 -i 0.02 "$TARGET" > /tmp/csi_ping.txt 2>&1 &
sleep 2

echo "--- 5. CSI with MAC filter $MAC (8 s)"
count_csi 8

echo "--- 6. CSI with NO MAC filter (8 s)"
"$DIR/start_csi.sh" "$CHAN" none
count_csi 8

echo "--- 7. Restoring MAC filter"
"$DIR/start_csi.sh" "$CHAN" "$MAC" > /dev/null

echo "--- 8. Stopping traffic"
sudo pkill -INT -f "ping -q -I wlo1"
sleep 1
cat /tmp/csi_ping.txt

echo "--- 9. Back to $HOME_SSID"
nmcli con up "$HOME_SSID"
echo "=== Done. Log saved in $OUT ==="
