#!/bin/bash
# Run on the laptop. Copies the built tools to the monitor's permanent storage (/jffs) and tests them.
DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd); source "$DIR/config.sh"
OUT=$DIR/build/out
for f in dhd.ko nexutil makecsiparams tcpdump; do
    [ -s "$OUT/$f" ] || { echo "ERROR: $OUT/$f is missing. Run ./build_tools.sh first."; exit 1; }
done

echo "1/4 Checking the router ..."
INFO=$(ssh "$MONITOR" 'uname -r; uname -m; /usr/sbin/wl -i eth6 ver') || {
    echo "ERROR: cannot log in with 'ssh $MONITOR' (README, Step 4)."; exit 1; }
echo "$INFO" | sed 's/^/    /'
if ! echo "$INFO" | grep -qx "4.1.27" || ! echo "$INFO" | grep -qx "aarch64" || ! echo "$INFO" | grep -q "10\.10\.122\.20"; then
    echo "ERROR: this router firmware does not match the patch (README, Step 3)."; exit 1
fi

echo "2/4 Copying the tools to /jffs ..."
scp -O "$OUT/dhd.ko" "$OUT/nexutil" "$OUT/makecsiparams" "$OUT/tcpdump" "$MONITOR:/jffs/" || exit 1
ssh "$MONITOR" 'chmod +x /jffs/nexutil /jffs/makecsiparams /jffs/tcpdump' || exit 1

echo "3/4 Loading the patched firmware ..."
ssh "$MONITOR" '/sbin/rmmod dhd; /sbin/insmod /jffs/dhd.ko'
sleep 15
ssh "$MONITOR" '/usr/sbin/wl -i eth6 ver' | grep -q 9ac67028 || {
    echo "ERROR: patched firmware is not loaded. Restart the router and run this script again."; exit 1; }

echo "4/4 Testing the tools ..."
ssh "$MONITOR" "/jffs/makecsiparams -c $CHANNEL -C 0xf -N 1" | grep -q '^m+' || {
    echo "ERROR: makecsiparams does not run on the router."; exit 1; }
ssh "$MONITOR" '/jffs/tcpdump --version 2>&1' | grep -q 'tcpdump version' || {
    echo "ERROR: tcpdump does not run on the router."; exit 1; }
echo "Done. The monitor is ready."
