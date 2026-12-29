import QtQuick
import Quickshell
import Quickshell.Io
import qs.Services
import qs.Commons
import qs.Ui
import "../../Services/Proc.js" as Proc

// The whole point of pshell: a widget is a program.
//
//   interval > 0  ->  run it every N seconds, read its last output
//   interval == 0 ->  keep it running, read one line per update
//
// Output is plain text, or Waybar-style JSON:
//   {"text": "42%", "tooltip": "cpu", "class": "warn"}
BarWidget {
    id: root
    moduleName: "pshell.proc"

    property var cfg: ({})

    readonly property string exec: cfg.exec || ""
    readonly property int interval: cfg.interval !== undefined ? cfg.interval : 0
    readonly property bool streaming: interval <= 0

    property string content: ""
    property string tooltip: ""
    property string cls: ""

    // Nothing to show collapses the slot, matching Waybar's own hidden-
    // module behaviour, rather than sitting there as an empty pill.
    implicitWidth: root.content !== "" ? button.implicitWidth : 0
    implicitHeight: button.implicitHeight
    visible: root.content !== ""

    function apply(raw) {
        const s = (raw || "").trim();
        if (s === "") {
            content = "";
            tooltip = "";
            cls = "";
            return;
        }
        if (s.charAt(0) === "{") {
            try {
                const o = JSON.parse(s);
                content = o.text !== undefined ? String(o.text) : "";
                tooltip = o.tooltip !== undefined ? String(o.tooltip) : "";
                cls = o.class !== undefined ? String(o.class) : "";
                return;
            } catch (e)
            // not JSON after all, fall through to plain text
            {}
        }
        content = s;
        tooltip = "";
        cls = "";
    }

    WidgetButton {
        id: button
        anchors.fill: parent
        bar: root.bar
        text: root.content
        tooltipText: root.tooltip
        // Text too long for a side bar is turned to run along it.
        readonly property bool sideways: vertical && labelWidth > barSize - 2
        textRotation: sideways ? 90 : 0
        fixedHeight: sideways ? labelWidth + 2 * scaledHorizontalMargin : -1
        // Waybar's "urgent"/"critical" classes are the one thing a proc
        // widget needs to shout about; the urgent token is what every other
        // widget in this shell already uses for that.
        active: root.cls === "urgent" || root.cls === "critical"

        onPressed: b => {
            if (root.cfg.onClick)
                Quickshell.execDetached({
                    command: ["sh", "-c", String(root.cfg.onClick)],
                    environment: Proc.userEnv()
                });
        }
    }

    // Poll mode
    Process {
        id: poller
        command: ["sh", "-c", root.exec]
        environment: Proc.userEnv()
        stdout: StdioCollector {
            onStreamFinished: root.apply(text)
        }
    }

    Timer {
        running: !root.streaming && root.exec !== ""
        interval: root.interval * 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            poller.running = false;
            poller.running = true;
        }
    }

    // Stream mode
    Process {
        running: root.streaming && root.exec !== ""
        command: ["sh", "-c", root.exec]
        environment: Proc.userEnv()
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: data => root.apply(data)
        }
    }
}
