# Wi-Fi CSI Capture – RT-AC86U Nexmon

| Device | Role | Address | Connection |
|---|---|---|---|
| Second router | **Transmitter** | 5 GHz MAC `a8:5e:45:95:c0:1c`, LAN `192.168.10.1` | Wi-Fi to laptop |
| Laptop | **Receiver** | Wi-Fi `wlo1` | Client of the transmitter |
| ASUS RT-AC86U | **Monitor** | `192.168.1.2`, user `mukulika` | Ethernet to laptop |

**Every command is typed on the LAPTOP.** The prompt must show `naveen@naveen-Vivobook`.
If it shows `mukulika@RT-AC86U`, type `exit` first.

| Part | Steps | When |
|---|---|---|
| 1. One-time setup | 1 – 3 | Once only |
| 2. Capture CSI | 4 – 10 | Every capture |
| 3. Analyse | 11 | After capturing |
| 4. Reference | – | When needed |

---

# PART 1 – One-time setup

## Step 1: Check the connection to the monitor router

```
ping -c 2 192.168.1.2
```

Expected: `2 received, 0% packet loss`

```
ssh asus 'echo connected'
```

Expected: `connected`, no password prompt.

## Step 2: Install tcpdump on the monitor router

```
cd ~/Desktop/router_setup
```

```
./build_tcpdump.sh
```

Expected: five progress lines ending with `Done. tcpdump is installed on the monitor router.`
It takes a few minutes. The script sets the compiler paths itself, so it works in any terminal.
If it stops with an error, send the last lines and the file
`~/Desktop/router_setup/tcpdump_build/libpcap-1.10.5/build.log` (or `tcpdump-4.99.5/build.log`).

## Step 3: Configure the transmitter router (in its web page)

| Setting | Menu | Value |
|---|---|---|
| LAN IP | LAN > LAN IP | `192.168.10.1` |
| DHCP pool | LAN > DHCP Server | `192.168.10.10` to `192.168.10.254` |
| 5 GHz channel | Wireless > General > 5 GHz | `149` |
| 5 GHz bandwidth | Wireless > General > 5 GHz | `80 MHz` |

The LAN IP must **not** be `192.168.1.x` (the monitor already uses it).
Note the transmitter's 5 GHz MAC. This guide uses `a8:5e:45:95:c0:1c`.

---

# PART 2 – Capture CSI (every time)

You need **two terminals**.

## Step 4: Connect the laptop Wi-Fi to the transmitter

Connect to the transmitter's **5 GHz** Wi-Fi from the Wi-Fi menu. Then:

```
iw dev wlo1 info | grep channel
```

Expected: `channel 149 (5745 MHz), width: 80 MHz`

Find the transmitter's IP address (the laptop's Wi-Fi gateway):

```
ip route show dev wlo1 | grep default
```

Expected: `default via 192.168.10.1 proto dhcp ...` → the address after `via` is the transmitter IP. Use it below and in Step 6.

Find the transmitter's MAC address (the access point the laptop is joined to):

```
iw dev wlo1 link | grep Connected
```

Expected: `Connected to a8:5e:45:95:c0:1c (on wlo1)` → use this MAC in Step 5.

Test the transmitter IP:

```
ping -c 2 -I wlo1 192.168.10.1
```

Expected: `2 received, 0% packet loss`

## Step 5: Prepare the monitor router (Terminal 1)

```
cd ~/Desktop/router_setup
```

Stop the router from changing its Wi-Fi channel by itself (needed after every reboot):

```
ssh asus 'killall acsd'
```

Expected: no output. `killall: acsd: no process killed` is also fine (already stopped).

```
./start_csi.sh
```

Expected: six progress lines ending with `Done` (step 2 sets the router clock to the laptop time). If a line starts with `ERROR`, see Part 4.

Different channel or MAC:

```
./start_csi.sh 149/80 AA:BB:CC:DD:EE:FF
```

## Step 6: Make the transmitter send frames (Terminal 2)

```
sudo ping -I wlo1 -i 0.02 192.168.10.1
```

Expected: continuous `64 bytes from 192.168.10.1` lines. **Leave it running.**

## Step 7: Confirm CSI is arriving (Terminal 1)

```
ssh asus '/jffs/tcpdump -i eth6 -c 5 dst port 5500'
```

Expected: five lines `IP 10.10.10.10.5500 > 255.255.255.255.5500: UDP`, then it stops.

## Step 8: Record the CSI to the Desktop (Terminal 1)

```
./capture_csi.sh
```

Expected: `Saving CSI to: /home/naveen/Desktop/csi_data/csi_DATE_TIME.pcap`

## Step 9: Stop recording

- Terminal 1: **Ctrl+C** (stops recording)
- Terminal 2: **Ctrl+C** (stops the ping)

## Step 10: Check the saved file

```
ls -lh ~/Desktop/csi_data/
```

Expected: the new `.pcap` file with size larger than 0.

---

# PART 3 – Analyse the data

## Step 11: Read the CSI in Python

```
pip install nexcsi
```

```python
from nexcsi import decoder
d = decoder("rtac86u")
samples = d.read_pcap("/home/naveen/Desktop/csi_data/csi_DATE_TIME.pcap")
csi = d.unpack(samples["csi"])
```

---

# PART 4 – Reference

## Troubleshooting

| Problem | Fix |
|---|---|
| `ERROR: 192.168.1.2 not reachable` | Check the Ethernet cable, repeat Step 1 |
| `ERROR: patched firmware is not loaded` | `ssh asus '/sbin/rmmod dhd; /sbin/insmod /jffs/dhd.ko'`, wait 15 s, repeat Step 5 |
| `ERROR: nexutil failed` / `errno=95` | Send the Step 5 output and `ssh asus 'dmesg \| tail -20'` |
| `/jffs/tcpdump: not found` | Step 2 not complete |
| Ping to transmitter fails | Transmitter LAN IP still `192.168.1.x`, redo Step 3 |
| Laptop not on channel 149 | Reconnect to the transmitter's 5 GHz network (Step 4) |
| No CSI packets in Step 7 | Run `./start_csi.sh 149/80 none`, repeat Step 7. Packets now = MAC wrong. Still none = check `ssh asus '/jffs/nexutil -I eth6 -k'` shows 149/80 |
| Still no CSI with `none`, channel 149/80 correct, ping replies OK | CSI extractor is stuck. Power the RT-AC86U off and on, wait 1 minute, then redo Step 5 (`killall acsd` + `./start_csi.sh`) |
| Channel no longer 149/80 during a capture | The router's auto channel moved it. `ssh asus 'killall acsd'`, then `./start_csi.sh` |
| tcpdump prints nothing at all, or `Segmentation fault` | A reboot corrupted the router's copy. Put the good one back: `scp -O ~/Desktop/router_setup/tcpdump_build/tcpdump-4.99.5/tcpdump asus:/jffs/tcpdump`. Check: `ssh asus '/jffs/tcpdump -D'` lists interfaces. If the laptop copy is gone, run `./build_tcpdump.sh` |
| Router date/time wrong (e.g. May 2018) | Normal after a reboot (no internet). `./start_csi.sh` sets it from the laptop |
| `SROM CRC Error` in `dmesg` | Probably harmless; CSI has worked with it before. Ignore unless other errors appear |
| `sh: iw: not found` | You typed it on the router. Type `exit` and retry |

## After every router reboot or power cut

A reboot resets the firmware, monitor mode, channel and clock. Redo Step 5 (`ssh asus 'killall acsd'`, then `./start_csi.sh`) before capturing. If tcpdump then fails, see the `Segmentation fault` row above.

## MAC filter rules

| Device | In the filter? |
|---|---|
| Transmitter (second router) | **Yes**, its 5 GHz MAC |
| Laptop (receiver) | No |
| RT-AC86U (monitor) | No |

Up to 4 transmitters, comma-separated, no spaces: `./start_csi.sh 149/80 AA:BB:CC:DD:EE:FF,11:22:33:44:55:66`

## Do not

- Do not update the RT-AC86U firmware (patch needs Wi-Fi firmware `10.10.122.20`).
- Do not use `192.168.1.x` on the transmitter.
- Do not type laptop commands inside an `ssh asus` session.
