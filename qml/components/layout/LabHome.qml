// Decenza-Lab home screen: shot plan, action buttons, a shot graph and a left
// panel with the next shot's numbers and the shot summary.
// idle mode: the graph is the history, swiped through shot by shot.
// liveMode: the graph area is left empty for EspressoPage to draw its live graph in.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Decenza

Rectangle {
    id: root

    property bool liveMode: false
    // The graph rectangle, in this item's coordinates (EspressoPage places its live view here).
    readonly property rect graphRect: Qt.rect(graphArea.x + mainColumn.x, graphArea.y + mainColumn.y,
                                              graphArea.width, graphArea.height)

    // History stepping: newest first.
    property var shotIds: []
    property int currentIndex: 0
    property var shotData: ({})
    property string _pageRequestId: ""
    property int _pendingShotId: 0
    readonly property bool hasCurves: !!(shotData && shotData.pressure && shotData.pressure.length > 0)

    color: Theme.backgroundColor

    component StepButton: Rectangle {
        id: sb
        required property int dir
        required property string label
        signal stepped(int dir)
        Layout.preferredWidth: Theme.scaled(52)
        Layout.preferredHeight: Theme.scaled(52)
        radius: Theme.cardRadius
        color: Theme.cardBackgroundColor
        border.color: Theme.borderColor
        Text {
            anchors.centerIn: parent
            text: sb.dir > 0 ? "+" : "−"
            color: Theme.textColor
            font.pixelSize: Theme.scaled(30)
            Accessible.ignored: true
        }
        AccessibleTapHandler {
            anchors.fill: parent
            accessibleName: sb.label + (sb.dir > 0 ? " +" : " −")
            onAccessibleClicked: sb.stepped(sb.dir)
        }
    }

    component AdjustRow: RowLayout {
        id: adj
        required property string label
        signal step(int dir)
        Layout.fillWidth: true
        Layout.maximumWidth: root.leftWidth
        spacing: Theme.spacingSmall
        opacity: enabled ? 1.0 : 0.4

        StepButton { dir: -1; label: adj.label; onStepped: d => adj.step(d) }
        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: adj.label
            color: Theme.textColor
            font: Theme.bodyFont
        }
        StepButton { dir: 1; label: adj.label; onStepped: d => adj.step(d) }
    }

    component LabButton: Rectangle {
        id: btn
        required property string icon
        required property string label
        signal activated()
        Layout.fillWidth: true
        Layout.preferredHeight: Theme.scaled(64)
        radius: Theme.cardRadius
        color: Theme.cardBackgroundColor
        border.color: Theme.borderColor
        opacity: enabled ? 1.0 : 0.5

        Column {
            anchors.centerIn: parent
            spacing: Theme.spacingSmall
            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                source: btn.icon
                sourceSize.height: Theme.scaled(26)
                fillMode: Image.PreserveAspectFit
                Accessible.ignored: true
                layer.enabled: true
                layer.effect: MultiEffect { colorization: 1.0; colorizationColor: Theme.textColor }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: btn.label
                color: Theme.textColor
                font: Theme.captionFont
                Accessible.ignored: true
            }
        }
        AccessibleTapHandler {
            anchors.fill: parent
            accessibleName: btn.label
            onAccessibleClicked: btn.activated()
        }
    }


    function refreshShots(): void {
        if (liveMode) return
        _pageRequestId = HistoryService.requestPage({}, 0, 50)
    }
    function loadShotAt(index: int): void {
        if (index < 0 || index >= shotIds.length) return
        currentIndex = index
        _pendingShotId = shotIds[index]
        HistoryService.requestShot(_pendingShotId)
    }

    function brewTemperature(): real {
        return Settings.brew.hasTemperatureOverride ? Settings.brew.temperatureOverride
                                                    : ProfileManager.profileTargetTemperature
    }

    // Dose/yield/grind go through the same read-then-apply path as Brew Settings.
    property string _brewRequestId: ""
    property var _brewDelta: ({})
    function adjustBrew(doseDelta: real, yieldDelta: real): void { requestBrewChange({ dose: doseDelta, yield: yieldDelta, grind: 0 }) }
    function adjustGrind(dir: int): void { requestBrewChange({ dose: 0, yield: 0, grind: 0.5 * dir }) }
    function requestBrewChange(delta: var): void {
        if (_brewRequestId !== "") return
        _brewDelta = delta
        _brewRequestId = MachineControlService.requestBrewSettings()
    }
    function applyBrewSnapshot(snapshot: var): void {
        const d = _brewDelta
        let grind = snapshot.grindSetting || ""
        if (d.grind !== 0) {
            const g = parseFloat(grind)
            if (!isNaN(g)) grind = String(Math.max(0, Math.round((g + d.grind) * 10) / 10))
        }
        const dose = Math.max(0, Number(snapshot.doseG || 0) + d.dose)
        const yieldG = Math.max(0, ProfileManager.targetWeight + d.yield)
        MachineControlService.applyBrewSettings(snapshot.revision, {
            doseG: Math.round(dose * 10) / 10,
            grindSetting: grind,
            grindRpm: Number(snapshot.grindRpm || 0),
            yieldMode: "weight",
            yieldValue: Math.round(yieldG * 10) / 10,
            temperatureC: snapshot.hasTemperatureOverride ? Number(snapshot.temperatureC || 0)
                                                          : Number(snapshot.profileTemperatureC || 0)
        }, SteamService.state.controlContextId)
    }

    Connections {
        target: MachineControlService
        function onCompleted(requestId, operation, success, message, result) {
            if (requestId !== root._brewRequestId) return
            root._brewRequestId = ""
            if (success && result.snapshot) root.applyBrewSnapshot(result.snapshot)
        }
    }

    Component.onCompleted: refreshShots()

    Connections {
        target: HistoryService
        function onHistoryChanged() { root.refreshShots() }
        function onPageReady(requestId, offset, results, totalCount, reason) {
            if (requestId !== root._pageRequestId) return
            root._pageRequestId = ""
            var ids = []
            for (let i = 0; i < results.length; ++i) {
                const id = Number(results[i].id)
                if (id > 0) ids.push(id)
            }
            root.shotIds = ids
            root.loadShotAt(0)
        }
        function onShotReady(shotId, shot) {
            if (shotId !== root._pendingShotId) return
            root.shotData = shot
        }
    }

    // Blocks the idle page's own layout underneath from taking touches.
    MouseArea { anchors.fill: parent }

    readonly property real leftWidth: width * 0.2

    // ---------------- Left column ----------------
    ColumnLayout {
        id: leftColumn
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: root.leftWidth
        anchors.margins: Theme.spacingMedium
        anchors.topMargin: Theme.statusBarHeight + Theme.spacingSmall
        spacing: Theme.spacingMedium

        Rectangle {
            Layout.preferredWidth: Theme.scaled(48)
            Layout.preferredHeight: Theme.scaled(48)
            radius: Theme.cardRadius
            color: Theme.cardBackgroundColor
            Image {
                anchors.centerIn: parent
                source: "qrc:/icons/settings.svg"
                sourceSize.height: Theme.scaled(28)
                Accessible.ignored: true
                layer.enabled: true
                layer.effect: MultiEffect { colorization: 1.0; colorizationColor: Theme.textColor }
            }
            AccessibleTapHandler {
                anchors.fill: parent
                accessibleName: TranslationManager.translate("lab.home.settings", "Settings")
                onAccessibleClicked: AppShell.settingsRequested("")
            }
        }

        // − Name + adjusters. Values show in the shot plan next to "Next Shot".
        // Before a shot all four change the plan; during a shot only yield can
        // change (the machine takes the new weight target live).
        AdjustRow {
            label: TranslationManager.translate("lab.home.grind", "Grind")
            enabled: !root.liveMode
            onStep: dir => root.adjustGrind(dir)
        }
        AdjustRow {
            label: TranslationManager.translate("lab.home.dose", "Dose")
            enabled: !root.liveMode
            onStep: dir => root.adjustBrew(0.1 * dir, 0)
        }
        AdjustRow {
            label: TranslationManager.translate("lab.home.yield", "Yield")
            onStep: dir => root.liveMode
                    ? MachineControlService.bumpTargetWeight(MachineState.controlContextId, dir)
                    : root.adjustBrew(0, dir)
        }
        AdjustRow {
            label: TranslationManager.translate("lab.home.temp", "Temp")
            enabled: !root.liveMode
            onStep: dir => HomePresetActions.applyTemperatureOverride(root.brewTemperature() + dir)
        }

        LayoutBarZone {
            zoneName: "labGenius"
            items: [{ type: "geniusGrind", id: "lab-genius" }]
            alignment: "left"
            itemSize: "compact"
            zoneScale: 0.6
            Layout.fillWidth: true
            Layout.maximumWidth: root.leftWidth
            clip: true
        }

        // The last shown shot's summary (the same lines as its Shot Summary dialog).
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: "transparent"
            border.color: Theme.borderColor
            border.width: 1
            radius: Theme.cardRadius
            clip: true

            Flickable {
                anchors.fill: parent
                anchors.margins: Theme.spacingSmall
                contentHeight: summaryColumn.implicitHeight
                clip: true

                Column {
                    id: summaryColumn
                    width: parent.width
                    spacing: Theme.spacingSmall

                    Repeater {
                        model: root.shotData && root.shotData.summaryLines ? root.shotData.summaryLines : []
                        delegate: Text {
                            required property var modelData
                            width: summaryColumn.width
                            wrapMode: Text.Wrap
                            text: modelData.text || ""
                            font: modelData.type === "verdict" ? Theme.bodyFont : Theme.captionFont
                            color: modelData.type === "verdict" ? Theme.textColor : Theme.textSecondaryColor
                        }
                    }
                }
            }
        }

        LayoutBarZone {
            zoneName: "labBottomLeft"
            items: [{ type: "sleep", id: "lab-sleep" }]
            alignment: "left"
            zoneScale: 0.85
            Layout.fillWidth: true
            Layout.maximumWidth: root.leftWidth
            clip: true
        }
    }

    // ---------------- Main column ----------------
    ColumnLayout {
        id: mainColumn
        anchors.left: leftColumn.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: Theme.spacingMedium
        anchors.topMargin: Theme.statusBarHeight + Theme.spacingSmall
        spacing: Theme.spacingSmall

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spacingLarge

            Text {
                text: root.liveMode ? TranslationManager.translate("lab.home.currentShot", "Current Shot")
                                     : TranslationManager.translate("lab.home.nextShot", "Next Shot")
                color: Theme.textColor
                font.family: Theme.titleFont.family
                font.pixelSize: Theme.scaled(30)
                font.bold: true
            }
            LayoutBarZone {
                zoneName: "labPlan"
                items: [{ type: "shotPlan", id: "lab-plan" }]
                alignment: "left"
                Layout.fillWidth: true
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spacingMedium
            enabled: !root.liveMode

            LabButton { icon: "qrc:/icons/profile.svg"; label: TranslationManager.translate("lab.home.profiles", "Profiles"); onActivated: AppShell.profileSelectorRequested() }
            LabButton { icon: "qrc:/icons/coffeebeans.svg"; label: TranslationManager.translate("lab.home.beans", "Beans"); onActivated: AppShell.beanInfoRequested() }
            LabButton { icon: "qrc:/icons/espresso.svg"; label: TranslationManager.translate("lab.home.recipes", "Recipes"); onActivated: AppShell.recipesRequested() }
            LabButton { icon: "qrc:/icons/history.svg"; label: TranslationManager.translate("lab.home.history", "History"); onActivated: AppShell.shotHistoryRequested({}) }
            LabButton { icon: "qrc:/icons/water.svg"; label: TranslationManager.translate("lab.home.hotWater", "Hot Water"); onActivated: AppShell.hotWaterRequested() }
            LabButton { icon: "qrc:/icons/steam.svg"; label: TranslationManager.translate("lab.home.steam", "Steam"); onActivated: AppShell.steamRequested() }
            LabButton { icon: "qrc:/icons/flush.svg"; label: TranslationManager.translate("lab.home.flush", "Flush"); onActivated: AppShell.flushRequested() }
        }

        // Graph area: history when idle; EspressoPage draws the live shot over it.
        Rectangle {
            id: graphArea
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: Theme.cardBackgroundColor
            radius: Theme.cardRadius

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theme.spacingSmall
                spacing: Theme.spacingSmall
                visible: !root.liveMode

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: (root.shotData.profileName || "")
                        color: Theme.textColor
                        font.family: Theme.bodyFont.family
                        font.pixelSize: Theme.bodyFont.pixelSize
                        font.bold: true
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    Text {
                        text: root.shotData.dateTime || ""
                        color: Theme.textColor
                        font: Theme.bodyFont
                    }
                    Text {
                        visible: root.shotIds.length > 1
                        text: (root.currentIndex + 1) + " / " + root.shotIds.length
                        color: Theme.textSecondaryColor
                        font: Theme.captionFont
                    }
                }

                // Swipe like photos: the graph follows the finger; past a quarter of
                // the width it slides off and the next shot slides in from the other side.
                Item {
                    id: swipeArea
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    property int pendingDirection: 0   // +1 older (slid left), -1 newer

                    function finishDrag(dx: real): void {
                        const older = dx < 0 && root.currentIndex < root.shotIds.length - 1
                        const newer = dx > 0 && root.currentIndex > 0
                        if (Math.abs(dx) > width / 4 && (older || newer)) {
                            pendingDirection = older ? 1 : -1
                            slideOut.to = older ? -width : width
                            slideOut.start()
                        } else {
                            settle.from = slide.x
                            settle.to = 0
                            settle.start()
                        }
                    }

                    Item {
                        id: slide
                        width: swipeArea.width
                        height: swipeArea.height

                        HistoryShotGraph {
                            id: homeGraph
                                anchors.fill: parent
                            visible: root.hasCurves
                            pressureData: root.shotData.pressure || []
                            flowData: root.shotData.flow || []
                            temperatureData: root.shotData.temperature || []
                            weightData: root.shotData.weight || []
                            weightFlowRateData: root.shotData.weightFlowRate || []
                            resistanceData: root.shotData.resistance || []
                            conductanceData: root.shotData.conductance || []
                            darcyResistanceData: root.shotData.darcyResistance || []
                            conductanceDerivativeData: root.shotData.conductanceDerivative || []
                            temperatureMixData: root.shotData.temperatureMix || []
                            portalSamples: root.shotData.portalSamples || []
                            pressureGoalData: root.shotData.pressureGoal || []
                            flowGoalData: root.shotData.flowGoal || []
                            temperatureGoalData: root.shotData.temperatureGoal || []
                            temperatureMixGoalData: root.shotData.temperatureMixGoal || []
                            phaseMarkers: root.shotData.phases || []
                            maxTime: root.shotData.durationSec || 60
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: !root.hasCurves
                            text: TranslationManager.translate("lastShot.noShots", "No shots")
                            color: Theme.textSecondaryColor
                            font: Theme.bodyFont
                        }
                    }

                    NumberAnimation {
                        id: slideOut
                        target: slide; property: "x"; duration: 180; easing.type: Easing.InQuad
                        onFinished: {
                            root.loadShotAt(root.currentIndex + swipeArea.pendingDirection)
                            slide.x = -slideOut.to
                        }
                    }
                    NumberAnimation {
                        id: settle
                        target: slide; property: "x"; duration: 220; easing.type: Easing.OutCubic
                    }
                    Connections {
                        target: root
                        function onShotDataChanged() {
                            if (swipeArea.pendingDirection === 0) return
                            swipeArea.pendingDirection = 0
                            settle.from = slide.x
                            settle.to = 0
                            settle.start()
                        }
                    }

                    DragHandler {
                        id: swipeDrag
                        target: null
                        xAxis.enabled: true
                        yAxis.enabled: false
                        grabPermissions: PointerHandler.CanTakeOverFromAnything
                        onActiveTranslationChanged: if (active) slide.x = activeTranslation.x
                        onActiveChanged: if (!active) swipeArea.finishDrag(slide.x)
                    }
                    TapHandler {
                        onTapped: if (root.shotData && root.shotData.id)
                                      AppShell.shotDetailRequested(root.shotData.id, root.shotIds)
                    }
                }

                // A subtle grip showing the graph can be swiped.
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: Theme.scaled(60)
                    Layout.preferredHeight: Theme.scaled(4)
                    radius: height / 2
                    color: Theme.textSecondaryColor
                    opacity: 0.4
                    visible: root.shotIds.length > 1
                }

                GraphChipRow {
                    Layout.fillWidth: true
                    spacing: Theme.scaled(16)
                    visible: root.hasCurves
                    fullLabels: true
                    alwaysShowAll: true
                    portalAvailable: (root.shotData.portalSamples || []).length > 0
                }
            }
        }
    }
}
