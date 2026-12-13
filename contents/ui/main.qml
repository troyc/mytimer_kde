import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    readonly property int overdueMinutes: 6 * 60 + 30   // turns red at 6:30
    // Text heights as fractions of the panel's thickness; keep the sum <= ~0.95
    readonly property real mainScale: 0.64   // elapsed time
    readonly property real subScale: 0.30    // "6 hours at" time underneath
    readonly property double minute: 60 * 1000

    // Current time, refreshed by the ticker below
    property double now: Date.now()

    readonly property double startTime: Plasmoid.configuration.startTime
    readonly property bool running: startTime > 0
    readonly property double elapsed: running ? Math.max(0, now - startTime) : 0
    readonly property bool overdue: running && elapsed >= overdueMinutes * minute
    readonly property double dueTime: startTime + overdueMinutes * minute

    // Show the label directly in the panel. (With only a compactRepresentation
    // and no fullRepresentation, Plasma 6 never created the label: blank space.)
    preferredRepresentation: fullRepresentation
    activationTogglesExpanded: false   // the hotkey restarts the timer instead

    toolTipMainText: "mytimer"
    toolTipSubText: running
        ? "Started at " + formatClock(startTime)
          + " (" + formatLong(elapsed) + " ago)"
          + "\n" + formatShort(overdueMinutes * minute) + " " + (overdue ? "was" : "will be") + " at " + formatClock(dueTime)
          + "\nClick or Meta+Z to restart · scroll to adjust ±5 min"
        : "Click or press Meta+Z to start"

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = Date.now()
    }

    function restart() {
        Plasmoid.configuration.startTime = Date.now()
        now = Date.now()
    }

    function stop() {
        Plasmoid.configuration.startTime = 0
    }

    // Positive minutes = more time has passed (moves the start earlier)
    function adjust(minutes) {
        const t = Date.now()
        now = t
        const base = running ? startTime : t
        // Never let the start move into the future
        Plasmoid.configuration.startTime = Math.min(t, base - minutes * minute)
    }

    function formatShort(ms) {
        const totalMin = Math.floor(ms / minute)
        const h = Math.floor(totalMin / 60)
        const m = totalMin % 60
        return h + ":" + (m < 10 ? "0" : "") + m
    }

    // Wall-clock time in the system's short format, e.g. "1:39 PM"
    function formatClock(ms) {
        return Qt.formatTime(new Date(ms), Qt.locale().timeFormat(Locale.ShortFormat))
    }

    function formatLong(ms) {
        const totalMin = Math.floor(ms / minute)
        const h = Math.floor(totalMin / 60)
        const m = totalMin % 60
        return h > 0 ? h + "h " + m + "m" : m + "m"
    }

    // Hotkey (Plasma's per-widget global shortcut)
    Connections {
        target: Plasmoid
        function onActivated() { root.restart() }
    }

    Component.onCompleted: {
        // Set Meta+Z once; after that, respect whatever the user configures
        if (!Plasmoid.configuration.shortcutInitialized) {
            Plasmoid.globalShortcut = "Meta+Z"
            Plasmoid.configuration.shortcutInitialized = true
        }
    }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: "Restart timer"
            icon.name: "view-refresh"
            onTriggered: root.restart()
        },
        PlasmaCore.Action {
            text: "+15 minutes"
            icon.name: "list-add"
            onTriggered: root.adjust(15)
        },
        PlasmaCore.Action {
            text: "−15 minutes"
            icon.name: "list-remove"
            enabled: root.running
            onTriggered: root.adjust(-15)
        },
        PlasmaCore.Action {
            text: "Stop timer"
            icon.name: "media-playback-stop"
            enabled: root.running
            onTriggered: root.stop()
        }
    ]

    fullRepresentation: MouseArea {
        id: area

        property int wheelDelta: 0

        Layout.minimumWidth: Math.max(label.implicitWidth, dueLabel.visible ? dueLabel.implicitWidth : 0)
                             + Kirigami.Units.smallSpacing * 2
        Layout.preferredWidth: Layout.minimumWidth
        hoverEnabled: true

        onClicked: root.restart()

        onWheel: wheel => {
            // Accumulate so touchpads don't jump many steps at once
            wheelDelta += wheel.angleDelta.y
            while (wheelDelta >= 120) { root.adjust(5);  wheelDelta -= 120 }
            while (wheelDelta <= -120) { root.adjust(-5); wheelDelta += 120 }
        }

        Column {
            anchors.centerIn: parent

            PlasmaComponents.Label {
                id: label
                anchors.horizontalCenter: parent.horizontalCenter
                font.pixelSize: Math.max(8, Math.round(area.height * root.mainScale))
                // Trim the font's built-in line spacing so both lines fit the panel
                lineHeightMode: Text.FixedHeight
                lineHeight: font.pixelSize
                text: root.running ? root.formatShort(root.elapsed) : "–:––"
                font.bold: root.overdue
                color: root.overdue ? "#e00000"
                     : root.running ? Kirigami.Theme.positiveTextColor
                     : Kirigami.Theme.disabledTextColor
            }

            PlasmaComponents.Label {
                id: dueLabel
                anchors.horizontalCenter: parent.horizontalCenter
                visible: root.running
                font.pixelSize: Math.max(7, Math.round(area.height * root.subScale))
                lineHeightMode: Text.FixedHeight
                lineHeight: font.pixelSize
                text: root.formatClock(root.dueTime)
                font.bold: root.overdue
                color: root.overdue ? "#e00000" : Kirigami.Theme.disabledTextColor
            }
        }
    }
}
