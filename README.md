# HydraKit USB Ethernet for the Sovol M1D

> **EXPERIMENTAL.** An RTL8153B adapter has worked on a real M1D with this method,
> in an earlier script. The plugin adds to it, and those parts were tested on an
> emulated M1D.

Lets the Sovol M1D use a USB network adapter. No driver is installed: it uses
the ones in Sovol's kernel.

## Which adapters

| Chip | On the M1D |
|---|---|
| Realtek RTL8153B | Doesn't work without this plugin: the driver in Sovol's kernel is too old for it. The plugin runs it as a standard USB Ethernet device |
| Realtek RTL8152, RTL8153 (older) | Sovol's kernel has the driver. Not tested |
| ASIX AX88179, AX8817x | Sovol's kernel has the driver. Not tested |
| Realtek RTL8152B | Probably doesn't work |

## What it does

- Switches an RTL8153B adapter to its standard USB Ethernet mode, also after
  you plug it in again or restart the printer.
- Names the adapter `eth0`. Sovol's own settings then get it an address from
  your router (DHCP).
- Wi-Fi stays on and stays the default. The printer answers on both addresses.
- Makes the kernel keep 16 MB of memory free instead of 4 MB while an adapter
  is in. On a real M1D the kernel once ran out of memory for incoming network
  packets for a moment.

Sovol's Klipper, Moonraker and screen programs are not changed or restarted.

## Install

With [HydraKit](https://github.com/DIEHARDave/hydrakit): run `PLUGINS` in
Mainsail's console, turn on **USB Ethernet** and click **Save**.

By hand, over SSH as `sovol`:

```sh
git clone https://github.com/DIEHARDave/hydrakit-usbnic ~/hydrakit-usbnic
~/hydrakit-usbnic/install.sh
```

Then plug in the adapter and its cable. Don't plug it in during a print: the
M1D's cameras are on the same USB hub.

The new address is in your router's list, and in the log:

```sh
journalctl -u hydrakit-usbnic
```

## Uninstall

**Use Wi-Fi for this.** An RTL8153B adapter stops working when the plugin is
removed.

Turn it off in `PLUGINS`, or run:

```sh
~/hydrakit-usbnic/uninstall.sh
rm -rf ~/hydrakit-usbnic
```

## License

[GPL-3.0](LICENSE)
