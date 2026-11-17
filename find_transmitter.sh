#!/bin/bash
# Run on the LAPTOP. Joins the transmitter Wi-Fi (winsys), finds its IP and MAC,
# saves everything to ~/Desktop/router_setup/transmitter_info.txt,
# then switches back to campus Wi-Fi (iitmwifi) so you can chat again.

TX_SSID=winsys
HOME_SSID=iitmwifi
OUT=$HOME/Desktop/router_setup/transmitter_info.txt

exec > >(tee "$OUT") 2>&1
echo "=== find_transmitter $(date) ==="

echo "1/5 Setting $TX_SSID to automatic IP (DHCP) ..."
nmcli con mod "$HOME_SSID" connection.autoconnect no
nmcli con mod "$TX_SSID" ipv4.method auto ipv4.addresses "" ipv4.gateway ""

echo "2/5 Connecting to $TX_SSID ..."
nmcli con up "$TX_SSID"
sleep 5
iw dev wlo1 link | grep -E "Connected|SSID|freq"
iw dev wlo1 info | grep channel

echo "3/5 Laptop Wi-Fi address and gateway ..."
ip -4 addr show wlo1 | grep inet
GW=$(ip route show dev wlo1 | awk '/default/ {print $3; exit}')
echo "    Gateway (DHCP): ${GW:-none}"

echo "4/5 Scanning for the transmitter on Wi-Fi ..."
ip neigh flush dev wlo1
SUBNET=$(ip -4 addr show wlo1 | awk '/inet / {split($2,a,"."); print a[1]"."a[2]"."a[3]; exit}')
for net in $SUBNET 192.168.1 192.168.0 192.168.10 192.168.50; do
    for i in $(seq 1 254); do
        ping -c1 -W1 -I wlo1 $net.$i >/dev/null 2>&1 &
    done
    wait
done 2>/dev/null
echo "    Devices answering on wlo1 (IP and MAC):"
ip neigh show dev wlo1 | grep -v FAILED | sed 's/^/    /'
[ -n "$GW" ] && ping -c 2 -I wlo1 "$GW"

echo "5/5 Switching back to $HOME_SSID ..."
nmcli con mod "$HOME_SSID" connection.autoconnect yes
nmcli con up "$HOME_SSID"

echo "=== Done. Results saved in $OUT ==="
