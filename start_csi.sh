#!/bin/bash
# Run on the laptop. Prepares the monitor for CSI capture. Repeat after every monitor reboot.
# Usage: ./start_csi.sh                              (values from config.sh)
#        ./start_csi.sh 36/80 AA:BB:CC:DD:EE:FF      (other channel and sender)
#        ./start_csi.sh 149/80 none                  (no MAC filter)
DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd); source "$DIR/config.sh"
CHAN=${1:-$CHANNEL}
MAC=${2:-$TX_MAC}
PATCHED=9ac67028
if [ "$MAC" = "AA:BB:CC:DD:EE:FF" ]; then
    echo "ERROR: set TX_MAC in config.sh to your sender's 5 GHz MAC address."; exit 1
fi

echo "1/6 Checking monitor router $MONITOR_IP ..."
if ! ping -c 1 -W 2 "$MONITOR_IP" > /dev/null; then
    echo "ERROR: $MONITOR_IP not reachable. Check the Ethernet cable."; exit 1
fi

echo "2/6 Setting router clock to laptop time ..."
# The clock resets on every reboot, and tcpdump on the router timestamps the CSI
ssh "$MONITOR" "date -u -s '$(date -u '+%Y-%m-%d %H:%M:%S')'" > /dev/null

echo "3/6 Checking firmware ..."
if ! ssh "$MONITOR" '/usr/sbin/wl -i eth6 ver' | grep -q "$PATCHED"; then
    echo "    Original firmware found, loading patched firmware ..."
    ssh "$MONITOR" '/sbin/rmmod dhd; /sbin/insmod /jffs/dhd.ko'
    sleep 15
fi
if ! ssh "$MONITOR" '/usr/sbin/wl -i eth6 ver' | grep -q "$PATCHED"; then
    echo "ERROR: patched firmware is not loaded."; exit 1
fi
# Stop the router's automatic channel selection
ssh "$MONITOR" 'killall acsd 2>/dev/null'

echo "4/6 Making CSI parameters (channel $CHAN, MAC $MAC) ..."
FILTER=""; [ "$MAC" = "none" ] || FILTER="-m $MAC"
PARAMS=$(ssh "$MONITOR" "/jffs/makecsiparams -c $CHAN -C 0xf -N 1 $FILTER")
if [ -z "$PARAMS" ]; then echo "ERROR: makecsiparams failed."; exit 1; fi

echo "5/6 Configuring CSI extractor ..."
if ! ssh "$MONITOR" "/usr/sbin/wl -i eth6 monitor 0; /usr/sbin/wl -i eth6 up; /sbin/ifconfig eth6 up; /jffs/nexutil -I eth6 -s500 -b -l34 -v$PARAMS"; then
    echo "ERROR: nexutil failed."; exit 1
fi

echo "6/6 Enabling monitor mode ..."
ssh "$MONITOR" '/usr/sbin/wl -i eth6 monitor 1'
NOW=$(ssh "$MONITOR" '/jffs/nexutil -I eth6 -k')
echo "    Channel now: $NOW"
case "$NOW" in *" $CHAN"*) ;; *) echo "ERROR: the monitor is not on channel $CHAN."; exit 1;; esac
echo "Done. Start the traffic, then run ./capture_csi.sh"
