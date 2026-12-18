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
import QtCore as QC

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
    // The shot sliding in beside the current one while swiping.
    property var neighbourData: ({})
    property int _neighbourShotId: 0
    property int _neighbourIndex: -1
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

    component ShotGraphFor: HistoryShotGraph {
        required property var shot
        pressureData: shot.pressure || []
        flowData: shot.flow || []
        temperatureData: shot.temperature || []
        weightData: shot.weight || []
        weightFlowRateData: shot.weightFlowRate || []
        resistanceData: shot.resistance || []
        conductanceData: shot.conductance || []
        darcyResistanceData: shot.darcyResistance || []
        conductanceDerivativeData: shot.conductanceDerivative || []
        temperatureMixData: shot.temperatureMix || []
        portalSamples: shot.portalSamples || []
        pressureGoalData: shot.pressureGoal || []
        flowGoalData: shot.flowGoal || []
        temperatureGoalData: shot.temperatureGoal || []
        temperatureMixGoalData: shot.temperatureMixGoal || []
        phaseMarkers: shot.phases || []
        maxTime: shot.durationSec || 60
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
        if (openList === "steam") HomePresetActions.offerMilkSample("idlePopup")
        else HomePresetActions.withdrawMilkSample("idlePopup")
    }
    function listItems(): var {
        if (openList === "profiles")
            return ProfileService.favoriteProfiles.map(p => ({ label: p.name || p.filename, key: p.filename,
                                                              selected: p.filename === ProfileService.currentProfileSummary.filename }))
        if (openList === "beans")
            return BagService.bags.map(b => ({ label: [b.roasterName || "", b.coffeeName || ""].filter(x => x.length > 0).join(" "),
                                               key: b.id, selected: Number(b.id) === Number(BagService.activeBagId) }))
        if (openList === "recipes")
            return RecipeService.recipes.map(r => ({ label: r.name || "", key: r.id, selected: r.id === RecipeService.activeRecipeId }))
        if (openList === "hotwater")
            return (RecipeContext.preferences.waterVesselPresets || []).map((v, i) => ({ label: v.name || "", key: i,
                                                              selected: i === RecipeContext.preferences.selectedWaterVessel }))
        if (openList === "flush")
            return (RecipeContext.preferences.flushPresets || []).map((f, i) => ({ label: f.name || "", key: i,
                                                              selected: i === RecipeContext.preferences.selectedFlushPreset }))
        return []
    }
    // Same taps as the classic home rows: the first selects, a second on the
    // selected one starts it.
    function pickListItem(key: var): void {
        if (openList === "profiles") HomePresetActions.tapProfile(String(key))
        else if (openList === "beans") BagService.requestActivateBag(key)
        else if (openList === "recipes") HomePresetActions.tapRecipe(Number(key))
        else if (openList === "hotwater") HomePresetActions.tapWaterVessel(Number(key))
        else if (openList === "flush") HomePresetActions.tapFlushPreset(Number(key))
    }

    // ---- AI in the summary box ----
    // Double tap: ask about this shot and show the answer here. Single tap: a question
    // box (the keyboard's own microphone lets you speak it).
    property string aiAnswer: ""
    property string aiPendingQuestion: ""
    property string _aiOpenRequest: ""
    property bool aiAsking: false
    property bool aiTyping: false
    property int _aiShotId: 0
    QC.Settings {
        id: aiStore
        category: "labAi"
        property string answers: "{}"
    }
    function storedAnswer(id: int): string {
        try { return JSON.parse(aiStore.answers)[String(id)] || "" } catch (e) { return "" }
    }
    function storeAnswer(id: int, text: string): void {
        let map = {}
        try { map = JSON.parse(aiStore.answers) } catch (e) {}
        map[String(id)] = text
        aiStore.answers = JSON.stringify(map)
    }
    // Shown as plain text: drop code blocks and markdown emphasis.
    function cleanAnswer(text: string): string {
        return text.replace(/```[\s\S]*?```/g, "").replace(/\*\*/g, "").replace(/\n{3,}/g, "\n\n").trim()
    }
    function closeQuestion(): void {
        aiTyping = false
        questionField.focus = false
        Keyboard.hide()
    }
    TapHandler {
        enabled: root.aiTyping
        onTapped: (eventPoint, button) => {
            const p = questionBox.mapFromItem(root, eventPoint.position)
            if (!questionBox.contains(p)) root.closeQuestion()
        }
    }
    function askAi(question: string): void {
        if (!ShotReviewActions.aiConfigured) { AppShell.aiSettingsRequested(); return }
        if (!shotData || !shotData.id || question.trim() === "") return
        closeQuestion()
        aiAnswer = ""
        aiAsking = true
        _aiShotId = shotData.id
        aiPendingQuestion = question
        _aiOpenRequest = ConversationSession.request("openShot", {
            shot: { tasteBalance: shotData.tasteBalance || "", tasteBody: shotData.tasteBody || "",
                    enjoyment0to100: shotData.enjoyment0to100 || 0 },
            shotId: shotData.id,
            shotLabel: shotData.dateTime || ""
        })
    }
    function startAiQuestion(): void {
        if (!ShotReviewActions.aiConfigured) { AppShell.aiSettingsRequested(); return }
        aiTyping = true
        questionField.text = ""
        questionField.forceActiveFocus()
        Keyboard.show()
    }
    Connections {
        target: ConversationSession
        function onCompleted(requestId, operation, success, result, reason) {
            if (operation === "openShot" && requestId === root._aiOpenRequest) {
                root._aiOpenRequest = ""
                if (!success) { root.aiAsking = false; root.aiAnswer = String(reason); return }
                ConversationSession.request("sendMessage", { text: root.aiPendingQuestion })
            }
        }
        function onStateChanged() {
            const reply = ConversationSession.state.lastResponse || ""
            if (root.aiAsking && reply !== "" && !ConversationSession.busy) {
                root.aiAsking = false
                root.storeAnswer(root._aiShotId, root.cleanAnswer(reply))
                if (root.shotData && root.shotData.id === root._aiShotId)
                    root.aiAnswer = root.cleanAnswer(reply)
            }
        }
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
            if (shotId === root._neighbourShotId) { root.neighbourData = shot; return }
            if (shotId !== root._pendingShotId) return
            root.shotData = shot
            root.aiAnswer = root.storedAnswer(Number(shot.id || 0))
            if (root.aiTyping) root.closeQuestion()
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
            spacing: 14 * root.u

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
                AccessibleTapHandler {
                    anchors.fill: parent
                    accessibleName: TranslationManager.translate("lab.home.genius.open", "Genius Grind")
                    onAccessibleClicked: geniusDialog.openFor(Number(BagService.activeBagId),
                                                              String(ProfileService.currentProfileSummary.title || ""))
                }
                GeniusGrindDialog { id: geniusDialog }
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
                            TapHandler {
                                onTapped: (eventPoint, button) => {
                                    if (tapCount >= 2) {
                                        micSingle.stop()
                                        root.askAi(TranslationManager.translate("lab.ai.whatDidYouThink", "What did you think of this shot?"))
                                    } else {
                                        micSingle.restart()
                                    }
                                }
                            }
                            // Gesture disambiguation: a single tap only counts once no second tap follows.
                            Timer {
                                id: micSingle
                                interval: Application.styleHints.mouseDoubleClickInterval
                                onTriggered: root.startAiQuestion()
                            }
                            Accessible.role: Accessible.Button
                            Accessible.name: TranslationManager.translate("lab.home.askAi", "Ask AI about this shot")
                            Accessible.focusable: true
                            Accessible.onPressAction: root.askAi(TranslationManager.translate("lab.ai.whatDidYouThink", "What did you think of this shot?"))
                        }
                        Text {
                            width: summaryColumn.width
                            visible: root.aiAsking || root.aiAnswer !== ""
                            wrapMode: Text.Wrap
                            text: root.aiAsking ? TranslationManager.translate("lab.ai.waiting", "Asking the AI — one moment…") : root.aiAnswer
                            font.family: Theme.bodyFont.family
                            font.pixelSize: 14 * root.u
                            color: Theme.textColor
                        }
                        Repeater {
                            model: root.aiAsking || root.aiAnswer !== "" ? []
                                   : root.shotData && root.shotData.summaryLines ? root.shotData.summaryLines : []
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

                // Typing a question: the whole box becomes the text field.
                Rectangle {
                    id: questionBox
                    anchors.fill: parent
                    visible: root.aiTyping
                    color: Theme.surfaceColor
                    radius: parent.radius
                    TextEdit {
                        id: questionField
                        anchors.fill: parent
                        anchors.margins: 10 * root.u
                        wrapMode: TextEdit.Wrap
                        color: Theme.textColor
                        font.family: Theme.bodyFont.family
                        font.pixelSize: 16 * root.u
                        Accessible.role: Accessible.EditableText
                        Accessible.name: TranslationManager.translate("lab.ai.askPlaceholder", "Ask about this shot…")
                        Keys.onReturnPressed: { Keyboard.commit(); root.askAi(text) }
                        Text {
                            visible: questionField.text === ""
                            text: TranslationManager.translate("lab.ai.askHint", "Ask about this shot, then press Enter…")
                            color: Theme.textSecondaryColor
                            font: questionField.font
                            width: parent.width
                            wrapMode: Text.Wrap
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
                        readonly property color leftColor: !statusDot.machineOk || !statusDot.scaleOk ? "#ee5a4f" : "#00cc6d"
                        readonly property color rightColor: statusDot.machineOk ? "#00cc6d" : "#ee5a4f"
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
                        return "<b>" + label + "</b> - <font color='" + root.valueColor + "'>" + Theme.escapeHtml(value) + "</font>&nbsp;&nbsp;&nbsp;&nbsp;"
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
                        text: planColumn.part(Theme.escapeHtml(TranslationManager.translate("lab.plan.profile", "PROFILE")),
                                              ProfileService.currentProfileSummary.title || "–")
                              + planColumn.part(Theme.escapeHtml(TranslationManager.translate("lab.plan.bean", "BEAN")), planColumn.beanName || "–")
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        textFormat: Text.StyledText
                        color: Theme.textColor
                        font.family: Theme.bodyFont.family
                        font.pixelSize: 16 * root.u
                        text: planColumn.part(Theme.escapeHtml(TranslationManager.translate("lab.plan.grind", "GRIND")),
                                              (RecipeContext.preferences.dyeGrinderSetting || "–")
                                              + (planColumn.rpm > 0 ? " + " + planColumn.rpm + "rpm" : ""))
                              + planColumn.part(Theme.escapeHtml(TranslationManager.translate("lab.plan.dose", "DOSE")),
                                                Number(RecipeContext.preferences.dyeBeanWeight || 0).toFixed(1) + "g")
                              + planColumn.part(Theme.escapeHtml(TranslationManager.translate("lab.plan.yield", "YIELD")),
                                                Number(ProfileManager.targetWeight || 0).toFixed(1) + "g")
                              + planColumn.part(Theme.escapeHtml(TranslationManager.translate("lab.plan.temp", "TEMP")),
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
                LabButton { icon: "qrc:/icons/water.svg"; label: TranslationManager.translate("lab.home.hotWater", "Hot Water"); selected: root.openList === "hotwater"; onActivated: root.toggleList("hotwater") }
                LabButton { icon: "qrc:/icons/steam.svg"; label: TranslationManager.translate("lab.home.steam", "Steam"); selected: root.openList === "steam"; onActivated: root.toggleList("steam") }
                LabButton { icon: "qrc:/icons/flush.svg"; label: TranslationManager.translate("lab.home.flush", "Flush"); selected: root.openList === "flush"; onActivated: root.toggleList("flush") }
            }

            // Choices for the tapped button; slides open and the graph shrinks smoothly.
            ListView {
                id: choiceRow
                Layout.fillWidth: true
                Layout.preferredHeight: root.openList !== "" && root.openList !== "steam" && !root.liveMode ? 40 * root.u : 0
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
                    border.color: choice.modelData.selected ? root.valueColor : Theme.borderColor
                    border.width: Math.max(1, root.u) * (choice.modelData.selected ? 2 : 1)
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

            // Steam: the app's own jug row, with the live milk weight beside each name.
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: root.openList === "steam" && !root.liveMode ? steamPicker.implicitHeight : 0
                Behavior on Layout.preferredHeight { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                clip: true
                SteamPitcherPicker {
                    id: steamPicker
                    width: parent.width
                    maxWidth: parent.width
                    milkSurface: "idlePopup"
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

                            // Ask for the shot on the side the finger is heading to.
                            function prepareNeighbour(dx: real): void {
                                const idx = root.currentIndex + (dx < 0 ? 1 : -1)
                                if (idx === root._neighbourIndex || idx < 0 || idx >= root.shotIds.length) return
                                root._neighbourIndex = idx
                                root.neighbourData = ({})
                                root._neighbourShotId = root.shotIds[idx]
                                HistoryService.requestShot(root._neighbourShotId)
                            }
                            function finishDrag(dx: real): void {
                                const canGo = root._neighbourIndex >= 0 && root._neighbourIndex < root.shotIds.length
                                              && (dx < 0) === (root._neighbourIndex > root.currentIndex)
                                if (Math.abs(dx) > width / 5 && canGo) {
                                    slideAnim.to = (dx < 0 ? -1.5 : 1.5) * width
                                } else {
                                    slideAnim.to = 0
                                }
                                slideAnim.from = slide.x
                                slideAnim.start()
                            }

                            Item {
                                id: slide
                                width: swipeArea.width
                                height: swipeArea.height

                                ShotGraphFor {
                                    id: homeGraph
                                    anchors.fill: parent
                                    visible: root.hasCurves
                                    shot: root.shotData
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
                            // Rides alongside, so the next shot is already coming in.
                            ShotGraphFor {
                                width: swipeArea.width
                                height: swipeArea.height
                                x: slide.x + (root._neighbourIndex > root.currentIndex ? 1.5 : -1.5) * swipeArea.width
                                visible: slide.x !== 0 && root._neighbourIndex >= 0
                                shot: root.neighbourData
                            }

                            NumberAnimation {
                                id: slideAnim
                                target: slide; property: "x"; duration: 280; easing.type: Easing.OutCubic
                                onFinished: {
                                    if (slide.x !== 0) {
                                        root.currentIndex = root._neighbourIndex
                                        root._pendingShotId = root._neighbourShotId
                                        if (root.neighbourData && root.neighbourData.id) root.shotData = root.neighbourData
                                        else HistoryService.requestShot(root._pendingShotId)
                                    }
                                    root._neighbourIndex = -1
                                    slide.x = 0
                                }
                            }

                            // The whole graph is the swipe surface; a tap opens the shot.
                            DragHandler {
                                target: null
                                xAxis.enabled: true
                                yAxis.enabled: false
                                grabPermissions: PointerHandler.CanTakeOverFromAnything
                                onActiveTranslationChanged: if (active) {
                                    swipeArea.prepareNeighbour(activeTranslation.x)
                                    slide.x = activeTranslation.x
                                }
                                onActiveChanged: if (!active) swipeArea.finishDrag(slide.x)
                            }
                            TapHandler {
                                grabPermissions: PointerHandler.CanTakeOverFromAnything
                                onTapped: if (root.shotData && root.shotData.id)
                                              AppShell.shotDetailRequested(root.shotData.id, root.shotIds)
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

    // Filling the tank: big, half-transparent water volume in the middle.
    Text {
        anchors.centerIn: parent
        z: 50
        visible: MachineState.phase === MachineState.Phase.Refill
        text: DE1Device.waterLevelMl + " " + TranslationManager.translate("waterlevel.unit.ml", "ml")
        font.family: Theme.bodyFont.family
        font.pixelSize: 140 * root.u
        font.bold: true
        color: Theme.primaryColor
        opacity: 0.5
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

}
