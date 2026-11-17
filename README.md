# Nexmon CSI extractor – Winsys

Wi-Fi CSI capture with an ASUS RT-AC86U (Nexmon CSI patched firmware) as the monitor,
a second router (`winsys`, 5 GHz ch 149/80) as the transmitter and a laptop as the receiver.

| File | Purpose |
|---|---|
| `CSI_RESTART.md` | Full step-by-step guide (setup, capture, troubleshooting) |
| `start_csi.sh` | Loads patched firmware and configures the CSI extractor on the monitor |
| `capture_csi.sh` | Streams CSI from the router into `~/Desktop/csi_data/NAME.pcap` |
| `test_csi.sh` | Unattended test: joins winsys, sends traffic, checks CSI with/without MAC filter |
| `build_tcpdump.sh` | Cross-compiles a static aarch64 tcpdump and installs it on the router |
| `find_transmitter.sh` | Finds the transmitter's IP/MAC |
| `check_csi.py` | Quick quality check of a capture |
| `cross_wrap/` | Compiler wrappers used by `build_tcpdump.sh` |

Not included (too large): the `nexmon/` SDK/toolchains, `tcpdump_build/` sources and `.pcap` captures.
