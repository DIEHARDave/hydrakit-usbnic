#!/bin/bash
# Removes HydraKit USB Ethernet from a Sovol M1D. Run on the printer, as sovol.
# An RTL8153B adapter stops working then: be on Wi-Fi.
DIR=$(cd "$(dirname "$0")" && pwd -P)
UNIT=hydrakit-usbnic.service
sudo systemctl disable --now "$UNIT" 2>/dev/null
sudo rm -f "/etc/systemd/system/$UNIT" /etc/systemd/network/10-hydrakit-usbnic.link
sudo systemctl daemon-reload
sudo udevadm control --reload
echo "USB Ethernet removed."
sudo "$DIR/usbnic.sh" revert
