# Wi-Fi CSI collection with Nexmon on the ASUS RT-AC86U

This guide takes you from unopened hardware to a recording of Wi-Fi channel state information (CSI) on your laptop. It works with any suitable laptop and routers: you enter your own addresses once, in [`config.sh`](config.sh).

![Sender, receiver and monitor](images/setup.png)

| Role | What it does |
|---|---|
| **Sender** | A Wi-Fi router. It answers every ping from the laptop |
| **Receiver** | Your laptop. It sends the pings, controls the monitor and stores the data |
| **Monitor** | An ASUS RT-AC86U with patched firmware. It overhears each answer, measures its CSI and streams it to the laptop over Ethernet |

The CSI describes the path from the **sender to the monitor**. The addresses in the picture are the defaults used in this guide.

## Contents

- [What you need](#what-you-need)
- [Part 1: Set up the hardware](#part-1-set-up-the-hardware)
- [Part 2: Install Nexmon on the monitor](#part-2-install-nexmon-on-the-monitor)
- [Part 3: Collect data](#part-3-collect-data)
- [Part 4: Read the data in Python](#part-4-read-the-data-in-python)
- [Troubleshooting](#troubleshooting)
- [Reference](#reference)

Do Parts 1 and 2 once. Do Part 3 every time you collect data.

## What you need

| Item | Requirement |
|---|---|
| Monitor router | **ASUS RT-AC86U**. No other router model works with this guide |
| Sender router | Any 5 GHz router that can use 802.11ac at 80 MHz. We use a second RT-AC86U |
| Laptop | 64-bit Intel or AMD, Ubuntu Linux, 5 GHz Wi-Fi with 80 MHz support. We use Ubuntu 26.04 and an Intel AX200 |
| Ethernet | One cable, plus a USB adapter if the laptop has no Ethernet port |
| Disk space | About 15 GB for the build, plus 132 MB per minute of recording |
| Internet | Needed for Parts 1 and 2 only |

The large files are not stored in this repository. `build_tools.sh` downloads them from their official sources:

| Source | Used for |
|---|---|
| [seemoo-lab/nexmon](https://github.com/seemoo-lab/nexmon) | Firmware patching framework and `nexutil` |
| [seemoo-lab/nexmon_csi](https://github.com/seemoo-lab/nexmon_csi) | The CSI patch and `makecsiparams` |
| [RMerl/am-toolchains](https://github.com/RMerl/am-toolchains) | Compiler for the router |
| [tcpdump.org](https://www.tcpdump.org/release/) | `libpcap` and `tcpdump` |

---

## Part 1: Set up the hardware

**Type every command on the laptop**, inside this repository's folder unless a step says otherwise.

### Step 1. Prepare the laptop

Install the packages:

```bash
sudo dpkg --add-architecture i386
sudo apt update
sudo apt install git gawk wget file qpdf flex bison xxd make build-essential iw openssh-client \
    python3-numpy libc6:i386 libstdc++6:i386 zlib1g:i386
```

The `i386` packages are needed because the Nexmon compiler is a 32-bit program.

Get this repository. Its path must not contain spaces.

```bash
git clone https://github.com/kaveenrajG29/Nexmon-CSI-extractor-Winsys.git ~/nexmon_csi_setup
cd ~/nexmon_csi_setup
```

### Step 2. Set up the sender

1. Switch on the sender and join its Wi-Fi.
2. Open its admin page in a browser. For ASUS this is `http://router.asus.com`; for others, see the label on the router. Finish the first-time wizard and choose a Wi-Fi name and password.
3. Set the values below. The menu names are for ASUS routers.

| Setting | ASUS menu | Value |
|---|---|---|
| 5 GHz network name | Wireless > General | Its own name, different from the 2.4 GHz one. We use `winsys` |
| 5 GHz channel | Wireless > General | `149`, fixed, not Auto |
| 5 GHz bandwidth | Wireless > General | `80 MHz`, fixed |
| LAN IP | LAN > LAN IP | `192.168.10.1` |

- If the router has **Smart Connect**, turn it off so that 5 GHz gets its own name.
- If it is a Wi-Fi 6 or newer router, set 5 GHz to **802.11ac** mode. This patch cannot measure Wi-Fi 6 (802.11ax) frames.
- If channel 149 is not allowed in your country, choose another 80 MHz channel, such as `36`.
- The sender and monitor must use different address ranges. That is why the sender gets `192.168.10.1`.

### Step 3. Set up the monitor

Connect the laptop to a **LAN port** of the RT-AC86U with the Ethernet cable and turn the laptop's Wi-Fi off for this step, so that the browser opens the right router. Open `http://router.asus.com`, finish the wizard, and set:

| Setting | ASUS menu | Value |
|---|---|---|
| LAN IP | LAN > LAN IP | `192.168.1.2` |
| Enable SSH | Administration > System | LAN only |
| Automatic firmware updates | Administration > Firmware Upgrade, if shown | Off |

Write down the **admin login name** you chose. You need it in Step 4.

> [!IMPORTANT]
> The patch only fits certain ASUS firmware. Ours is `3.0.0.4.384_32799`. Step 4 shows how to check yours. Do not update the firmware after that.

### Step 4. Set up SSH and check the firmware

Create a key and print its public part:

```bash
ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa_asus -N ""
cat ~/.ssh/id_rsa_asus.pub
```

Copy the printed line into **Authorized Keys** on the monitor's page (Administration > System) and press Apply.

Add this to the file `~/.ssh/config` (create it if needed), with your own admin login name:

```
Host asus
    HostName 192.168.1.2
    User YOUR_ADMIN_NAME
    IdentityFile ~/.ssh/id_rsa_asus
    PubkeyAcceptedAlgorithms +ssh-rsa
    HostKeyAlgorithms +ssh-rsa
```

Now log in and read the versions:

```bash
ssh asus 'uname -r; uname -m; /usr/sbin/wl -i eth6 ver'
```

The first time, answer `yes` to the host question. There must be no password prompt. Compare the result:

| Check | Must be |
|---|---|
| Kernel (first line) | `4.1.27` |
| Processor (second line) | `aarch64` |
| Wi-Fi firmware (last line) | contains `10.10.122.20` |

If one is different, install a `3.0.0.4.384` firmware version (Administration > Firmware Upgrade > manual upload) and check again. ASUS lists firmware on its [RT-AC86U support page](https://www.asus.com/supportonly/rt-ac86u/helpdesk_bios/), but that page may only show newer versions. We have only tested `3.0.0.4.384_32799`.

### Step 5. Fill in your settings

Join the sender's 5 GHz Wi-Fi from the laptop's Wi-Fi menu, then run:

```bash
iw dev
```

Find the block whose `ssid` is the sender's network. After `Interface` is your Wi-Fi interface name, for example `wlo1`. Use it here:

```bash
iw dev wlo1 link
```

`Connected to ...` shows the **sender's 5 GHz MAC address**. Now edit `config.sh`:

```bash
nano config.sh
```

| Setting | Value |
|---|---|
| `TX_SSID` | Sender's 5 GHz network name |
| `TX_IP` | Sender's LAN IP |
| `TX_MAC` | Sender's 5 GHz MAC address, from the command above |
| `CHANNEL` | Sender's channel and bandwidth, for example `149/80` |
| `WIFI_IF` | Laptop's Wi-Fi interface name |
| `OUT_DIR` | Folder for recordings |
| `MONITOR_IP` | Monitor's LAN IP |
| `MONITOR` | Monitor's name in `~/.ssh/config`, normally `asus` |

---

## Part 2: Install Nexmon on the monitor

### Step 6. Build the tools

The Nexmon build needs Python 2.7, which Ubuntu no longer provides. Get it with Miniconda. Skip the first two lines if you already have `conda`:

```bash
wget https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-x86_64.sh
bash Miniconda3-latest-Linux-x86_64.sh
```

Open a new terminal, go back to this folder and run:

```bash
conda create -n nexmon python=2.7 -y
conda activate nexmon
```

If `conda create` cannot find Python 2.7, add `-c conda-forge`.

Connect to a network with internet, then build:

```bash
./build_tools.sh
```

The script downloads several gigabytes the first time, then builds. Expected: six numbered lines, a list of four files, and `Done`:

| File in `build/out` | Purpose |
|---|---|
| `dhd.ko` | Wi-Fi driver with the patched firmware |
| `nexutil` | Sends settings to the Wi-Fi chip |
| `makecsiparams` | Encodes channel, cores and MAC filter |
| `tcpdump` | Reads the CSI packets |

If it stops, the reason is in `build/build.log`. You can run it again; it keeps finished downloads.

### Step 7. Install them on the monitor

With the monitor connected by Ethernet:

```bash
./install_monitor.sh
```

Expected: four numbered lines, then `Done. The monitor is ready.`

The files are stored in `/jffs`, the router's permanent storage, so you do this only once. The original ASUS firmware is not overwritten. After a reboot the router runs it again, until Step 9 loads the patch.

---

## Part 3: Collect data

You need two terminals, both in this repository's folder.

### Step 8. Connect everything

1. Switch on both routers and wait 2 minutes.
2. Connect the monitor to the laptop with the Ethernet cable.
3. Join the sender's 5 GHz Wi-Fi.

Check the channel, using your interface name:

```bash
iw dev wlo1 info | grep channel
```

Expected: your channel and `width: 80 MHz`, for example `channel 149 (5745 MHz), width: 80 MHz`

The laptop may have no internet now. If it keeps leaving the sender's Wi-Fi, turn off automatic connection for the other network.

### Step 9. Start the CSI extractor (Terminal 1)

```bash
./start_csi.sh
```

Expected: six numbered lines, then `Done`.

> [!IMPORTANT]
> Repeat this step after every reboot or power cut of the monitor.

### Step 10. Start the traffic (Terminal 2)

```bash
./start_traffic.sh
```

Expected: a continuous stream of `64 bytes from ...` lines. Leave it running.

This gives 500 frames per second. For another rate, add the number:

| Command | Frames per second | CSI packets per second (4 cores) | File size |
|---|---|---|---|
| `./start_traffic.sh 50` | 50 | about 200 | 13 MB per minute |
| `./start_traffic.sh` | 500 | about 2,000 | 132 MB per minute |

### Step 11. Check that CSI arrives (Terminal 1)

```bash
./test_csi.sh
```

Expected: five lines ending in `length 1042`, then `OK: CSI is arriving.`

### Step 12. Record (Terminal 1)

```bash
./capture_csi.sh "test 1"
```

Press **Ctrl+C** in Terminal 1 to stop recording. The file is saved as `test_1.pcap` in your `OUT_DIR`. Run the command again with a new name for the next recording.

When you have finished, press **Ctrl+C** in Terminal 2 to stop the traffic.

### Step 13. Check the recording

```bash
python3 check_csi.py
```

This checks the newest recording. If the conda environment is still active, run `conda deactivate` first.

| Line | Good value |
|---|---|
| `CSI packets` | About 4 × your frame rate per second |
| `Source MAC` | Only the sender's MAC |
| `Rx cores` | 0, 1, 2 and 3 with similar counts |
| `Channel` | Your channel |
| `Zero packets` | `0` |
| `RESULT` | `OK - data looks correct` |

Make a short recording and check it before you start a long one.

---

## Part 4: Read the data in Python

[`read_csi.py`](read_csi.py) needs only NumPy. Run this from the repository folder, with the path of your recording:

```python
from read_csi import read_csi, unpack

r = read_csi("test_1.pcap")
time = r["sec"] + r["usec"] * 1e-6
core = (r["core"] >> 8) & 7

H = unpack(r["csi"][core == 0])     # complex array: frames × 256 subcarriers, core 0
```

Subcarriers are in frequency order, with index 128 at the centre of the channel. The edge and centre subcarriers carry no signal and should be ignored.

A frame can be missing on one core. Use the sequence number `r["seq"]` to match the same frame across cores.

Each UDP payload is 1042 bytes:

| Bytes | Content |
|---|---|
| 0–1 | Marker `0x1111` |
| 2 | RSSI in dBm (signed) |
| 3 | Frame control |
| 4–9 | Sender MAC |
| 10–11 | Sequence number |
| 12–13 | Core and spatial stream |
| 14–15 | Channel (chanspec) |
| 16–17 | Chip ID |
| 18–1041 | 256 CSI values, 4 bytes each |

---

## Troubleshooting

| Problem | Fix |
|---|---|
| Monitor not reachable | Check the Ethernet cable and wait for the router to finish booting. `MONITOR_IP` must match its LAN IP |
| SSH asks for a password or reports `no matching host key type` | Check the `Host asus` block and the authorized key (Step 4) |
| `sh: iw: not found` | You are logged in to the router. Type `exit` |
| `Python 2.7 is not active` | Run `conda activate nexmon` |
| `router firmware does not match the patch` | Install a matching ASUS firmware (Step 4) |
| `patched firmware is not loaded` | Restart the monitor, wait 2 minutes, repeat Step 9 |
| `the monitor is not on channel ...` | Repeat Step 9. If it stays wrong, check `CHANNEL` in `config.sh` |
| No replies in Step 10 | Check that the laptop is on the sender's Wi-Fi and that `TX_IP` is the sender's LAN IP |
| Laptop is not at 80 MHz | Check the sender's settings (Step 2), then reconnect |
| `tcpdump` crashes or prints nothing after a reboot | The router's copy is damaged. Run `./install_monitor.sh` again, then Step 9 |

**No CSI in Step 11.** Work down this list:

1. Check that Terminal 2 is still showing replies.
2. Run `./start_csi.sh 149/80 none` with your channel. This turns off the MAC filter. Repeat Step 11. If packets appear now, `TX_MAC` is wrong.
3. If there are still none, the extractor is stuck. Switch the monitor off and on, wait 2 minutes, and repeat Step 9.

## Reference

### Files

| File | Purpose |
|---|---|
| `config.sh` | All settings for your setup |
| `build_tools.sh` | Downloads and builds the tools (Step 6) |
| `install_monitor.sh` | Installs them on the monitor (Step 7) |
| `start_csi.sh` | Prepares the monitor for capture (Step 9) |
| `start_traffic.sh` | Makes the sender transmit (Step 10) |
| `test_csi.sh` | Checks that CSI arrives (Step 11) |
| `capture_csi.sh` | Records CSI (Step 12) |
| `check_csi.py` | Checks a recording (Step 13) |
| `read_csi.py` | Loads a recording in Python |

### Extractor settings

`start_csi.sh` uses these `makecsiparams` options:

| Option | Meaning |
|---|---|
| `-c 149/80` | Channel and bandwidth. `check_csi.py` and `read_csi.py` expect 80 MHz |
| `-C 0xf` | All four receive cores |
| `-N 1` | First spatial stream |
| `-m MAC` | Only measure frames sent by this address |

The filter takes the sender's MAC, never the laptop's or the monitor's. For up to four senders, separate the addresses with commas and no spaces.

### Credits

CSI extraction uses [Nexmon CSI](https://github.com/seemoo-lab/nexmon_csi) by the Secure Mobile Networking Lab. Please follow the citation request in its README when you publish results.
