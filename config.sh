# Settings for YOUR setup. Edit this file once; every script reads it.

# Sender (the router that transmits)
TX_SSID="winsys"                    # name of its 5 GHz Wi-Fi network
TX_IP="192.168.10.1"                # its LAN IP address
TX_MAC="AA:BB:CC:DD:EE:FF"          # its 5 GHz MAC address (README, Step 5)
CHANNEL="149/80"                    # its 5 GHz channel / bandwidth (keep 80 MHz)

# Laptop
WIFI_IF="wlo1"                      # Wi-Fi interface name, from: iw dev
OUT_DIR="$HOME/csi_data"            # where recordings are saved

# Monitor (the RT-AC86U that measures CSI)
MONITOR_IP="192.168.1.2"            # its LAN IP address
MONITOR="asus"                      # its name in ~/.ssh/config
