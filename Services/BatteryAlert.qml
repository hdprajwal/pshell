pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower
import "BatteryAlert.js" as Steps

// Warn when the battery runs low: a notification at 20%, then again at 15%,
// 10% and 5%, each sent once. Charging back up arms them again; plugging in for
// a moment does not. BatteryAlert.js decides.
//
// A singleton rather than part of the battery widget: widgets are built once
// per monitor, which would send one warning per screen, and a bar without the
// battery widget should still warn.
//
// Nothing polls: UPower pushes every change in charge, and the bindings below
// re-run on each one.
Singleton {
    id: root

    readonly property int threshold: 20
    readonly property int step: 5

    readonly property var device: UPower.displayDevice
    readonly property bool present: device !== null && device.isPresent
    readonly property int percent: present ? Math.round(device.percentage * 100) : -1
    readonly property bool discharging: present && device.state === UPowerDeviceState.Discharging
    readonly property bool charging: present && (device.state === UPowerDeviceState.Charging || device.state === UPowerDeviceState.FullyCharged)

    // The lowest step already warned for; -1 when every step is armed.
    property int lastLevel: -1

    function check() {
        const next = Steps.update(root.percent, root.charging, root.discharging, root.lastLevel, root.threshold, root.step);
        root.lastLevel = next.last;
        if (next.level < 0)
            return;
        // Critical from 10% down, so it stays up until dismissed rather than
        // timing out while you are looking elsewhere.
        const critical = next.level <= 10;
        Quickshell.execDetached(["notify-send", "-a", "pshell", "-u", critical ? "critical" : "normal", "-i", critical ? "battery-caution" : "battery-low", "Battery low", root.percent + "% left. Plug in the charger."]);
    }

    // One UPower update sets the charge and the state one after the other.
    // Checking once both are in keeps a new charge from being read with the old
    // state, which warned on waking up with the charger already plugged in.
    onPercentChanged: Qt.callLater(check)
    onDischargingChanged: Qt.callLater(check)
    onChargingChanged: Qt.callLater(check)
    Component.onCompleted: check()
}
