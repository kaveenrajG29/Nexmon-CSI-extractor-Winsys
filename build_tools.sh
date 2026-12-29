#!/bin/bash
# Run on the laptop, once. Downloads and builds everything the monitor needs into build/out/.
# Needs Python 2.7 as "python" (conda activate nexmon). Safe to run again after an error.
set -e
DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
case "$DIR" in *" "*) echo "ERROR: move this folder to a path without spaces."; exit 1;; esac
B=$DIR/build; OUT=$B/out; LOG=$B/build.log
NEXMON_COMMIT=68720406f54ff16cad28fd3c51f2392aefad9fb7
CSI_COMMIT=1232edf2cf1e7ae0561676c49e4dd4eb22c8a27e
CSI=$B/nexmon/patches/bcm4366c0/10_10_122_20/nexmon_csi
T=$B/am-toolchains/brcm-arm-hnd/crosstools-aarch64-gcc-5.5-linux-4.1-glibc-2.26-binutils-2.28.1

python --version 2>&1 | grep -q "Python 2\.7" || {
    echo "ERROR: Python 2.7 is not active. Run: conda activate nexmon"; exit 1; }
for c in git gawk qpdf flex bison xxd make gcc wget file; do
    command -v $c > /dev/null || { echo "ERROR: '$c' is not installed (README, Step 1)."; exit 1; }
done
mkdir -p "$OUT" "$B/bin"
: > "$LOG"
trap 'echo "ERROR: build stopped. Last lines of $LOG:"; tail -n 15 "$LOG"' ERR

echo "1/6 Downloading sources (several GB the first time) ..."
[ -d "$B/nexmon/.git" ] || git clone https://github.com/seemoo-lab/nexmon.git "$B/nexmon"
[ -d "$CSI/.git" ] || git clone https://github.com/seemoo-lab/nexmon_csi.git "$CSI"
[ -d "$T" ] || { rm -rf "$B/am-toolchains"
    git clone --depth 1 https://github.com/RMerl/am-toolchains.git "$B/am-toolchains"; }
git -C "$B/nexmon" checkout -q $NEXMON_COMMIT
git -C "$CSI" checkout -q $CSI_COMMIT
cd "$B"
for p in libpcap-1.10.5 tcpdump-4.99.5; do
    [ -f $p.tar.xz ] || { wget -q -O $p.part https://www.tcpdump.org/release/$p.tar.xz; mv $p.part $p.tar.xz; }
done
sha256sum -c >> "$LOG" 2>&1 <<S
84fa89ac6d303028c1c5b754abff77224f45eca0a94eb1a34ff0aa9ceece3925  libpcap-1.10.5.tar.xz
d76395ab82d659d526291b013eee200201380930793531515abfc6e77b4f2ee5  tcpdump-4.99.5.tar.xz
S

# Compiler wrappers: the router toolchain needs its own library path, normal programs must not see it
for t in gcc ar ld ranlib strip; do
    printf '#!/bin/sh\nLD_LIBRARY_PATH=%s/lib exec %s/bin/aarch64-buildroot-linux-gnu-%s "$@"\n' \
        "$T" "$T" $t > "$B/bin/aarch64-linux-$t"
    chmod +x "$B/bin/aarch64-linux-$t"
done
X=$B/bin/aarch64-linux-

echo "2/6 Building the Nexmon tools and extracting the original firmware ..."
( cd "$B/nexmon"; source setup_env.sh; make ) >> "$LOG" 2>&1

echo "3/6 Building the patched firmware (dhd.ko) ..."
( cd "$B/nexmon"; source setup_env.sh; cd "$CSI"
  # leftovers of a failed attempt would be reused
  rm -f gen/ucode.asm src/csi.ucode.bcm4366c0.10_10_122_20.asm src/*.rej src/*.orig
  make dhd.ko ) >> "$LOG" 2>&1
grep -aq "nexmon.org/csi" "$CSI/dhd.ko"
cp "$CSI/dhd.ko" "$OUT/"

echo "4/6 Building nexutil ..."
cd "$B/nexmon/utilities/libnexio"
${X}gcc -c libnexio.c -o libnexio.o -DBUILD_ON_RPI >> "$LOG" 2>&1
${X}ar rcs libnexio.a libnexio.o >> "$LOG" 2>&1
cd ../nexutil
echo "typedef uint32_t uint;" > types.h
sed -i 's/argp-extern/argp/' nexutil.c
${X}gcc -static -o "$OUT/nexutil" nexutil.c bcmutils.c bcmwifi_channels.c b64-encode.c b64-decode.c \
    -DBUILD_ON_RPI -DVERSION=\"0\" -I. -I./include -I../../patches/include \
    -I../libnexio -L../libnexio/ -lnexio >> "$LOG" 2>&1

echo "5/6 Building makecsiparams ..."
cd "$CSI/utils/makecsiparams"
${X}gcc -static -o "$OUT/makecsiparams" makecsiparams.c bcmwifi_channels.c -I./ >> "$LOG" 2>&1

echo "6/6 Building tcpdump (a few minutes) ..."
export PATH=$B/bin:$PATH CC=aarch64-linux-gcc AR=aarch64-linux-ar RANLIB=aarch64-linux-ranlib
cd "$B"; rm -rf libpcap-1.10.5 tcpdump-4.99.5
tar xf libpcap-1.10.5.tar.xz; tar xf tcpdump-4.99.5.tar.xz
( cd libpcap-1.10.5
  ./configure --host=aarch64-linux --with-pcap=linux --disable-shared --disable-usb \
      --disable-dbus --disable-bluetooth --disable-rdma --disable-netmap --without-libnl
  make -j2 ) >> "$LOG" 2>&1
( cd tcpdump-4.99.5
  LDFLAGS=-static ./configure --host=aarch64-linux --without-crypto
  make -j2 ) >> "$LOG" 2>&1
aarch64-linux-strip -o "$OUT/tcpdump" tcpdump-4.99.5/tcpdump

for f in nexutil makecsiparams tcpdump; do
    file "$OUT/$f" | grep "ARM aarch64" | grep -q "statically linked"
done
ls -l "$OUT"
echo "Done. Next: ./install_monitor.sh"
