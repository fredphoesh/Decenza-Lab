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

    component ValueLine: Text {
        required property string label
        required property string value
        textFormat: Text.StyledText
        font: Theme.subtitleFont
        color: root.planLabelColor
        text: "<b>" + label + "</b>  <font color='" + root.planValueColor + "'>" + value + "</font>"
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

    // AI: needs a provider set up; otherwise go to the AI settings.
    function openAi(askNow: bool): void {
        if (!ShotReviewActions.aiConfigured) { AppShell.aiSettingsRequested(); return }
        if (!shotData || !shotData.id) return
        const overlay = aiLoader.ensure() as ConversationOverlay
        overlay?.openWithShot(shotData, shotData.beanBrand || "", shotData.beanType || "",
                              shotData.profileName || "", shotData.id)
    }

    // Same suggestion the Genius Grind widget shows.
    readonly property var _activeBag: {
        const bags = BagService.bags
        const activeId = Number(BagService.activeBagId)
        for (let i = 0; i < bags.length; ++i) {
            if (Number(bags[i].id) === activeId) return bags[i]
        }
        return null
    }
    readonly property GrindSuggestionRequest geniusRequest: GrindSuggestionRequest {
        active: root._activeBag !== null
        packageId: EquipmentService.activePackageId
        roaster: String(root._activeBag ? root._activeBag.roasterName || "" : "")
        coffee: String(root._activeBag ? root._activeBag.coffeeName || "" : "")
        roastDate: String(root._activeBag ? root._activeBag.roastDate || "" : "")
        profileTitle: String(ProfileService.currentProfileSummary.title || "")
    }

    Component.onCompleted: { BagService.requestInventory(); refreshShots() }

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

    readonly property real leftWidth: width * 0.22

    // ---------------- Left column ----------------
    readonly property color planLabelColor: Theme.textColor
    readonly property color planValueColor: Theme.warningColor

    ColumnLayout {
        id: leftColumn
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: root.leftWidth
        anchors.margins: Theme.spacingMedium
        anchors.topMargin: Theme.statusBarHeight + Theme.spacingSmall
        spacing: Theme.spacingSmall
        clip: true

        // "Next Shot" / "Current Shot", with a chef's hat when following a recipe
        // and a compass when not.
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spacingMedium
            Text {
                text: root.liveMode ? TranslationManager.translate("lab.home.currentShot", "Current Shot")
                                    : TranslationManager.translate("lab.home.nextShot", "Next Shot")
                color: Theme.textColor
                font.family: Theme.titleFont.family
                font.pixelSize: Theme.scaled(30)
                font.bold: true
            }
            Image {
                Layout.preferredWidth: Theme.scaled(36)
                Layout.preferredHeight: Theme.scaled(36)
                source: Theme.emojiToImage(RecipeService.activeRecipeId >= 0 ? "🧑‍🍳" : "🧭")
                sourceSize.height: Theme.scaled(36)
                fillMode: Image.PreserveAspectFit
                Accessible.name: RecipeService.activeRecipeId >= 0
                                 ? TranslationManager.translate("lab.home.fromRecipe", "Following a recipe")
                                 : TranslationManager.translate("lab.home.noRecipe", "Not following a recipe")
                layer.enabled: true
                layer.effect: MultiEffect { colorization: 1.0; colorizationColor: Theme.textColor }
            }
        }

        // Scale readout: tap to tare.
        ValueLine {
            label: TranslationManager.translate("lab.home.scale", "SCALE")
            value: ScaleDevice && ScaleDevice.connected ? Number(MachineState.scaleWeight || 0).toFixed(1) + "g" : "--"
            AccessibleTapHandler {
                anchors.fill: parent
                accessibleName: TranslationManager.translate("lab.home.tare", "Tare scale")
                onAccessibleClicked: SteamService.request("tare", {}, SteamService.state.controlContextId)
            }
        }

        // Grind for the next shot. The existing grind control sits invisibly on top,
        // so a tap opens its usual picker.
        ValueLine {
            label: TranslationManager.translate("lab.home.grind", "GRIND")
            value: RecipeContext.preferences.dyeGrinderSetting || "–"
            LayoutBarZone {
                anchors.fill: parent
                opacity: 0.001
                zoneName: "labGrind"
                items: [{ type: "grindQuickSelect", id: "lab-grind" }]
                alignment: "left"
                itemSize: "compact"
            }
        }

        ValueLine {
            label: TranslationManager.translate("lab.home.genius", "GENIUS GRIND")
            value: String(root.geniusRequest.suggestion.setting || "") || "—"
        }

        // The shown shot's summary, with the AI microphone.
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: "transparent"
            border.color: Theme.borderColor
            border.width: 1
            radius: Theme.cardRadius
            clip: true

            Image {
                id: micIcon
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.margins: Theme.spacingSmall
                width: Theme.scaled(32); height: Theme.scaled(32)
                source: Theme.emojiToImage("🎙️")
                sourceSize.height: Theme.scaled(32)
                fillMode: Image.PreserveAspectFit
                layer.enabled: true
                layer.effect: MultiEffect { colorization: 1.0; colorizationColor: Theme.textColor }
                // Single tap: open the AI chat for this shot (type, or use the keyboard's
                // own microphone to speak). Double tap: ask the AI about this shot.
                TapHandler {
                    onSingleTapped: root.openAi(false)
                    onDoubleTapped: root.openAi(true)
                }
                Accessible.role: Accessible.Button
                Accessible.name: TranslationManager.translate("lab.home.askAi", "Ask AI about this shot")
                Accessible.focusable: true
                Accessible.onPressAction: root.openAi(true)
            }

            Flickable {
                anchors.fill: parent
                anchors.margins: Theme.spacingSmall
                anchors.topMargin: micIcon.height + Theme.spacingSmall * 2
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

        // Connection dot, Sleep, Settings.
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spacingMedium

            Item {
                id: statusDot
                Layout.preferredWidth: Theme.scaled(44)
                Layout.preferredHeight: Theme.scaled(44)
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
                    readonly property color leftColor: !statusDot.machineOk || !statusDot.scaleOk ? Theme.errorColor : Theme.successColor
                    readonly property color rightColor: statusDot.machineOk ? Theme.successColor : Theme.errorColor
                    onLeftColorChanged: requestPaint()
                    onRightColorChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d")
                        const r = Math.min(width, height) / 2
                        ctx.reset()
                        ctx.fillStyle = leftColor
                        ctx.beginPath(); ctx.moveTo(r, r); ctx.arc(r, r, r - 1, Math.PI / 2, Math.PI * 1.5); ctx.closePath(); ctx.fill()
                        ctx.fillStyle = rightColor
                        ctx.beginPath(); ctx.moveTo(r, r); ctx.arc(r, r, r - 1, -Math.PI / 2, Math.PI / 2); ctx.closePath(); ctx.fill()
                    }
                }
                // Blue flash for low water.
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

            Rectangle {
                Layout.preferredWidth: Theme.scaled(44)
                Layout.preferredHeight: Theme.scaled(44)
                radius: width / 2
                color: Theme.cardBackgroundColor
                Image {
                    anchors.centerIn: parent
                    source: "qrc:/icons/sleep.svg"
                    sourceSize.height: Theme.scaled(26)
                    Accessible.ignored: true
                    layer.enabled: true
                    layer.effect: MultiEffect { colorization: 1.0; colorizationColor: Theme.textColor }
                }
                AccessibleTapHandler {
                    anchors.fill: parent
                    accessibleName: TranslationManager.translate("lab.home.sleep", "Sleep")
                    onAccessibleClicked: LayoutActions.execute(LayoutActions.sleepButtonAction(), {})
                }
            }

            Item { Layout.fillWidth: true }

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
        }
    }

    // ---------------- Main column ----------------
    ColumnLayout {
        id: mainColumn
        anchors.left: parent.left
        anchors.leftMargin: root.leftWidth + Theme.spacingMedium * 2
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.rightMargin: Theme.spacingMedium
        anchors.bottomMargin: Theme.spacingMedium
        anchors.topMargin: Theme.statusBarHeight + Theme.spacingSmall
        spacing: Theme.spacingSmall

        // Shot plan: profile and bean, then grind, dose, yield and temperature.
        // Tap to change them in Brew Settings.
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: planColumn.implicitHeight

        Column {
            id: planColumn
            width: parent.width
            spacing: Theme.scaled(2)

            function part(label: string, value: string): string {
                return "<b>" + label + "</b> - <font color='" + root.planValueColor + "'>" + value + "</font>"
            }
            readonly property string beanName: [RecipeContext.preferences.dyeBeanBrand || "",
                                                RecipeContext.preferences.dyeBeanType || ""]
                                               .filter(x => x.length > 0).join(" ")
            readonly property int rpm: RecipeContext.preferences.dyeGrinderRpm || 0

            Text {
                width: parent.width
                elide: Text.ElideRight
                textFormat: Text.StyledText
                color: root.planLabelColor
                font: Theme.subtitleFont
                text: parent.part(TranslationManager.translate("lab.plan.profile", "PROFILE"),
                                  ProfileService.currentProfileSummary.title || "–")
                      + "&nbsp;&nbsp;&nbsp;"
                      + parent.part(TranslationManager.translate("lab.plan.bean", "BEAN"), parent.beanName || "–")
            }
            Text {
                width: parent.width
                elide: Text.ElideRight
                textFormat: Text.StyledText
                color: root.planLabelColor
                font: Theme.subtitleFont
                text: parent.part(TranslationManager.translate("lab.plan.grind", "GRIND"),
                                  (RecipeContext.preferences.dyeGrinderSetting || "–")
                                  + (parent.rpm > 0 ? " + " + parent.rpm + "rpm" : ""))
                      + "&nbsp;&nbsp;&nbsp;"
                      + parent.part(TranslationManager.translate("lab.plan.dose", "DOSE"),
                                    Number(RecipeContext.preferences.dyeBeanWeight || 0).toFixed(1) + "g")
                      + "&nbsp;&nbsp;&nbsp;"
                      + parent.part(TranslationManager.translate("lab.plan.yield", "YIELD"),
                                    Number(ProfileManager.targetWeight || 0).toFixed(1) + "g")
                      + "&nbsp;&nbsp;&nbsp;"
                      + parent.part(TranslationManager.translate("lab.plan.temp", "TEMP"),
                                    Number(root.brewTemperature()).toFixed(1) + "°C")
            }

        }
            AccessibleTapHandler {
                anchors.fill: parent
                accessibleName: TranslationManager.translate("lab.plan.edit", "Edit shot plan")
                onAccessibleClicked: if (!root.liveMode) AppShell.brewSettingsRequested()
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
                anchors.margins: Theme.scaled(4)
                spacing: 0
                visible: !root.liveMode

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    color: Theme.textColor
                    font.family: Theme.bodyFont.family
                    font.pixelSize: Theme.bodyFont.pixelSize
                    font.bold: true
                    text: [root.shotData.profileName || "",
                           [root.shotData.beanBrand || "", root.shotData.beanType || ""].filter(x => x.length > 0).join(" "),
                           root.shotData.dateTime || ""].filter(x => x.length > 0).join("  -  ")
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

                    // Grey oval grips between the time numbers: drag the graph to change shot.
                    Row {
                        visible: root.shotIds.length > 1
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Theme.scaled(4)
                        x: homeGraph.plotArea.x + homeGraph.plotArea.width * 0.03
                        width: homeGraph.plotArea.width * 0.94
                        spacing: width * 0.08
                        Repeater {
                            model: 5
                            Rectangle {
                                width: parent.width * 0.12
                                height: Theme.scaled(14)
                                radius: height / 2
                                color: Theme.textSecondaryColor
                                opacity: 0.35
                            }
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

                GraphChipRow {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: Theme.scaled(16)
                    visible: root.hasCurves
                    fullLabels: true
                    alwaysShowAll: true
                    portalAvailable: (root.shotData.portalSamples || []).length > 0
                }
            }
        }
    }

    OnDemandLoader {
        id: aiLoader
        anchors.fill: parent
        z: 200
        sourceComponent: Component {
            ConversationOverlay {
                parent: aiLoader
                width: parent.width
                height: parent.height
            }
        }
    }
}
