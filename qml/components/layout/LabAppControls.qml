pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Decenza

// Decendant: connection dot, Sleep and Settings. They belong to the app rather than to a
// shot, so they sit in the status bar's gap (StatusBar.qml), or at the end of the home
// screen's plan line when a custom status bar leaves no room.
RowLayout {
    id: root

    property real size: Theme.scaled(30)
    spacing: size * 0.35

    component ControlButton: Item {
        id: button
        required property string icon
        required property string label
        signal activated()
        Layout.preferredWidth: root.size * 1.25
        Layout.preferredHeight: root.size
        Image {
            anchors.centerIn: parent
            source: button.icon
            sourceSize.height: root.size * 0.85
            Accessible.ignored: true
            layer.enabled: true
            layer.effect: MultiEffect { colorization: 1.0; colorizationColor: Theme.textColor }
        }
        AccessibleTapHandler {
            anchors.fill: parent
            accessibleName: button.label
            onAccessibleClicked: button.activated()
        }
    }

    Item {
        id: statusDot
        Layout.preferredWidth: root.size * 0.8
        Layout.preferredHeight: root.size * 0.8
        readonly property bool machineOk: DE1Device.connected
        readonly property bool scaleOk: ScaleDevice && ScaleDevice.connected
        readonly property bool waterLow: DE1Device.connected
            && (DE1Device.waterLevelMm - 5 - Settings.app.waterRefillPoint) < 3
        Accessible.name: !machineOk ? TranslationManager.translate("lab.home.disconnected", "Machine disconnected")
                       : waterLow ? TranslationManager.translate("lab.home.waterLow", "Water low")
                       : scaleOk ? TranslationManager.translate("lab.home.connected", "Machine and scale connected")
                       : TranslationManager.translate("lab.home.noScale", "Machine connected, scale not connected")
        Canvas {
            anchors.fill: parent
            readonly property color leftColor: !statusDot.machineOk || !statusDot.scaleOk ? "#ee5a4f" : "#00cc6d"
            readonly property color rightColor: statusDot.machineOk ? "#00cc6d" : "#ee5a4f"
            onLeftColorChanged: requestPaint()
            onRightColorChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d")
                const r = Math.min(width, height) / 2
                ctx.reset()
                // Whole circle first, so equal halves show no seam.
                ctx.fillStyle = leftColor
                ctx.beginPath(); ctx.arc(r, r, r - 1, 0, Math.PI * 2); ctx.fill()
                if (Qt.colorEqual(leftColor, rightColor)) return
                ctx.fillStyle = rightColor
                ctx.beginPath(); ctx.moveTo(r, r); ctx.arc(r, r, r - 1, -Math.PI / 2, Math.PI / 2); ctx.closePath(); ctx.fill()
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Theme.waterLevelColor
            visible: statusDot.waterLow
            SequentialAnimation on opacity {
                running: statusDot.waterLow
                loops: Animation.Infinite
                NumberAnimation { to: 0.2; duration: 500 }
                NumberAnimation { to: 1.0; duration: 500 }
            }
        }
    }
    ControlButton {
        icon: "qrc:/icons/sleep.svg"
        label: TranslationManager.translate("lab.home.sleep", "Sleep")
        onActivated: LayoutActions.execute(LayoutActions.sleepButtonAction(), {})
    }
    ControlButton {
        icon: "qrc:/icons/settings.svg"
        label: TranslationManager.translate("lab.home.settings", "Settings")
        onActivated: AppShell.settingsRequested("")
    }
}
