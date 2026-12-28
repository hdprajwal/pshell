import QtQuick

// Enough of the type for MultiSelect to load. Nothing here runs a command.
QtObject {
    property bool running: false
    property var command: []
    property var environment: ({})
    property string workingDirectory: ""
    property QtObject stdout: null
    signal exited(int exitCode, int exitStatus)
}
