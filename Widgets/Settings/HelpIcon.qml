import QtQuick
import qs.Services
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The ⓘ beside a label, with the explanation in its tooltip.
MaterialIcon {
    id: root

    property string help: ""

    visible: help !== ""
    name: Glyphs.info
    size: Math.round(Style.font.body * 1.15)
    color: hover.hovered ? Commons.Color.foreground : Commons.Color.muted

    HoverHandler {
        id: hover
    }

    PanelToolTip {
        visible: hover.hovered
        text: root.help
    }
}
