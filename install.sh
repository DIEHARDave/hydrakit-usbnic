#!/bin/bash
# HydraKit USB Ethernet for the Sovol M1D. Run on the printer, as sovol, from
# ~/hydrakit-usbnic. HydraKit runs it too. Safe to run again.
# Adds one systemd unit and one .link file. Nothing of Sovol's is changed, and
# neither Klipper nor Moonraker is restarted.
set -e
DIR=$(cd "$(dirname "$0")" && pwd -P)
UNIT=hydrakit-usbnic.service
[ "$DIR" = /home/sovol/hydrakit-usbnic ] || {
    echo "Clone this to /home/sovol/hydrakit-usbnic (it is at $DIR)" >&2; exit 1; }
[ -d /sys/bus/usb/drivers/cdc_ether ] || {
    echo "This kernel has no cdc_ether driver. Nothing was changed." >&2; exit 1; }

sudo cp "$DIR/10-hydrakit-usbnic.link" /etc/systemd/network/
sudo cp "$DIR/$UNIT" "/etc/systemd/system/$UNIT"
sudo udevadm control --reload
sudo systemctl daemon-reload
sudo systemctl enable "$UNIT" >/dev/null 2>&1
sudo systemctl restart "$UNIT"

address() { ip -4 -o addr show dev eth0 scope global 2>/dev/null | awk '{sub("/.*", "", $4); print $4; exit}'; }
for _ in $(seq 12); do
    sleep 1
    [ -e /sys/class/net/eth0 ] && break
done
if [ -e /sys/class/net/eth0 ]; then
    for _ in $(seq 20); do [ -n "$(address)" ] && break; sleep 1; done
fi
[ "$(systemctl is-active "$UNIT")" = active ] || {
    echo "USB Ethernet did not start:" >&2
    sudo journalctl -u "$UNIT" -n 15 --no-pager >&2; exit 1; }
if [ -n "$(address)" ]; then
    echo "USB Ethernet is on. The printer's address on the cable: $(address)"
elif [ -e /sys/class/net/eth0 ]; then
    echo "USB Ethernet is on and the adapter works, but it has no address yet. Is the cable in?"
else
    echo "USB Ethernet is on. No adapter found: plug one in (one that is in already: unplug it and plug it in again)."
fi
