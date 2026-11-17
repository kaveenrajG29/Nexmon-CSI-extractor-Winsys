#!/bin/bash
# Run on the LAPTOP. Builds a static aarch64 tcpdump and copies it to the monitor router.
set -e

T=$HOME/Desktop/router_setup/nexmon/nexmon/am-toolchains/brcm-arm-hnd/crosstools-aarch64-gcc-5.5-linux-4.1-glibc-2.26-binutils-2.28.1
SRC=$HOME/Desktop/router_setup/tcpdump_build
# Wrappers in cross_wrap/ set LD_LIBRARY_PATH on every call (configure drops it otherwise)
W=$HOME/Desktop/router_setup/cross_wrap
export PATH=$W:$T/bin:$PATH
export CC=aarch64-linux-gcc AR=aarch64-linux-ar RANLIB=aarch64-linux-ranlib

echo "1/5 Testing the compiler ..."
echo 'int main(){return 0;}' > /tmp/cc_test.c
$CC /tmp/cc_test.c -o /tmp/cc_test
echo "    Compiler OK"

echo "2/5 Building libpcap ..."
cd $SRC/libpcap-1.10.5
make distclean > /dev/null 2>&1 || true
./configure --host=aarch64-linux --with-pcap=linux --disable-shared --disable-usb \
    --disable-dbus --disable-bluetooth --disable-rdma --disable-netmap --without-libnl > build.log 2>&1
make -j4 >> build.log 2>&1
echo "    libpcap OK"

echo "3/5 Building tcpdump ..."
cd $SRC/tcpdump-4.99.5
make distclean > /dev/null 2>&1 || true
LDFLAGS=-static ./configure --host=aarch64-linux --without-crypto > build.log 2>&1
make -j4 >> build.log 2>&1
echo "    tcpdump OK"

echo "4/5 Checking the binary ..."
aarch64-linux-strip tcpdump
file tcpdump
file tcpdump | grep -q "ARM aarch64" && file tcpdump | grep -q "statically linked"

echo "5/5 Copying to the monitor router ..."
scp -O tcpdump asus:/jffs/tcpdump
ssh asus 'chmod +x /jffs/tcpdump && /jffs/tcpdump --version'

echo "Done. tcpdump is installed on the monitor router."
