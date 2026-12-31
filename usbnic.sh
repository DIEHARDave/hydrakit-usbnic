#!/bin/bash
# HydraKit USB Ethernet: keeps a USB network adapter working on the Sovol M1D.
# Runs as root from hydrakit-usbnic.service. usbnic.sh [run|clean|revert]
#
# RTL8153B adapters (0bda:8153): the r8152 driver in Sovol's 4.9 kernel is too
# old for the chip ("Unknown version 0x6010"), so the adapter gets no network
# interface. Its second USB configuration is a standard CDC Ethernet device,
# which the kernel's cdc_ether driver runs. Adapters that have an interface
# already are left with their own driver.
B=/sys/bus/usb
NIC=eth0              # hydrakit-usbnic.link; Sovol's eth0.network does DHCP
RUN=/run/hydrakit-usbnic
TABLE=135
RESERVE=16384         # kB, see keep_reserve

say() { echo "$*"; }

# r8152 found the chip but made no network interface for it
stuck() {
    [ "$(cat "$1/idVendor" 2>/dev/null):$(cat "$1/idProduct" 2>/dev/null)" = 0bda:8153 ] &&
        ! ls -d "$1"/*:*/net/* >/dev/null 2>&1
}

to_cdc() {
    local D=$1 P=$B/devices/$1 i
    # r8152 also claims configuration 2 and switches it back, so nothing may
    # bind by itself until cdc_ether has the adapter.
    trap 'echo 1 > $B/drivers_autoprobe' EXIT
    echo 0 > $B/drivers_autoprobe
    echo 2 > "$P/bConfigurationValue"
    sleep 1
    # Interface class 2, with cdc_ether's settings for a generic device
    grep -qi "0bda 8153" $B/drivers/cdc_ether/new_id 2>/dev/null ||
        echo "0bda 8153 2 0 0" > $B/drivers/cdc_ether/new_id
    [ -e "$P/$D:2.0/driver" ] || echo "$D:2.0" > $B/drivers/cdc_ether/bind
    echo 1 > $B/drivers_autoprobe
    trap - EXIT
    # Anything else that was plugged in during that second still needs a driver
    for i in $B/devices/*; do
        case ${i##*/} in "$D" | "$D":*) continue ;; esac
        [ -e "$i/driver" ] || echo "${i##*/}" > $B/drivers_probe
    done 2>/dev/null
    if [ -e "$P/$D:2.0/driver" ]; then
        say "$D: RTL8153B runs as a standard USB Ethernet device"
    else
        say "$D: cdc_ether did not take the adapter"
        return 1
    fi
}

# Set a kernel value and remember the one from before
tune() {
    [ -e "$RUN/$1" ] || sysctl -n "$1" > "$RUN/$1"
    sysctl -qw "$1=$2"
}

# The kernel takes memory for incoming packets from a small reserve, 4 MB on
# the M1D. It ran out for a moment on a real one, with lots of memory in the
# file cache. A bigger reserve makes the kernel free that cache earlier.
keep_reserve() {
    [ "$(sysctl -n vm.min_free_kbytes)" -ge $RESERVE ] || tune vm.min_free_kbytes $RESERVE
}

# Wi-Fi is on the same network and keeps the default route. What comes in on
# the adapter's address is answered through the adapter.
routes() {
    local ip gw net
    ip=$(ip -4 -o addr show dev $NIC scope global | awk '{sub("/.*", "", $4); print $4; exit}')
    gw=$(ip -4 route show default dev $NIC | awk '{print $3; exit}')
    net=$(ip -4 route show dev $NIC proto kernel scope link | awk '{print $1; exit}')
    if [ -z "$ip" ] || [ -z "$net" ]; then
        [ -z "$LAST" ] || { say "$NIC lost its address (cable?)"; no_routes; }
        LAST=
        return
    fi
    [ "$ip $gw $net" = "$LAST" ] && ip rule show | grep -q "from $ip lookup $TABLE" && return
    no_routes
    ip route replace "$net" dev $NIC src "$ip" table $TABLE
    [ -z "$gw" ] || ip route replace default via "$gw" dev $NIC src "$ip" table $TABLE
    ip rule add from "$ip" table $TABLE
    LAST="$ip $gw $net"
    say "$NIC $ip"
}
no_routes() {
    while ip rule del table $TABLE; do :; done 2>/dev/null
    ip route flush table $TABLE 2>/dev/null
}

on_usb() { case $(readlink -f /sys/class/net/$NIC/device) in */usb*) return 0 ;; esac; return 1; }

clean() {
    local f
    no_routes
    for f in "$RUN"/*.*; do [ -f "$f" ] && sysctl -qw "${f##*/}=$(cat "$f")"; done
    rm -rf /run/hydrakit-usbnic
}

case ${1:-run} in
run)
    mkdir -p $RUN
    LAST=
    declare -A failed
    while :; do
        for p in $B/devices/*; do
            d=${p##*/}
            stuck "$p" || continue
            sleep 3                       # r8152 may still be at it
            stuck "$p" || continue
            n=$(cat "$p/devnum" 2>/dev/null)
            [ "${failed[$d]}" = "$n" ] && continue      # once per plug-in
            to_cdc "$d" || failed[$d]=$n
        done
        if [ -e /sys/class/net/$NIC ] && on_usb; then
            keep_reserve
            [ "$(sysctl -n net.ipv4.conf.all.arp_ignore)" = 1 ] || tune net.ipv4.conf.all.arp_ignore 1
            routes
        elif [ -n "$(ls $RUN)" ]; then
            say "the adapter was unplugged"
            LAST=
            clean
            mkdir -p $RUN
        fi
        sleep 5
    done ;;
clean) clean ;;
revert)
    # Back to how Sovol's system leaves the adapter
    for p in $B/devices/*; do
        [ "$(readlink -f "$p/${p##*/}:2.0/driver" 2>/dev/null)" = "$(readlink -f $B/drivers/cdc_ether)" ] &&
            [ "$(cat "$p/idVendor"):$(cat "$p/idProduct")" = 0bda:8153 ] || continue
        echo "0bda 8153" > $B/drivers/cdc_ether/remove_id
        echo 1 > "$p/bConfigurationValue"
    done 2>/dev/null
    exit 0 ;;
esac
