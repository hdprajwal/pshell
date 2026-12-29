pragma Singleton
import QtQuick

// The widgets beside this test, found by id as if they were on disk.
QtObject {
    function has(id) { return id !== ""; }
    function get(id) { return { entry: Qt.resolvedUrl("../../" + id + ".qml") }; }
    function settingsFor(id, entry) { return entry; }
}
