import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The kit's switch, reachable with Tab and lit in the accent when on.
ToggleSwitch {
    id: root

    cursorRing: false
    foreground: checked ? Commons.Color.accent : Commons.Color.foreground
    activeFocusOnTab: true

    Keys.onPressed: event => {
        if (event.key !== Qt.Key_Space && event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter)
            return;
        event.accepted = true;
        if (!event.isAutoRepeat)
            root.toggled();
    }

    FocusRing {
        visible: root.activeFocus
        radius: root.rounded ? height / 2 : 0
    }
}
