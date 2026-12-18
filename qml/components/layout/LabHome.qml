// Decenza-Lab home screen, built to the agreed mock-up (Decenza Lab home artifact).
// All sizes come from one unit `u`: 1 px on a 1000x600 screen, scaled by the smaller
// of the width and height ratios, so the proportions hold on any landscape screen.
// idle: the graph card shows past shots (swipe to change, tap for full screen).
// liveMode: EspressoPage draws the live graph and its live bar inside `liveRect`.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Decenza

Rectangle {
    id: root

    property bool liveMode: false
    readonly property real u: Math.min(width / 1000, height / 600)
    // Graph plus the 40u row below it, in this item's coordinates. In live mode the
    // live graph and live bar fill exactly this, so the graph never moves.
    readonly property rect liveRect: {
        const p = graphBody.mapToItem(root, 0, 0)
        return Qt.rect(p.x, p.y, graphBody.width, graphBody.height)
    }
    readonly property real liveBarHeight: 40 * u

    // History stepping: newest first.
    property var shotIds: []
    property int currentIndex: 0
    property var shotData: ({})
    property string _pageRequestId: ""
    property int _pendingShotId: 0
    readonly property bool hasCurves: !!(shotData && shotData.pressure && shotData.pressure.length > 0)
    property bool fullScreen: false
    property string openList: ""        // "", "profiles", "beans" or "recipes"

    readonly property color valueColor: Theme.warningColor

    color: Theme.backgroundColor

    component ValueLine: Text {
        required property string label
        required property string value
        textFormat: Text.StyledText
        font.family: Theme.bodyFont.family
        font.pixelSize: 17 * root.u
        color: Theme.textColor
        text: "<b>" + label + "</b>&nbsp;&nbsp;<font color='" + root.valueColor + "'><b>" + value + "</b></font>"
    }

    component RoundButton: Rectangle {
        id: rb
        required property string icon
        required property string label
        property real iconSize: 20 * root.u
        signal activated()
        Layout.preferredWidth: 36 * root.u
        Layout.preferredHeight: 36 * root.u
        radius: width / 2
        color: Theme.cardBackgroundColor
        Image {
            anchors.centerIn: parent
            source: rb.icon
            sourceSize.height: rb.iconSize
            Accessible.ignored: true
            layer.enabled: true
            layer.effect: MultiEffect { colorization: 1.0; colorizationColor: Theme.textColor }
        }
        AccessibleTapHandler {
            anchors.fill: parent
            accessibleName: rb.label
            onAccessibleClicked: rb.activated()
        }
    }

    component LabButton: Rectangle {
        id: btn
        required property string icon
        required property string label
        property bool selected: false
        signal activated()
        Layout.fillWidth: true
        Layout.preferredHeight: 52 * root.u
        radius: 10 * root.u
        color: Theme.cardBackgroundColor
        border.color: selected ? root.valueColor : Theme.borderColor
        border.width: Math.max(1, root.u)
        opacity: enabled ? 1.0 : 0.5
        scale: tap.pressed ? 0.94 : 1.0
        Behavior on scale { NumberAnimation { duration: 120 } }

        Column {
            anchors.centerIn: parent
            spacing: 3 * root.u
            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                source: btn.icon
                sourceSize.height: 20 * root.u
                fillMode: Image.PreserveAspectFit
                Accessible.ignored: true
                layer.enabled: true
                layer.effect: MultiEffect { colorization: 1.0; colorizationColor: Theme.textColor }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: btn.label
                color: Theme.textColor
                font.family: Theme.bodyFont.family
                font.pixelSize: 12 * root.u
                Accessible.ignored: true
            }
        }
        AccessibleTapHandler {
            id: tap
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
    function toggleList(name: string): void {
        openList = openList === name ? "" : name
        if (openList === "beans") BagService.requestInventory()
        if (openList === "recipes") RecipeService.requestInventory()
    }
    function listItems(): var {
        if (openList === "profiles")
            return ProfileService.favoriteProfiles.map(p => ({ label: p.name || p.filename, key: p.filename }))
        if (openList === "beans")
            return BagService.bags.map(b => ({ label: [b.roasterName || "", b.coffeeName || ""].filter(x => x.length > 0).join(" "), key: b.id }))
        if (openList === "recipes")
            return RecipeService.recipes.map(r => ({ label: r.name || "", key: r.id }))
        return []
    }
    function pickListItem(key: var): void {
        if (openList === "profiles") HomePresetActions.tapProfile(String(key))
        else if (openList === "beans") BagService.requestActivateBag(key)
        else if (openList === "recipes") RecipeService.requestActivateRecipe(key)
        openList = ""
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

    // The big status word: zooms in across the middle, then shrinks and fades.
    readonly property string statusText: {
        switch (MachineState.phase) {
            case MachineState.Phase.Disconnected:       return TranslationManager.translate("machineStatus.disconnected", "Disconnected")
            case MachineState.Phase.Sleep:               return TranslationManager.translate("machineStatus.sleep", "Sleep")
            case MachineState.Phase.Idle:                return TranslationManager.translate("machineStatus.idle", "Idle")
            case MachineState.Phase.Heating:             return TranslationManager.translate("machineStatus.heating", "Heating")
            case MachineState.Phase.Ready:               return TranslationManager.translate("machineStatus.ready", "Ready")
            case MachineState.Phase.EspressoPreheating:  return TranslationManager.translate("machineStatus.preheating", "Preheating")
            case MachineState.Phase.Preinfusion:         return TranslationManager.translate("machineStatus.preinfusion", "Preinfusion")
            case MachineState.Phase.Pouring:             return TranslationManager.translate("machineStatus.pouring", "Pouring")
            case MachineState.Phase.Ending:              return TranslationManager.translate("machineStatus.ending", "Ending")
            case MachineState.Phase.Steaming:            return TranslationManager.translate("machineStatus.steaming", "Steaming")
            case MachineState.Phase.HotWater:            return TranslationManager.translate("machineStatus.hotWater", "Hot Water")
            case MachineState.Phase.Flushing:            return TranslationManager.translate("machineStatus.flushing", "Flushing")
            case MachineState.Phase.Refill:              return TranslationManager.translate("machineStatus.refill", "Refill")
            case MachineState.Phase.Descaling:           return TranslationManager.translate("machineStatus.descaling", "Descaling")
            case MachineState.Phase.Cleaning:            return TranslationManager.translate("machineStatus.cleaning", "Cleaning")
            case MachineState.Phase.Transport:           return TranslationManager.translate("machineStatus.transport", "Transport")
            case MachineState.Phase.SteamPurge:          return TranslationManager.translate("machineStatus.steamPurge", "Purging")
            default:                                         return TranslationManager.translate("machineStatus.unknown", "Unknown")
        }
    }

    onStatusTextChanged: {
        statusWord.text = statusText
        statusZoom.restart()
    }

    // ---------------- Body: left column + main column ----------------
    RowLayout {
        id: bodyRow
        anchors.fill: parent
        anchors.topMargin: Theme.statusBarHeight + 8 * root.u
        anchors.leftMargin: 10 * root.u
        anchors.rightMargin: 10 * root.u
        anchors.bottomMargin: 10 * root.u
        spacing: 12 * root.u

        // ---- Left column ----
        ColumnLayout {
            Layout.preferredWidth: root.width * 0.22
            Layout.minimumWidth: root.width * 0.22
            Layout.maximumWidth: root.width * 0.22
            Layout.fillHeight: true
            spacing: 8 * root.u

            RowLayout {
                spacing: 10 * root.u
                Layout.bottomMargin: 6 * root.u
                Text {
                    text: root.liveMode ? TranslationManager.translate("lab.home.currentShot", "Current Shot")
                                        : TranslationManager.translate("lab.home.nextShot", "Next Shot")
                    color: Theme.textColor
                    font.family: Theme.bodyFont.family
                    font.pixelSize: 31 * root.u
                    font.bold: true
                }
                Image {
                    Layout.preferredWidth: 34 * root.u
                    Layout.preferredHeight: 34 * root.u
                    source: RecipeService.activeRecipeId >= 0 ? "qrc:/icons/chefhat.svg" : "qrc:/icons/compass.svg"
                    sourceSize.height: 34 * root.u
                    fillMode: Image.PreserveAspectFit
                    Accessible.name: RecipeService.activeRecipeId >= 0
                                     ? TranslationManager.translate("lab.home.fromRecipe", "Following a recipe")
                                     : TranslationManager.translate("lab.home.noRecipe", "Not following a recipe")
                    layer.enabled: true
                    layer.effect: MultiEffect { colorization: 1.0; colorizationColor: Theme.textColor }
                }
            }

            // Scale: tap to tare.
            ValueLine {
                label: TranslationManager.translate("lab.home.scale", "SCALE")
                value: ScaleDevice && ScaleDevice.connected ? Number(MachineState.scaleWeight || 0).toFixed(1) + "g" : "--"
                AccessibleTapHandler {
                    anchors.fill: parent
                    accessibleName: TranslationManager.translate("lab.home.tare", "Tare scale")
                    onAccessibleClicked: SteamService.request("tare", {}, SteamService.state.controlContextId)
                }
            }
            // Grind: the existing grind control sits invisibly on top, so a tap opens its picker.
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

            // Shot summary, with the AI microphone.
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: "transparent"
                border.color: Theme.borderColor
                border.width: Math.max(1, root.u)
                radius: 10 * root.u
                clip: true

                Flickable {
                    anchors.fill: parent
                    anchors.margins: 8 * root.u
                    contentHeight: summaryColumn.implicitHeight
                    clip: true

                    Column {
                        id: summaryColumn
                        width: parent.width
                        spacing: 6 * root.u

                        Image {
                            width: 26 * root.u; height: 26 * root.u
                            source: Theme.emojiToImage("🎙️")
                            sourceSize.height: 26 * root.u
                            fillMode: Image.PreserveAspectFit
                            layer.enabled: true
                            layer.effect: MultiEffect { colorization: 1.0; colorizationColor: Theme.textColor }
                            // Single tap: open the AI chat (type, or use the keyboard's microphone).
                            // Double tap: ask the AI about this shot.
                            TapHandler {
                                onSingleTapped: root.openAi(false)
                                onDoubleTapped: root.openAi(true)
                            }
                            Accessible.role: Accessible.Button
                            Accessible.name: TranslationManager.translate("lab.home.askAi", "Ask AI about this shot")
                            Accessible.focusable: true
                            Accessible.onPressAction: root.openAi(true)
                        }
                        Repeater {
                            model: root.shotData && root.shotData.summaryLines ? root.shotData.summaryLines : []
                            delegate: Text {
                                required property var modelData
                                width: summaryColumn.width
                                wrapMode: Text.Wrap
                                text: modelData.text || ""
                                font.family: Theme.bodyFont.family
                                font.pixelSize: (modelData.type === "verdict" ? 15 : 13) * root.u
                                color: modelData.type === "verdict" ? Theme.textColor : Theme.textSecondaryColor
                            }
                        }
                    }
                }
            }

            // Connection dot, Sleep, Settings.
            RowLayout {
                Layout.fillWidth: true
                spacing: 10 * root.u

                Item {
                    id: statusDot
                    Layout.preferredWidth: 38 * root.u
                    Layout.preferredHeight: 38 * root.u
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
                        onWidthChanged: requestPaint()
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
                RoundButton {
                    icon: "qrc:/icons/sleep.svg"
                    label: TranslationManager.translate("lab.home.sleep", "Sleep")
                    onActivated: LayoutActions.execute(LayoutActions.sleepButtonAction(), {})
                }
                Item { Layout.fillWidth: true }
                RoundButton {
                    icon: "qrc:/icons/settings.svg"
                    label: TranslationManager.translate("lab.home.settings", "Settings")
                    iconSize: 24 * root.u
                    onActivated: AppShell.settingsRequested("")
                }
            }
        }

        // ---- Main column ----
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6 * root.u

            // Shot plan; tap to change it in Brew Settings.
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: planColumn.implicitHeight
                Column {
                    id: planColumn
                    width: parent.width
                    function part(label: string, value: string): string {
                        return "<b>" + label + "</b> - <font color='" + root.valueColor + "'>" + value + "</font>&nbsp;&nbsp;&nbsp;&nbsp;"
                    }
                    readonly property string beanName: [RecipeContext.preferences.dyeBeanBrand || "",
                                                        RecipeContext.preferences.dyeBeanType || ""]
                                                       .filter(x => x.length > 0).join(" ")
                    readonly property int rpm: RecipeContext.preferences.dyeGrinderRpm || 0
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        textFormat: Text.StyledText
                        color: Theme.textColor
                        font.family: Theme.bodyFont.family
                        font.pixelSize: 16 * root.u
                        text: planColumn.part(TranslationManager.translate("lab.plan.profile", "PROFILE"),
                                              ProfileService.currentProfileSummary.title || "–")
                              + planColumn.part(TranslationManager.translate("lab.plan.bean", "BEAN"), planColumn.beanName || "–")
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        textFormat: Text.StyledText
                        color: Theme.textColor
                        font.family: Theme.bodyFont.family
                        font.pixelSize: 16 * root.u
                        text: planColumn.part(TranslationManager.translate("lab.plan.grind", "GRIND"),
                                              (RecipeContext.preferences.dyeGrinderSetting || "–")
                                              + (planColumn.rpm > 0 ? " + " + planColumn.rpm + "rpm" : ""))
                              + planColumn.part(TranslationManager.translate("lab.plan.dose", "DOSE"),
                                                Number(RecipeContext.preferences.dyeBeanWeight || 0).toFixed(1) + "g")
                              + planColumn.part(TranslationManager.translate("lab.plan.yield", "YIELD"),
                                                Number(ProfileManager.targetWeight || 0).toFixed(1) + "g")
                              + planColumn.part(TranslationManager.translate("lab.plan.temp", "TEMP"),
                                                Number(root.brewTemperature()).toFixed(0) + "°C")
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
                spacing: 7 * root.u
                enabled: !root.liveMode

                LabButton { icon: "qrc:/icons/profile.svg"; label: TranslationManager.translate("lab.home.profiles", "Profiles"); selected: root.openList === "profiles"; onActivated: root.toggleList("profiles") }
                LabButton { icon: "qrc:/icons/coffeebeans.svg"; label: TranslationManager.translate("lab.home.beans", "Beans"); selected: root.openList === "beans"; onActivated: root.toggleList("beans") }
                LabButton { icon: "qrc:/icons/espresso.svg"; label: TranslationManager.translate("lab.home.recipes", "Recipes"); selected: root.openList === "recipes"; onActivated: root.toggleList("recipes") }
                LabButton { icon: "qrc:/icons/history.svg"; label: TranslationManager.translate("lab.home.history", "History"); onActivated: AppShell.shotHistoryRequested({}) }
                LabButton { icon: "qrc:/icons/water.svg"; label: TranslationManager.translate("lab.home.hotWater", "Hot Water"); onActivated: AppShell.hotWaterRequested() }
                LabButton { icon: "qrc:/icons/steam.svg"; label: TranslationManager.translate("lab.home.steam", "Steam"); onActivated: AppShell.steamRequested() }
                LabButton { icon: "qrc:/icons/flush.svg"; label: TranslationManager.translate("lab.home.flush", "Flush"); onActivated: AppShell.flushRequested() }
            }

            // Choices for the tapped button; slides open and the graph shrinks smoothly.
            ListView {
                id: choiceRow
                Layout.fillWidth: true
                Layout.preferredHeight: root.openList !== "" && !root.liveMode ? 40 * root.u : 0
                Behavior on Layout.preferredHeight { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                clip: true
                orientation: ListView.Horizontal
                spacing: 8 * root.u
                boundsBehavior: Flickable.StopAtBounds
                model: root.openList !== "" ? root.listItems() : []
                delegate: Rectangle {
                    id: choice
                    required property var modelData
                    height: choiceRow.height
                    width: choiceText.implicitWidth + 28 * root.u
                    radius: height / 2
                    color: Theme.cardBackgroundColor
                    border.color: Theme.borderColor
                    border.width: Math.max(1, root.u)
                    Text {
                        id: choiceText
                        anchors.centerIn: parent
                        text: choice.modelData.label
                        color: Theme.textColor
                        font.family: Theme.bodyFont.family
                        font.pixelSize: 14 * root.u
                    }
                    AccessibleTapHandler {
                        anchors.fill: parent
                        accessibleName: choice.modelData.label
                        onAccessibleClicked: root.pickListItem(choice.modelData.key)
                    }
                }
                // Soft fade at the right edge hints there is more to swipe to.
                Rectangle {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 60 * root.u
                    visible: choiceRow.contentWidth > choiceRow.width
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 1.0; color: Theme.backgroundColor }
                    }
                }
            }

            // ---- Graph card ----
            Rectangle {
                id: graphCard
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: Theme.cardBackgroundColor
                radius: 12 * root.u

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6 * root.u
                    anchors.rightMargin: 6 * root.u
                    anchors.topMargin: 4 * root.u
                    anchors.bottomMargin: 4 * root.u
                    spacing: 0

                    Text {
                        Layout.fillWidth: true
                        Layout.leftMargin: 4 * root.u
                        elide: Text.ElideRight
                        color: Theme.textColor
                        font.family: Theme.bodyFont.family
                        font.pixelSize: 15 * root.u
                        font.bold: true
                        text: root.liveMode
                              ? [ProfileService.currentProfileSummary.title || "", planColumn.beanName,
                                 TranslationManager.translate("lab.home.now", "now")].filter(x => x.length > 0).join("  -  ")
                              : [root.shotData.profileName || "",
                                 [root.shotData.beanBrand || "", root.shotData.beanType || ""].filter(x => x.length > 0).join(" "),
                                 root.shotData.dateTime || ""].filter(x => x.length > 0).join("  -  ")
                    }

                    // Graph + the 40u row below it. In live mode EspressoPage draws here.
                    Item {
                        id: graphBody
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Item {
                            id: swipeArea
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.bottom: chipRow.top
                            clip: true
                            visible: !root.liveMode

                            property int pendingDirection: 0   // +1 older (slid left), -1 newer

                            function finishDrag(dx: real): void {
                                const older = dx < 0 && root.currentIndex < root.shotIds.length - 1
                                const newer = dx > 0 && root.currentIndex > 0
                                if (Math.abs(dx) > width / 5 && (older || newer)) {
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
                                    font.family: Theme.bodyFont.family
                                    font.pixelSize: 16 * root.u
                                }
                            }

                            NumberAnimation {
                                id: slideOut
                                target: slide; property: "x"; duration: 200; easing.type: Easing.InQuad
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

                            // The whole graph is the swipe surface; a tap goes full screen.
                            DragHandler {
                                target: null
                                xAxis.enabled: true
                                yAxis.enabled: false
                                grabPermissions: PointerHandler.CanTakeOverFromAnything
                                onActiveTranslationChanged: if (active) slide.x = activeTranslation.x
                                onActiveChanged: if (!active) swipeArea.finishDrag(slide.x)
                            }
                            TapHandler {
                                grabPermissions: PointerHandler.CanTakeOverFromAnything
                                onTapped: root.fullScreen = true
                            }
                        }

                        // Line toggles: same height as the live bar so nothing moves.
                        Item {
                            id: chipRow
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: root.liveBarHeight
                            visible: !root.liveMode
                            GraphChipRow {
                                anchors.centerIn: parent
                                spacing: 10 * root.u
                                visible: root.hasCurves
                                fullLabels: true
                                alwaysShowAll: true
                                portalAvailable: (root.shotData.portalSamples || []).length > 0
                            }
                        }
                    }
                }
            }
        }
    }

    // Full-screen graph (idle): tap to return.
    Rectangle {
        anchors.fill: parent
        anchors.topMargin: Theme.statusBarHeight
        visible: root.fullScreen && !root.liveMode
        color: Theme.cardBackgroundColor
        HistoryShotGraph {
            anchors.fill: parent
            anchors.margins: 8 * root.u
            pressureData: homeGraph.pressureData
            flowData: homeGraph.flowData
            temperatureData: homeGraph.temperatureData
            weightData: homeGraph.weightData
            weightFlowRateData: homeGraph.weightFlowRateData
            resistanceData: homeGraph.resistanceData
            conductanceData: homeGraph.conductanceData
            darcyResistanceData: homeGraph.darcyResistanceData
            conductanceDerivativeData: homeGraph.conductanceDerivativeData
            temperatureMixData: homeGraph.temperatureMixData
            portalSamples: homeGraph.portalSamples
            pressureGoalData: homeGraph.pressureGoalData
            flowGoalData: homeGraph.flowGoalData
            temperatureGoalData: homeGraph.temperatureGoalData
            temperatureMixGoalData: homeGraph.temperatureMixGoalData
            phaseMarkers: homeGraph.phaseMarkers
            maxTime: homeGraph.maxTime
        }
        TapHandler {
            grabPermissions: PointerHandler.CanTakeOverFromAnything
            onTapped: root.fullScreen = false
        }
    }

    Text {
        id: statusWord
        anchors.centerIn: parent
        font.family: Theme.bodyFont.family
        font.pixelSize: 90 * root.u
        font.bold: true
        color: Theme.successColor
        opacity: 0
        scale: 0.6
        z: 100
        SequentialAnimation {
            id: statusZoom
            ParallelAnimation {
                NumberAnimation { target: statusWord; property: "opacity"; from: 0; to: 1; duration: 200 }
                NumberAnimation { target: statusWord; property: "scale"; from: 0.6; to: 1.1; duration: 200 }
            }
            NumberAnimation { target: statusWord; property: "scale"; to: 1.0; duration: 150 }
            PauseAnimation { duration: 700 }
            ParallelAnimation {
                NumberAnimation { target: statusWord; property: "opacity"; to: 0; duration: 400 }
                NumberAnimation { target: statusWord; property: "scale"; to: 0.3; duration: 400 }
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
