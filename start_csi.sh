#!/bin/bash
# Run on the LAPTOP. Prepares the RT-AC86U (monitor) for CSI capture.
# Usage: ./start_csi.sh                 (channel 149/80, transmitter a8:5e:45:95:c0:1c)
#        ./start_csi.sh 36/80 AA:BB:CC:DD:EE:FF
#        ./start_csi.sh 149/80 none    (no MAC filter)

CHAN=${1:-149/80}
MAC=${2:-a8:5e:45:95:c0:1c}
PATCHED=9ac67028

echo "1/6 Checking monitor router 192.168.1.2 ..."
if ! ping -c 1 -W 2 192.168.1.2 > /dev/null; then
    echo "ERROR: 192.168.1.2 not reachable. Check the Ethernet cable."
    exit 1
fi

echo "2/6 Setting router clock to laptop time ..."
# Router has no internet/NTP, so its clock resets on every reboot. tcpdump on the
# router timestamps the CSI, so copy the laptop's time over (in UTC, so the router's
# time zone setting doesn't matter).
ssh asus "date -u -s '$(date -u '+%Y-%m-%d %H:%M:%S')'" > /dev/null
echo "    Router time: $(ssh asus 'date -u') (laptop: $(date -u))"

echo "3/6 Checking firmware ..."
if ! ssh asus '/usr/sbin/wl -i eth6 ver' | grep -q "$PATCHED"; then
    echo "    Original firmware found, loading patched firmware ..."
    ssh asus '/sbin/rmmod dhd; /sbin/insmod /jffs/dhd.ko'
    sleep 15
fi
if ! ssh asus '/usr/sbin/wl -i eth6 ver' | grep -q "$PATCHED"; then
    echo "ERROR: patched firmware is not loaded."
    exit 1
fi
echo "    Patched firmware OK"

echo "4/6 Making CSI parameters (channel $CHAN, MAC $MAC) ..."
if [ "$MAC" = "none" ]; then
    PARAMS=$(ssh asus "/jffs/makecsiparams -c $CHAN -C 0xf -N 1")
else
    PARAMS=$(ssh asus "/jffs/makecsiparams -c $CHAN -C 0xf -N 1 -m $MAC")
fi
echo "    $PARAMS"

echo "5/6 Configuring CSI extractor ..."
ssh asus "/usr/sbin/wl -i eth6 monitor 0; /usr/sbin/wl -i eth6 up; /sbin/ifconfig eth6 up; /jffs/nexutil -I eth6 -s500 -b -l34 -v$PARAMS"
if [ $? -ne 0 ]; then
    echo "ERROR: nexutil failed. Send this output for help."
    exit 1
fi

echo "6/6 Enabling monitor mode ..."
ssh asus '/usr/sbin/wl -i eth6 monitor 1'
echo "    Channel now: $(ssh asus '/jffs/nexutil -I eth6 -k')"

echo "Done. Now start the transmitter traffic, then run ./capture_csi.sh"
