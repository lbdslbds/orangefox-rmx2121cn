#!/system/bin/sh
# USB-C may attach as a source before init, then change only its data role.
# Prefer a sink on new connections. Keep dual-role capability for OTG hosts.
port=/sys/class/typec/port0
partner=/sys/class/typec/port0-partner
otg=/sys/class/oplus_chg/usb/otg_switch
read_node() {
    value=
    if [ -r "$1" ]; then IFS= read -r value < "$1"; fi
    printf '%s' "$value"
}
pc_source() {
    [ "$(read_node "$port/data_role")" = 'host [device]' ] &&
    [ "$(read_node "$port/power_role")" = '[source] sink' ] &&
    [ "$(read_node "$port/power_operation_mode")" = usb_power_delivery ] &&
    [ "$(read_node "$partner/supports_usb_power_delivery")" = yes ]
}

# PD and the data-role swap can finish well after the recovery gadget starts.
# Run separately from the UI, request at most one swap and never force VBUS.
tick=0
while [ "$tick" -lt 30 ]; do
    if { [ ! -d "$partner" ] || [ "$(read_node "$port/data_role")" = 'host [device]' ]; } &&
       [ "$(read_node "$port/preferred_role")" = source ] &&
       [ "$(read_node "$port/port_type")" = '[dual] source sink' ]; then
        echo sink > "$port/preferred_role"
    fi
    if [ -d "$partner" ] && [ "$(read_node "$port/power_role")" = 'source [sink]' ]; then
        exit 0
    fi
    if pc_source; then
        # Let pending data/VCONN swaps finish. Do nothing if the cable changed.
        sleep 2
        pc_source || exit 0
        if [ "$(read_node "$otg")" = 1 ]; then
            echo 0 > "$otg" || exit 0
        fi
        pc_source || exit 0
        echo sink > "$port/power_role"
        sleep 2
        log -t RMX2121-USB "After PD request: $(read_node "$port/power_role")"
        exit 0
    fi
    tick=$((tick + 1))
    sleep 1
done
exit 0
