import QtQuick
import Quickshell
import qs.Services
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
    id: root
    moduleName: "pshell.clock"

    property var cfg: ({})
    readonly property string format: cfg.format || "ddd dd MMM  HH:mm"

    readonly property string time: Qt.formatDateTime(clock.date, root.format)

    implicitWidth: root.vertical ? root.barSize : label.implicitWidth
    implicitHeight: root.vertical ? label.implicitHeight : root.barSize

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Text {
        id: label
        anchors.centerIn: parent
        text: root.vertical ? Util.stackWords(root.time) : root.time
        horizontalAlignment: Text.AlignHCenter
        color: Commons.Color.foreground
        font.family: Style.font.family
        font.pixelSize: Style.font.body
    }
}
