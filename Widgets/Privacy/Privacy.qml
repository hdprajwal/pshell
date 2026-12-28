import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.Services
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Whether anything is listening or watching right now.
//
// The two halves are not detected the same way and it is worth knowing which
// is which. A microphone capture is a real Pipewire stream, so it arrives as
// an event and the dot appears the instant a program opens the mic. A camera
// is opened straight on /dev/videoN by most programs, which emits nothing at
// all, so that half is a poll and can be up to `interval` seconds late.
BarIndicator {
    id: root

    property var cfg: ({})

    readonly property bool showCamera: cfg.showCamera !== false
    readonly property int interval: (cfg.interval || 2) * 1000

    // A capture stream is an input stream carrying audio. Sinks are playback
    // and non-streams are the devices themselves, so both are excluded.
    readonly property var micStreams: Pipewire.nodes.values.filter(n => n.isStream && !n.isSink && n.audio)
    readonly property bool micActive: micStreams.length > 0
    property bool cameraActive: false
    // What has been logged about the camera check, so a problem it hits every
    // couple of seconds is logged once.
    property var cameraWarned: ({})

    // Properties only populate while something tracks the object, so without
    // this every stream reports an empty property map and there is no way to
    // say which program is recording.
    PwObjectTracker {
        objects: Pipewire.nodes.values
    }

    // application.name is what a program calls itself to Pipewire; the node
    // name is the fallback when it does not bother to say. A dot alone
    // cannot say who is listening, so the detail moves into the tooltip.
    readonly property string detailText: {
        const lines = root.micStreams.map(m => {
            const props = m.properties || ({});
            return String(props["application.name"] || m.name || "something") + " is using the microphone";
        });
        if (root.cameraActive)
            lines.push("The camera is in use");
        return lines.join("\n");
    }

    active: root.micActive || root.cameraActive
    // "active" rather than the default "single": a hover over the bar
    // reveals the indicators you can act on, and this is not one of
    // them. Nothing capturing means nothing to show.
    indicatorBlock: "active"

    // The mic takes the icon when both are live: it is the event-driven
    // half, so it is the one worth not missing.
    iconSource: root.micActive ? Icons.microphone(false) : Icons.first(["camera-web-symbolic", "camera-video-symbolic", "camera-photo-symbolic"])
    iconColor: Commons.Color.urgent

    // The old panel listed every capturing program by name; that detail
    // lives on here as a tooltip rather than a click target, since a status
    // dot has nothing to open.
    PanelToolTip {
        visible: root.tooltipHovered && root.detailText !== ""
        text: root.detailText
    }

    function cameraWarn(message) {
        if (message === "" || root.cameraWarned[message])
            return;
        root.cameraWarned[message] = true;
        console.warn("pshell: camera check:", message);
    }

    function cameraAnswer(answer) {
        // showCamera may have been turned off while the script ran.
        root.cameraActive = root.showCamera && answer === "yes";
        // Never quietly the same as "not in use".
        if (answer === "unknown")
            root.cameraWarn("cannot tell if a camera is in use without fuser (psmisc)");
        else if (answer !== "yes" && answer !== "no")
            root.cameraWarn("Services/camera.sh gave no answer");
    }

    // Prints yes, no or unknown. The script says how it knows, and why it
    // does not run fuser every time.
    Process {
        id: cameraProbe
        command: ["sh", Quickshell.shellDir + "/Services/camera.sh"]

        stdout: StdioCollector {
            onStreamFinished: root.cameraAnswer(String(text).trim())
        }

        stderr: StdioCollector {
            onStreamFinished: root.cameraWarn(String(text).trim())
        }
    }

    Timer {
        interval: root.interval
        running: root.showCamera
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!cameraProbe.running)
                cameraProbe.running = true;
        }
    }

    // Stop claiming the camera is live once the poll is switched off.
    onShowCameraChanged: if (!root.showCamera)
        root.cameraActive = false
}
