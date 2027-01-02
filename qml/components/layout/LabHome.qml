// Decenza-Lab home screen, built to the agreed mock-up (Decenza Lab home artifact).
// All sizes come from one unit `u`: 1 px on a 1000x600 screen, scaled by the smaller
// of the width and height ratios, so the proportions hold on any landscape screen.
// idle: the graph card shows past shots (swipe to change, tap for full screen).
// liveMode: EspressoPage draws the live graph and its live bar inside `liveRect`.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import QtQuick.Window
import Decenza
import "../GrindSuggestionText.js" as GrindSuggestionText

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
    // Neighbouring shots, loaded ahead so a swipe never waits on the database.
    property var prevData: ({})
    property var nextData: ({})
    property int _prevShotId: 0
    property int _nextShotId: 0
    function prefetchNeighbours(): void {
        prevData = ({}); nextData = ({})
        _prevShotId = currentIndex > 0 ? shotIds[currentIndex - 1] : 0
        _nextShotId = currentIndex + 1 < shotIds.length ? shotIds[currentIndex + 1] : 0
        if (_prevShotId > 0) HistoryService.requestShot(_prevShotId)
        if (_nextShotId > 0) HistoryService.requestShot(_nextShotId)
    }
    property int _shownShotId: 0
    onShotDataChanged: {
        const id = Number(shotData && shotData.id ? shotData.id : 0)
        if (id !== _shownShotId) closeQuestion()
        _shownShotId = id
    }
    property string openList: ""        // "", "profiles", "beans" or "recipes"

    readonly property color valueColor: Theme.warningColor

    color: Theme.backgroundColor

    // The whole row (label and value) is the tap target.
    component ValueLine: Text {
        required property string label
        required property string value
        property string note: ""       // small, after the value
        property bool dim: false
        opacity: dim ? 0.5 : 1
        Layout.fillWidth: true
        topPadding: 5 * root.u
        bottomPadding: 5 * root.u
        // Shrinks to fit before it cuts anything off.
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 11 * root.u
        elide: Text.ElideRight
        textFormat: Text.StyledText
        font.family: Theme.bodyFont.family
        font.pixelSize: 17 * root.u
        color: Theme.textColor
        text: "<b>" + label + "</b>&nbsp;&nbsp;<font color='" + root.valueColor + "'><b>" + value + "</b></font>"
              + (note !== "" ? "&nbsp;<font size='2'>\u00b7&nbsp;" + note + "</font>" : "")
    }

    component ShotGraphFor: HistoryShotGraph {
        required property var shot
        curveSource: LabPrefs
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
        showEndingLetters: false
        showEndingValues: Settings.graph.showStepEndings
    }

    component LabButton: Rectangle {
        id: btn
        required property string icon
        required property string label
        property bool selected: false
        // Layout widget type: long-press and double-tap follow that widget's settings.
        property string widgetType: ""
        property string badge: ""
        property string defaultLongPress: ""
        property string defaultDoubleTap: ""
        readonly property var widget: root.widgetFor(widgetType)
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
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: btnIcon.width; height: btnIcon.height
                Image {
                    id: btnIcon
                    source: btn.icon
                    sourceSize.height: 20 * root.u
                    fillMode: Image.PreserveAspectFit
                    Accessible.ignored: true
                    layer.enabled: true
                    layer.effect: MultiEffect { colorization: 1.0; colorizationColor: Theme.textColor }
                }
                // Optional emoji to the right of the icon (History's ⭐ = favourites on hold/double tap).
                Image {
                    visible: btn.badge !== ""
                    anchors.left: btnIcon.right
                    anchors.leftMargin: 3 * root.u
                    anchors.verticalCenter: btnIcon.verticalCenter
                    source: btn.badge !== "" ? Theme.emojiToImage(btn.badge) : ""
                    sourceSize.height: 13 * root.u
                    height: 13 * root.u; width: 13 * root.u
                }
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
            supportLongPress: btn.defaultLongPress !== "" || LayoutActions.hasGesture(btn.widget, "longPressAction")
            supportDoubleClick: btn.defaultDoubleTap !== "" || LayoutActions.hasGesture(btn.widget, "doubleclickAction")
            onAccessibleClicked: btn.activated()
            onAccessibleLongPressed: if (!LayoutActions.runGesture(btn.widget, "longPressAction", {}) && btn.defaultLongPress !== "")
                                         LayoutActions.execute(btn.defaultLongPress, {})
            onAccessibleDoubleClicked: if (!LayoutActions.runGesture(btn.widget, "doubleclickAction", {}) && btn.defaultDoubleTap !== "")
                                           LayoutActions.execute(btn.defaultDoubleTap, {})
        }
    }

    // The user's own widget of this type from their layout, with its gesture settings.
    // On a recipe only while its profile and bean are still the ones in use.
    readonly property bool followingRecipe: {
        const id = RecipeService.activeRecipeId
        if (id < 0) return false
        const r = RecipeService.recipes.find(x => x.id === id)
        if (!r) return true
        if (r.profileTitle && r.profileTitle !== (ProfileService.currentProfileSummary.title || "")) return false
        if (Number(r.bagId || 0) > 0 && Number(r.bagId) !== Number(BagService.activeBagId)) return false
        return true
    }

    // The text the summary box is showing.
    // The text the box holds: the notes, or what is being typed.
    function boxText(): string {
        if (_testBoxText !== "") return _testBoxText
        return aiTyping ? questionField.text.trim() : notes
    }
    property string _copyRequest: ""
    Connections {
        target: LocalClipboard
        function onOperationCompleted(requestId, operation, success, text, reason) {
            if (requestId === root._copyRequest && root._copyRequest !== "") root.showCopied(success)
        }
    }
    function showCopied(copied: bool): void {
        _copyRequest = ""
        copiedToast.copied = copied
        const t = copyButton.mapToItem(root, 0, 0)
        copiedToast.x = Math.max(8 * root.u, t.x)
        copiedToast.y = t.y - copiedToast.height - 8 * root.u
        copiedToast.visible = true
        copiedHide.restart()
    }
    function copyBoxText(): void {
        Keyboard.commit()
        const text = boxText()
        if (text === "") return
        _copyRequest = LocalClipboard.newRequestId()
        if (!LocalClipboard.writeText(_copyRequest, text)) showCopied(false)
        LabShare.refresh()
        // Placed when opened: a binding on mapToItem() is evaluated once, before
        // the layout settles, and could leave the menu off screen.
        const p = copyButton.mapToItem(root, 0, 0)
        copyMenu.x = Math.max(8 * root.u, p.x)
        copyMenu.bottomY = p.y - copiedToast.height - 16 * root.u
        copyMenu.open()
    }
    // "19 Dec '26 11:24"
    function shortDate(secs: real): string {
        if (secs <= 0) return ""
        const d = new Date(secs * 1000)
        return Qt.formatDateTime(d, "d MMM") + " \u2019" + Qt.formatDateTime(d, "yy hh:mm")
    }

    function shareSubject(): string {
        return (shotData && shotData.profileName ? shotData.profileName + " – " : "")
               + shortDate(Number(shotData && shotData.timestamp ? shotData.timestamp : 0))
    }

    // CI only: the screenshot run drives the home screen through these steps.
    // CI test run only: text for the notes box when the simulated shot has none.
    property string _testBoxText: ""
    property var _testDial: null       // the dial-in boxes' content, whatever the simulated shots say
    function copyButtonScenePos(): var {
        const p = copyButton.mapToItem(null, copyButton.width / 2, copyButton.height / 2)
        return [p.x, p.y]
    }
    function labTest(step: var): void {
        if (step === "lockNewest" && shotIds.length > 0) LabPrefs.lockedShotId = shotIds[0]
        else if (step === "lockOlder" && shotIds.length > 1) LabPrefs.lockedShotId = shotIds[1]
        else if (step === "slow") LabSession.slowMotion = 8
        else if (step === "unlock") LabPrefs.lockedShotId = 0
        else if (step === "openRecipes") toggleList("recipes")
        else if (step === "openSteamNext") { _steamNext = true; openSteamNext() }
        else if (step === "plainShots") LabPrefs.steamAfterPlainShots = true
        else if (step === "dueGrind" && shotIds.length > 0) {
            _dueGrind = "19"
            _askShotId = Number(shotData.id || 0)
        }
        else if (step === "answerNo") { dialPanel.candidate = String(shotData.grinderSetting || "20"); dialPanel.choosing = true }
        else if (step === "answerYes") { _testDial = null; answerGrind("19") }
        else if (step === "dialBoxes")
            _testDial = { trail: [{ setting: "17", call: "tooFine" }, { setting: "20", call: "tooCoarse" },
                                  { setting: "19", call: "tooFine", hold: "smallDifference" }] }
        else if (step === "dialDone")
            _testDial = { dialledIn: true, dialledInAfter: 4,
                          trail: [{ setting: "20", call: "tooCoarse", hold: "smallDifference" },
                                  { setting: "19", call: "good", onReference: true }, { setting: "19", call: "good", onReference: true }] }
        else if (step === "goHome") AppShell.idleFromScreensaverRequested()
        else if (step === "steamSettings") AppShell.steamRequested()
        else if (step === "milkShot") _testMilkShot = true
        else if (step === "openProfiles") toggleList("profiles")
        else if (step === "closeList" && openList !== "") toggleList(openList)
        else if (step === "browseProfile") {
            toggleList("profiles")
            const row = listItems("profiles")
            const own = row.find(p => p.label === String(shotData.profileName || "")) || row[0]
            if (own) browseChip("profiles", own)
        }
        else if (step === "endBrowse") endBrowse()
        else if (step === "openHistory") AppShell.shotHistoryRequested({})
        else if (step === "equipmentSettings") AppShell.settingsRequested("calibration")
        else if (step === "aboutSettings") AppShell.settingsRequested("about")
        else if (step === "newRecipe") AppShell.recipeWizardRequested("create", {})
        else if (step === "compareTwo" && shotIds.length > 1) {
            ComparisonService.setShots([Number(shotIds[1]), Number(shotIds[0])])
            AppShell.shotComparisonRequested()
        }
        else if (step === "logBrowse")
            WebDebugLogger.info("App", "LabTest", "browsing=" + browsing + " empty=" + browseEmpty + " shots=" + shotIds.length
                                + " selected=" + (listItems("profiles").find(p => p.selected) || { label: "none" }).label)
        else if (step === "testNotes") _testBoxText = "Test note for the share menu"
        else if (step === "closeCopy") { copyMenu.close(); _testBoxText = "" }
        else if (step === "nextGrind") {
            LabPrefs.planGrind(geniusRequest.planKey, geniusRequest.packageId, "you", { setting: "20" })
            LabPrefs.planGrind(geniusRequest.planKey, geniusRequest.packageId, "claude", { setting: "20.5",
                shotTs: 1798000000, reason: "The puck choked early, so one step coarser should open it up." })
            geniusDialog.openFor(Number(BagService.activeBagId),
                                 String(ProfileService.currentProfileSummary.title || ""))
        }
        else if (step === "closeNextGrind") {
            geniusDialog.close()
            LabPrefs.dropPlannedGrind(geniusRequest.planKey)
        }
        else if (step === "whatIf") {
            geniusDialog.openFor(Number(BagService.activeBagId),
                                 String(ProfileService.currentProfileSummary.title || ""))
            const other = geniusDialog.profileTitles.find(title => title !== geniusDialog.profileTitle)
            geniusDialog.profileTitle = other || ""
            geniusDialog.bagId = -2
        }
        else if (step === "typeNote") {
            _testBoxText = ""
            _testTouch = true
            startAiQuestion()
            questionField.text = "Typed while the shot on screen changed."
        }
        else if (step === "shotChanges") {
            _shownShotId = -1
            shotData = Object.assign({}, shotData)
        }
        else if (step === "logFocus") {
            WebDebugLogger.info("App", "LabTest", "box open=" + aiTyping + " field focus=" + questionField.focus
                                + " active=" + questionField.activeFocus + " notes=" + notes)
        }
        else if (step === "tapGraph") {
            const c = graphCard.mapToItem(null, graphCard.width / 2, graphCard.height / 2)
            openShotOrComparison(Qt.point(c.x, c.y))
        }
    }

    // With a grey master showing, a tap opens both shots in Compare; otherwise the shot.
    function openShotOrComparison(scenePos: point): void {
        if (!shotData || !shotData.id) return
        const master = LabPrefs.lockedShotId
        if (master > 0 && master !== Number(shotData.id) && lockedShot.id) {
            ComparisonService.setShots([master, Number(shotData.id)])
            AppShell.shotComparisonRequested()
        } else {
            // Shot Review shows this copy at once and grows out of the tapped spot,
            // over a picture of this screen (so nothing goes black behind it).
            LabSession.cachedShot = shotData
            AppShell.shotDetailRequested(shotData.id, shotIds)
        }
    }

    function widgetFor(type: string): var {
        const cfg = LayoutService.layoutConfiguration
        const zones = ["statusBar", "topLeft", "topRight", "centerStatus", "centerTop", "centerMiddle",
                       "lowerMidBar", "bottomLeft", "bottomRight"]
        for (const z of zones) {
            for (const item of LayoutService.getZoneItems(z)) {
                if (item.type === type)
                    return Object.assign({}, item, LayoutService.getItemProperties(item.id || ""))
            }
        }
        return { type: type }
    }

    // Starting a shot, steam, flush or water closes the preset row: that step is done.
    Connections {
        target: MachineState
        function onPhaseChanged() {
            // The level wanders while the machine works and as it settles after;
            // only a rise measured from the current reading counts as filling.
            root._waterBaseline = root._lastWaterMl
            if (MachineState.isFlowing) root._steamNext = false
            else root.openSteamNext()
            if (MachineState.phase === MachineState.Phase.Steaming) {
                const preset = SteamService.getSteamPitcherPreset(SteamService.state.selectedSteamPitcher)
                if (preset && preset.disabled !== true && preset.name) LabPrefs.lastSteamPreset = preset.name
            }
            if (MachineState.isFlowing && root.openList !== "") {
                root.openList = ""
                HomePresetActions.withdrawMilkSample("idleRow")
            }
            // The new shot shows as usual, whatever was being browsed.
            if (MachineState.phase === MachineState.Phase.Preinfusion || MachineState.phase === MachineState.Phase.Pouring) {
                if (!root._shotPulled) root.noteDueGrind()
                root._shotPulled = true
                root.endBrowse()
            }
        }
    }

    // The padlocked master shot, kept until the padlock is tapped again.
    property var lockedShot: ({})
    function fetchLockedShot(): void {
        lockedShot = ({})
        if (LabPrefs.lockedShotId > 0) HistoryService.requestShot(LabPrefs.lockedShotId)
    }
    Connections {
        target: LabPrefs
        function onLockedShotIdChanged() { root.fetchLockedShot() }
    }

    // Set when a shot is loaded as the next shot (History, Favorites, or the Load pill).
    property int _loadedShotId: 0
    Connections {
        target: HistoryService
        function onOperationCompleted(requestId, operation, success, result, reason) {
            if (operation !== "loadShotWithMetadata" || !success) return
            // A shot loaded from History may not be one of those being browsed.
            const id = Number(result.shotId || 0)
            if (root.browsing && !root.shotIds.includes(id)) root.endBrowse()
            root._startAtNewest = false
            root._loadedShotId = id
            root.refreshShots()
        }
    }

    function refreshShots(): void {
        if (liveMode) return
        _pageRequestId = HistoryService.requestPage(browsing ? browseFilter : {}, 0, 50)
    }
    // Double tap on a recipe, profile or bean chip selects it and the graph steps through
    // the shots made with it, until the ×, a new shot or a single tap on another chip.
    property var browseFilter: ({})
    property string browseList: ""
    readonly property bool browsing: browseList !== ""
    property bool browseEmpty: false
    property bool _startAtNewest: false
    function browseChip(list: string, item: var): void {
        if (list === "recipes") browseFilter = { recipeId: Number(item.key) }
        else if (list === "profiles") browseFilter = { profileName: item.label }
        else if (list === "beans") browseFilter = { bagId: Number(item.key) }
        else return
        browseList = list
        browseEmpty = false
        _startAtNewest = true
        refreshShots()
        // Not when already selected: that tap can start the machine.
        if (!item.selected) pickListItem(item.key)
    }
    function tapChip(item: var): void {
        const choosesCoffee = openList === "recipes" || openList === "profiles" || openList === "beans"
        if (choosesCoffee && !item.selected) endBrowse()
        pickListItem(item.key)
    }
    function endBrowse(): void {
        if (!browsing) return
        browseList = ""
        browseFilter = ({})
        browseEmpty = false
        _loadedShotId = 0
        _startAtNewest = true
        refreshShots()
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
        // Steam/water/flush put the machine plan in that mode, as the classic rows do;
        // steam also listens for the milk jug on the scale to work out the time.
        const mode = openList === "" ? "espresso" : openList
        if (PreparationService.state.available) {
            if (PreparationService.state.isPreparationMode(mode)) PreparationService.state.selectMode(mode)
            else if (openList === "profiles" || openList === "beans" || openList === "recipes" || openList === "")
                HomePresetActions.selectPreparationMode("espresso")
        }
        if (openList === "steam") HomePresetActions.offerMilkSample("idleRow")
        else HomePresetActions.withdrawMilkSample("idleRow")
    }
    // After a shot made with a milk recipe the steam presets open by themselves, now or when
    // the user is back from Shot Review, listening for the jug. Steam never starts by itself.
    // It waits for Ready: the scale is not offered to the milk while the shot is Ending.
    property bool _shotPulled: false
    property bool _steamNext: false
    property bool _testMilkShot: false  // labTest: the next shot counts as a milk recipe's
    property real _lastSavedShot: 0
    readonly property real _savedShot: Number(HistoryService.lastSavedShotId)
    on_SavedShotChanged: {
        const added = _savedShot > _lastSavedShot
        _lastSavedShot = _savedShot
        if (liveMode || !added || !_shotPulled) return
        _shotPulled = false
        askAboutGrind(_savedShot)
        const recipe = followingRecipe ? RecipeService.recipes.find(r => r.id === RecipeService.activeRecipeId) : null
        let milk = false
        try { milk = !!(recipe && recipe.steamJson && JSON.parse(recipe.steamJson).hasMilk) } catch (e) { return }
        // Without a recipe the user's own choice decides (Steam settings); tea and cleaning never.
        const plain = !recipe && LabPrefs.steamAfterPlainShots
                      && ["", "espresso"].includes(String(ProfileService.currentProfileSummary.beverageType || ""))
        _steamNext = milk || plain || _testMilkShot
        openSteamNext()
    }
    // Whether the page holding this one is the settled current page: leaving it, and the slide
    // back to it, withdraw the milk offer.
    property bool pageActive: true
    onPageActiveChanged: {
        if (!pageActive) return
        if (openList === "steam" && canWeighMilk()) HomePresetActions.offerMilkSample("idleRow")
        else openSteamNext()
    }
    // The phases in which the host accepts a milk offer (MachineState::isOperating, which the
    // browser client does not have).
    function canWeighMilk(): bool {
        const phase = MachineState.phase
        return phase === MachineState.Phase.Idle || phase === MachineState.Phase.Heating
            || phase === MachineState.Phase.Ready || phase === MachineState.Phase.Refill
    }
    function openSteamNext(): void {
        if (!_steamNext || !pageActive || !canWeighMilk()) return
        _steamNext = false
        if (openList !== "steam" && listItems("steam").length > 0) toggleList("steam")
        selectLastSteamPreset()
        cupStillOn = _milkLoad
    }
    // A recipe without milk leaves Heater off selected; the steam row opens with the preset
    // last steamed with instead.
    function selectLastSteamPreset(): void {
        const selected = SteamService.getSteamPitcherPreset(SteamService.state.selectedSteamPitcher)
        if (openList !== "steam" || (selected && selected.disabled !== true && selected.name)) return
        const presets = Array.from(SteamService.state.steamPitcherPresets || [])
        const usable = p => p && p.disabled !== true && !!p.name
        let index = presets.findIndex(p => usable(p) && p.name === LabPrefs.lastSteamPreset)
        if (index < 0) index = presets.findIndex(usable)
        if (index < 0) return
        HomePresetActions.selectSteamPitcher(index)
        HomePresetActions.offerMilkSample("idleRow")
    }
    // ---- "Did you grind at 19?" ----
    // Asked once after a shot for which NEXT GRIND was not the grind recorded.
    property string _dueGrind: ""
    property int _askShotId: 0
    readonly property string askGrind: _askShotId > 0 && Number(shotData.id || 0) === _askShotId
                                       && String(shotData.grinderSetting || "") !== _dueGrind ? _dueGrind : ""
    function noteDueGrind(): void {
        const due = String(geniusRequest.suggestion.setting || "")
        _askShotId = 0
        _dueGrind = due !== String(RecipeContext.preferences.dyeGrinderSetting || "") ? due : ""
    }
    function askAboutGrind(shotId: int): void {
        if (_dueGrind !== "") _askShotId = shotId
    }
    function answerGrind(setting: string): void {
        const id = _askShotId
        _askShotId = 0
        if (id <= 0 || setting === "" || setting === String(shotData.grinderSetting || "")) return
        HistoryService.requestUpdateShotMetadata(id, { grinderSetting: setting })
        if (Number(shotData.id) === id) shotData = Object.assign({}, shotData, { grinderSetting: setting })
        // The grinder is where it was for that shot.
        if (RecipeContext.ready)
            RecipeContext.setPreference(RecipeContext.newRequestId(), "grindDialIn",
                                        { dyeGrinderSetting: setting }, RecipeContext.revision)
    }
    // The boxes belong to the shot on the graph, like the text above them, whatever is loaded.
    property var dialTrail: ({})
    property string _trailRequestId: ""
    readonly property string _trailKey: liveMode ? "" : Number(shotData.id || 0) + "|" + HistoryService.historyRevision
                                                        + "|" + LabPrefs.referenceShots
    on_TrailKeyChanged: Qt.callLater(requestTrail)
    function requestTrail(): void {
        const id = liveMode ? 0 : Number(shotData.id || 0)
        _trailRequestId = id > 0 && EquipmentService.ready ? EquipmentService.requestGrindTrail(id) : ""
        if (id <= 0) dialTrail = ({})
    }
    Connections {
        target: EquipmentService
        function onGrindTrailReady(trail) {
            if (trail.requestId !== root._trailRequestId) return
            root._trailRequestId = ""
            root.dialTrail = trail
        }
        function onReadyChanged() { root.requestTrail() }
    }
    // The verdict says which way; this adds the number it comes to.
    readonly property string verdictNumber: {
        const s = geniusRequest.suggestion
        const moves = s.source === "tooFine" || s.source === "tooCoarse"
        return moves && Number(s.startShotId || 0) === Number(shotData.id || -1)
            ? " " + TranslationManager.translate("lab.dial.verdictNumber", "Next grind: %1.").arg(s.setting) : ""
    }

    // The coffee cup just filled, until it is lifted: not something to ask "Not Jug?" about.
    property bool cupStillOn: false
    readonly property bool _milkLoad: PreparationService.state.milk.loadPresent
    on_MilkLoadChanged: if (!_milkLoad) cupStillOn = false
    function listItems(list: string): var {
        if (list === "profiles")
            return ProfileService.favoriteProfiles.map(p => ({ label: p.name || p.filename, key: p.filename,
                                                              selected: p.filename === ProfileService.currentProfileSummary.filename }))
        if (list === "beans")
            return BagService.bags.map(b => ({ label: [b.roasterName || "", b.coffeeName || ""].filter(x => x.length > 0).join(" "),
                                               key: b.id, selected: Number(b.id) === Number(BagService.activeBagId) }))
        if (list === "recipes")
            return RecipeService.recipes.map(r => ({ label: r.name || "", key: r.id, selected: r.id === RecipeService.activeRecipeId }))
        if (list === "steam") {
            const sel = SteamService.state.selectedSteamPitcherDisplayIndex
            return SteamLabels.steamRow(SteamService.state.steamPitcherPresets).map((p, i) => ({
                label: SteamLabels.pitcherPillLabel(p, SteamLabels.pitcherName(p) || p.name || "")
                       + (i === sel ? SteamLabels.pitcherPillSuffix(p) : ""),
                key: i, selected: i === sel }))
        }
        if (list === "hotwater")
            return (RecipeContext.preferences.waterVesselPresets || []).map((v, i) => ({ label: v.name || "", key: i,
                                                              selected: i === RecipeContext.preferences.selectedWaterVessel }))
        if (list === "flush")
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
        else if (openList === "steam") {
            if (HomePresetActions.tapSteamRowEntry(Number(key)) === "selected")
                HomePresetActions.offerMilkSample("idleRow")
        }
        else if (openList === "hotwater") HomePresetActions.tapWaterVessel(Number(key))
        else if (openList === "flush") HomePresetActions.tapFlushPreset(Number(key))
    }

    // ---- The box on the left is the shot's own notes ----
    // It shows the shot's notes (the summary when there are none). One tap on the
    // microphone edits them; Ask AI sends what was added; a double tap asks
    // "What did you think of this shot?". Answers are appended to the notes.
    readonly property string notes: shotData && shotData.espressoNotes ? shotData.espressoNotes : ""
    property string aiPendingQuestion: ""
    property string _aiOpenRequest: ""
    property bool aiAsking: false
    property bool aiTyping: false
    property bool _testTouch: false    // CI screenshots: lay the box out as on a tablet
    property int _notesShotId: 0       // the shot the open box is writing about
    property int _aiShotId: 0
    property string _aiNotesBase: ""
    property string _notesAtOpen: ""
    property int _aiCountAtSend: 0
    property string _aiReplyAtSend: ""
    property bool _aiSent: false

    // Shown as plain text: drop code blocks and markdown emphasis.
    function cleanAnswer(text: string): string {
        return text.replace(/```[\s\S]*?```/g, "").replace(/\*\*/g, "").replace(/\n{3,}/g, "\n\n").trim()
    }
    function writeNotes(id: int, text: string): void {
        HistoryService.requestUpdateShotMetadata(id, { espressoNotes: text })
        if (shotData && Number(shotData.id) === id)
            shotData = Object.assign({}, shotData, { espressoNotes: text })
    }
    function closeQuestion(): void {
        if (!aiTyping) return
        Keyboard.commit()
        const text = questionField.text.trim()
        questionField.focus = false
        aiTyping = false
        Keyboard.hide()
        if (_notesShotId > 0 && text !== _notesAtOpen.trim()) writeNotes(_notesShotId, text)
    }
    function askAi(question: string, typed: bool): void {
        if (!ShotReviewActions.aiConfigured) { AppShell.aiSettingsRequested(); return }
        if (!shotData || !shotData.id || question.trim() === "") return
        closeQuestion()
        aiAsking = true
        _aiSent = false
        _aiShotId = Number(shotData.id)
        _aiNotesBase = notes
        aiPendingQuestion = question
        _aiOpenRequest = ConversationSession.request("openShot", {
            shot: { tasteBalance: shotData.tasteBalance || "", tasteBody: shotData.tasteBody || "",
                    enjoyment0to100: shotData.enjoyment0to100 || 0 },
            shotId: shotData.id,
            shotLabel: shotData.dateTime || ""
        })
    }
    // Ask AI from the edit box: the question is whatever was added to the notes.
    function askFromBox(): void {
        Keyboard.commit()
        const text = questionField.text.trim()
        const base = _notesAtOpen.trim()
        const added = base !== "" && text.startsWith(base) ? text.slice(base.length).trim() : text
        askAi(added, true)
    }
    function startAiQuestion(): void {
        const r = summaryBox.mapToItem(root, 0, 0, summaryBox.width, summaryBox.height)
        questionBox.restX = r.x; questionBox.restY = r.y
        questionBox.restWidth = r.width; questionBox.restHeight = r.height
        _notesShotId = Number(shotData && shotData.id ? shotData.id : 0)
        _notesAtOpen = notes
        questionField.text = notes === "" ? "" : notes + "\n"
        aiTyping = true
        questionField.forceActiveFocus()
        questionField.cursorPosition = questionField.text.length
        Keyboard.show()
    }
    Connections {
        target: ConversationSession
        function onCompleted(requestId, operation, success, result, reason) {
            if (operation === "openShot" && requestId === root._aiOpenRequest) {
                root._aiOpenRequest = ""
                if (!success) { root.aiAsking = false; return }
                // Only a reply that arrives after this question counts: the session still
                // holds the previous answer, and taking it was how an old reply got shown.
                root._aiCountAtSend = Number(ConversationSession.state.messageCount || 0)
                root._aiReplyAtSend = ConversationSession.state.lastResponse || ""
                root._aiSent = true
                ConversationSession.request("sendMessage", { text: root.aiPendingQuestion })
            }
        }
        function onStateChanged() {
            const reply = ConversationSession.state.lastResponse || ""
            const asking = ConversationSession.state.busy === true
            if (root._aiWasBusy && !asking && !root.liveMode
                    && String(ConversationSession.state.errorMessage || "") === "")
                root.takeAiGrind(Number(ConversationSession.state.shotId || 0), reply)
            root._aiWasBusy = asking
            if (root.aiAsking && root._aiSent && reply !== "" && !ConversationSession.busy
                    && (Number(ConversationSession.state.messageCount || 0) >= root._aiCountAtSend + 2
                        || reply !== root._aiReplyAtSend)) {
                root._aiSent = false
                root.aiAsking = false
                const base = root._aiShotId === Number(root.shotData.id || 0) ? root.notes : root._aiNotesBase
                const answer = "AI: " + root.cleanAnswer(reply)
                root.writeNotes(root._aiShotId, base.trim() === "" ? answer : base.trim() + "\n\n" + answer)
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

    readonly property string nextGrindNote: {
        const s = geniusRequest.suggestion
        if (!s.setting) return ""
        const plan = geniusRequest.planned
        switch (String(s.source || "")) {
        case "you": return TranslationManager.translate("nextGrind.note.you", "yours")
        case "claude": {
            const was = String(plan.you ? plan.you.setting : geniusRequest.computed.setting || "")
            return was === "" ? TranslationManager.translate("nextGrind.note.claude", "Claude")
                 : was === s.setting ? TranslationManager.translate("nextGrind.note.claudeAgrees", "Claude agrees")
                 : TranslationManager.translate("nextGrind.note.claudeWas", "Claude, was %1").arg(was)
        }
        case "reference": return TranslationManager.translate("nextGrind.note.reference", "reference")
        case "tooFine":
        case "tooCoarse": return GrindSuggestionText.moveText(s, TranslationManager.translate)
        case "match": return s.dialledIn === true ? TranslationManager.translate("nextGrind.note.dialledIn", "dialled in")
                                                 : TranslationManager.translate("nextGrind.note.stay", "stay here")
        case "smallDifference":
        case "firstShot": return TranslationManager.translate("nextGrind.note.stay", "stay here")
        case "earlierBags":
        case "derived": return TranslationManager.translate("nextGrind.note.estimate", "estimate")
        default: return TranslationManager.translate("nextGrind.note.fromDate", "from %1")
            .arg(new Date(Number(s.startTimestamp || 0) * 1000).toLocaleDateString(Qt.locale(), "d MMM"))
        }
    }

    // Newest shot of each bean and profile among the recent ones (LabPrefs.grindKey -> time).
    property var _latestByKey: ({})
    property int _newestShotId: 0
    readonly property bool isLatestShot: Number(shotData.id || 0) === _newestShotId
    // Claude answered about a shot, here or on Shot Review: the grind it recommends
    // becomes NEXT GRIND for that bean and profile, unless a newer shot of the pair exists.
    property bool _aiWasBusy: false
    property string _aiGrind: ""
    property string _aiGrindProfile: ""
    property string _aiGrindReason: ""
    property int _aiGrindShotId: 0
    function takeAiGrind(shotId: int, reply: string): void {
        const block = reply.match(/```json\s*([\s\S]*?)```\s*$/)
        if (!block || shotId <= 0) return
        let next = null
        try { next = JSON.parse(block[1]) } catch (e) { return }
        const setting = String(next && next.grinderSetting ? next.grinderSetting : "").trim()
        // Models sometimes write prose here ("a touch coarser"): only a dial position counts.
        if (!/^\d+(\.\d+)?(\+\d+(\.\d+)?)?$/.test(setting)) return
        _aiGrind = setting
        _aiGrindProfile = String(next.profileTitle || "")
        _aiGrindReason = String(next.reasoning || "")
        _aiGrindShotId = shotId
        HistoryService.requestShot(shotId)
    }
    function applyAiGrind(shot: var): void {
        const profile = _aiGrindProfile !== "" ? _aiGrindProfile : String(shot.profileName || "")
        const own = LabPrefs.grindKey(String(shot.beanBrand || ""), String(shot.beanType || ""),
                                      String(shot.profileName || ""))
        const key = LabPrefs.grindKey(String(shot.beanBrand || ""), String(shot.beanType || ""), profile)
        const newest = Number(_latestByKey[own] || 0)
        const packageId = Number(shot.equipmentId || 0)
        if (Number(shot.timestamp || 0) >= newest && packageId > 0)
            LabPrefs.planGrind(key, packageId, "claude", { setting: _aiGrind, reason: _aiGrindReason,
                                                          shotTs: Number(shot.timestamp || 0) })
        _aiGrindShotId = 0
    }

    // The summary compares with the reference shot, so a new reference re-reads the shot shown.
    readonly property string _references: LabPrefs.referenceShots
    on_ReferencesChanged: if (!liveMode && shotData && shotData.id) {
        _pendingShotId = Number(shotData.id)
        HistoryService.requestShot(_pendingShotId)
    }

    Component.onCompleted: { _lastSavedShot = _savedShot; BagService.requestInventory(); refreshShots(); fetchLockedShot() }

    Connections {
        target: HistoryService
        function onHistoryChanged() { LabPrefs.reload(); root.refreshShots() }
        function onPageReady(requestId, offset, results, totalCount, reason) {
            if (requestId !== root._pageRequestId) return
            root._pageRequestId = ""
            if (root.browsing && results.length === 0) { root.browseEmpty = true; return }
            root.browseEmpty = false
            var ids = []
            const latest = {}
            for (let i = 0; i < results.length; ++i) {
                const id = Number(results[i].id)
                if (id > 0) ids.push(id)
                const key = LabPrefs.grindKey(String(results[i].beanBrand || ""), String(results[i].beanType || ""),
                                              String(results[i].profileName || ""))
                latest[key] = Math.max(Number(latest[key] || 0), Number(results[i].timestamp || 0))
            }
            if (!root.browsing) {
                root._latestByKey = latest
                root._newestShotId = ids.length > 0 ? ids[0] : 0
                LabPrefs.dropUsedPlans(latest)
            }
            // A new shot goes to the front; otherwise stay on the shot being looked at
            // (saving notes refreshes the list), or show the one loaded from History.
            const newShot = ids.length > 0 && ids[0] !== root.shotIds[0] && !root.browsing
            const keepId = root._startAtNewest ? 0
                         : root._loadedShotId > 0 ? root._loadedShotId
                         : (!newShot && root.shotData && root.shotData.id ? Number(root.shotData.id) : 0)
            root._loadedShotId = 0
            root._startAtNewest = false
            root.shotIds = ids
            const keep = keepId > 0 ? ids.indexOf(keepId) : -1
            root.loadShotAt(keep >= 0 ? keep : 0)
        }
        function onShotReady(shotId, shot) {
            if (shotId === root._pendingShotId) {
                root._pendingShotId = 0
                root.shotData = shot
                root.prefetchNeighbours()
            }
            if (shotId === root._aiGrindShotId) root.applyAiGrind(shot)
            if (shotId === LabPrefs.lockedShotId) root.lockedShot = shot
            if (shotId === root._prevShotId) root.prevData = shot
            if (shotId === root._nextShotId) root.nextData = shot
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

    // ---------------- Body: the next shot above, the shot on screen below ----------------
    ColumnLayout {
        id: bodyColumn
        anchors.fill: parent
        anchors.topMargin: Theme.statusBarHeight + 8 * root.u
        anchors.leftMargin: 10 * root.u
        anchors.rightMargin: 10 * root.u
        anchors.bottomMargin: 10 * root.u
        spacing: 6 * root.u

        // ---- The next shot ----
        RowLayout {
            Layout.fillWidth: true
            spacing: 12 * root.u

            ColumnLayout {
                Layout.preferredWidth: root.width * 0.24
                Layout.minimumWidth: root.width * 0.24
                Layout.maximumWidth: root.width * 0.24
                Layout.alignment: Qt.AlignTop
                spacing: 0

                RowLayout {
                    spacing: 10 * root.u
                    Text {
                        text: root.liveMode ? TranslationManager.translate("lab.home.currentShot", "Current Shot")
                                            : TranslationManager.translate("lab.home.nextShot", "Next Shot")
                        color: Theme.textColor
                        font.family: Theme.bodyFont.family
                        font.pixelSize: 28 * root.u
                        font.bold: true
                    }
                    Image {
                        Layout.preferredWidth: 30 * root.u
                        Layout.preferredHeight: 30 * root.u
                        source: root.followingRecipe ? "qrc:/icons/chefhat.svg" : "qrc:/icons/compass.svg"
                        sourceSize.height: 30 * root.u
                        fillMode: Image.PreserveAspectFit
                        Accessible.name: RecipeService.activeRecipeId >= 0
                                         ? TranslationManager.translate("lab.home.fromRecipe", "Following a recipe")
                                         : TranslationManager.translate("lab.home.noRecipe", "Not following a recipe")
                        layer.enabled: true
                        layer.effect: MultiEffect { colorization: 1.0; colorizationColor: Theme.textColor }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10 * root.u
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
                        GrindQuickSelectItem {
                            id: grindPicker
                            // Kept visible (a hidden parent can stop its picker opening), just not drawn.
                            width: 0; height: 0; opacity: 0
                        }
                        AccessibleTapHandler {
                            anchors.fill: parent
                            accessibleName: TranslationManager.translate("lab.home.grind.open", "Grind setting")
                            onAccessibleClicked: grindPicker.openPicker()
                        }
                    }

                }
                ValueLine {
                    label: TranslationManager.translate("lab.home.nextGrind", "NEXT GRIND")
                    value: String(root.geniusRequest.suggestion.setting || "") || "—"
                    id: nextGrindLine
                    note: root.nextGrindNote
                    rightPadding: 20 * root.u
                    // Hints that a tap opens Genius Grind.
                    Image {
                        x: nextGrindLine.contentWidth + 4 * root.u
                        anchors.verticalCenter: parent.verticalCenter
                        width: 15 * root.u; height: 15 * root.u
                        source: Theme.emojiToImage("✨")
                        sourceSize.height: 15 * root.u
                        fillMode: Image.PreserveAspectFit
                        Accessible.ignored: true
                    }
                    // Nothing to do when the grinder is already there.
                    dim: value === String(RecipeContext.preferences.dyeGrinderSetting || "")
                    AccessibleTapHandler {
                        anchors.fill: parent
                        accessibleName: TranslationManager.translate("lab.home.nextGrind", "NEXT GRIND")
                        onAccessibleClicked: geniusDialog.openFor(Number(BagService.activeBagId),
                                                                  String(ProfileService.currentProfileSummary.title || ""))
                    }
                    GeniusGrindDialog { id: geniusDialog }
                }

            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                spacing: 6 * root.u

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12 * root.u
                    // Shot plan; tap to change it in Brew Settings.
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: planColumn.implicitHeight
                        // Steam open: the steam plan (time worked out from the milk) replaces the shot plan.
                        SteamPlanText {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            visible: root.openList === "steam" && !root.milkPromptVisible
                        }
                        Text {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            visible: root.milkPromptVisible
                            wrapMode: Text.Wrap
                            text: TranslationManager.translate("idle.label.placeOrReplacePitcher", "Place (or lift and replace) the milk jug on the scale")
                            color: root.valueColor
                            font.family: Theme.bodyFont.family
                            font.pixelSize: 18 * root.u
                            PromptPulse on opacity { running: root.milkPromptVisible }
                        }
                        LabPlanText {
                            id: planColumn
                            visible: root.openList !== "steam"
                            width: parent.width
                            fontSize: 16 * root.u
                            valueColor: root.valueColor
                            profile: ProfileService.currentProfileSummary.title || ""
                            bean: [RecipeContext.preferences.dyeBeanBrand || "", RecipeContext.preferences.dyeBeanType || ""]
                                  .filter(x => x.length > 0).join(" ")
                            // Shown only while the recipe is still being followed (chef's hat).
                            recipe: {
                                if (!root.followingRecipe) return ""
                                const r = RecipeService.recipes.find(x => x.id === RecipeService.activeRecipeId)
                                return r ? (r.name || "") : ""
                            }
                            grind: RecipeContext.preferences.dyeGrinderSetting || ""
                            rpm: RecipeContext.preferences.dyeGrinderRpm || 0
                            dose: Number(RecipeContext.preferences.dyeBeanWeight || 0)
                            yieldG: Number(ProfileManager.targetWeight || 0)
                            tempC: Number(root.brewTemperature())
                        }
                        AccessibleTapHandler {
                            anchors.fill: parent
                            accessibleName: TranslationManager.translate("lab.plan.edit", "Edit shot plan")
                            onAccessibleClicked: if (!root.liveMode) AppShell.brewSettingsRequested()
                        }
                    }

                }

                RowLayout {
                    id: modeButtons
                    Layout.fillWidth: true
                    spacing: 7 * root.u
                    enabled: !root.liveMode
                    // The middle of a list's button, in the row of choices below.
                    function centreOf(list: string): real {
                        const type = list === "profiles" ? "espresso" : list
                        for (let i = 0; i < children.length; ++i) {
                            const button = children[i] as LabButton
                            if (button && button.widgetType === type)
                                return mapToItem(choiceArea, button.x + button.width / 2, 0).x
                        }
                        return 0
                    }

                    LabButton { icon: "qrc:/icons/espresso.svg"; widgetType: "recipes"; defaultLongPress: "navigate:recipeList"; defaultDoubleTap: "navigate:historyRecipe"; label: TranslationManager.translate("lab.home.recipes", "Recipes"); selected: root.openList === "recipes"; onActivated: root.toggleList("recipes") }
                    LabButton { icon: "qrc:/icons/profile.svg"; widgetType: "espresso"; defaultLongPress: "navigate:profileEditor"; defaultDoubleTap: "navigate:historyProfile"; label: TranslationManager.translate("lab.home.profiles", "Profiles"); selected: root.openList === "profiles"; onActivated: root.toggleList("profiles") }
                    LabButton { icon: "qrc:/icons/coffeebeans.svg"; widgetType: "beans"; defaultLongPress: "navigate:beaninfo"; defaultDoubleTap: "navigate:historyBean"; label: TranslationManager.translate("lab.home.beans", "Beans"); selected: root.openList === "beans"; onActivated: root.toggleList("beans") }
                    LabButton { icon: "qrc:/icons/history.svg"; widgetType: "history"; badge: "⭐"; defaultLongPress: "navigate:autofavorites"; defaultDoubleTap: "navigate:autofavorites"; label: TranslationManager.translate("lab.home.history", "History"); onActivated: AppShell.shotHistoryRequested({}) }
                    LabButton { icon: "qrc:/icons/water.svg"; widgetType: "hotwater"; defaultLongPress: "navigate:hotwater"; label: TranslationManager.translate("lab.home.hotWater", "Hot Water"); selected: root.openList === "hotwater"; onActivated: root.toggleList("hotwater") }
                    LabButton { icon: "qrc:/icons/steam.svg"; widgetType: "steam"; defaultLongPress: "navigate:steam"; label: TranslationManager.translate("lab.home.steam", "Steam"); selected: root.openList === "steam"; onActivated: root.toggleList("steam") }
                    LabButton { icon: "qrc:/icons/flush.svg"; widgetType: "flush"; defaultLongPress: "navigate:flush"; label: TranslationManager.translate("lab.home.flush", "Flush"); selected: root.openList === "flush"; onActivated: root.toggleList("flush") }
                }

            }
        }

        // Choices for the tapped button. They slide down over the top of the graph
        // card instead of resizing it: resizing redrew the graph every frame (the jerk).
        Item {
            id: choiceArea
            Layout.fillWidth: true
            readonly property bool open: root.openList !== "" && !root.liveMode
            // Pushes the graph down. The graph itself is not resized frame by frame
            // (that redraw was the jerk): it is frozen and shown stretched until the
            // slide ends, then laid out once.
            Layout.preferredHeight: open ? 48 * root.u : 0
            Behavior on Layout.preferredHeight {
                NumberAnimation {
                    id: choiceAnim
                    duration: 260 * LabSession.slowMotion
                    easing.type: Easing.InOutCubic
                    onRunningChanged: if (!running) graphCard.release()
                }
            }
            clip: true
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 48 * root.u
                color: Theme.backgroundColor
                visible: choiceArea.height > 0
        ListView {
            id: choiceRow
            anchors.fill: parent
            anchors.topMargin: 4 * root.u
            anchors.bottomMargin: 4 * root.u
            clip: true
            orientation: ListView.Horizontal
            spacing: 8 * root.u
            boundsBehavior: Flickable.StopAtBounds
            // Keeps the last list while it fades out.
            property string shownList: ""
            Connections {
                target: root
                function onOpenListChanged() { if (root.openList !== "") choiceRow.shownList = root.openList }
            }
            model: choiceRow.shownList !== "" ? root.listItems(choiceRow.shownList) : []
            // Centred under the button they belong to, as far as the edges allow; a row too
            // long for the screen starts at the left and scrolls.
            cacheBuffer: 4 * Math.max(1, width)  // builds every choice, so contentWidth is not a guess
            transform: Translate {
                x: Math.max(0, Math.min(choiceRow.width - choiceRow.contentWidth,
                                        modeButtons.centreOf(choiceRow.shownList) - choiceRow.contentWidth / 2))
            }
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
                    supportDoubleClick: choiceRow.shownList === "recipes" || choiceRow.shownList === "profiles"
                                        || choiceRow.shownList === "beans"
                    onAccessibleClicked: root.tapChip(choice.modelData)
                    onAccessibleDoubleClicked: if (root.openList === choiceRow.shownList) root.browseChip(root.openList, choice.modelData)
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

            }
        }

        // ---- The shot on screen: its graph, its text and its buttons in one panel ----
        Rectangle {
            id: graphCard
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: Theme.cardBackgroundColor
            radius: 12 * root.u
            border.color: Theme.primaryColor
            border.width: Math.max(1, root.u)
            // Push-down without a jump. The graph is never redrawn mid-slide: it is
            // drawn at one fixed size and only stretched to the card's height. At
            // the start, a picture of the old graph is taken and the real graph is
            // redrawn once at its FINAL size underneath; while both slide, the
            // picture dissolves into it, so the slide ends on the real graph with
            // nothing left to swap.
            property real contentHeight: 0     // 0 = follow the card
            Connections {
                target: choiceArea
                function onOpenChanged() {
                    const startH = graphCard.height
                    const finalH = startH + (choiceArea.open ? -48 : 48) * root.u
                    graphCard.contentHeight = startH   // hold still until the picture exists
                    graphSnap.opacity = 1
                    graphCard.grabToImage(result => {
                        graphSnap.source = result.url
                        graphSnap.visible = true
                        graphCard.contentHeight = finalH
                        snapFade.restart()
                    })
                }
            }
            Image {
                id: graphSnap
                z: 5
                anchors.fill: parent
                visible: false
                smooth: true
                cache: false
            }
            NumberAnimation {
                id: snapFade
                target: graphSnap; property: "opacity"; from: 1; to: 0
                duration: 200 * LabSession.slowMotion; easing.type: Easing.InOutQuad
                onFinished: { graphSnap.visible = false; graphSnap.source = "" }
            }
            function release(): void { graphCard.contentHeight = 0 }

            Item {
                id: graphContent
                width: parent.width
                height: graphCard.contentHeight > 0 ? graphCard.contentHeight : parent.height
                transform: Scale { yScale: graphContent.height > 0 ? graphCard.height / graphContent.height : 1 }
            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 6 * root.u
                anchors.rightMargin: 6 * root.u
                anchors.topMargin: 4 * root.u
                anchors.bottomMargin: 4 * root.u
                spacing: 0

                // Which shot this panel is about: everything in it changes on a swipe,
                // nothing outside it does.
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 8 * root.u
                    Layout.rightMargin: 8 * root.u
                    spacing: 14 * root.u
                    Text {
                        color: Theme.textColor
                        font.family: Theme.bodyFont.family
                        font.pixelSize: 17 * root.u
                        font.bold: true
                        text: root.liveMode ? TranslationManager.translate("lab.home.thisShot", "This Shot")
                            : root.isLatestShot ? TranslationManager.translate("lab.home.latestShot", "Latest Shot")
                            : TranslationManager.translate("lab.home.pastShot", "Past Shot")
                    }
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        color: Theme.textColor
                        font.family: Theme.bodyFont.family
                        font.pixelSize: 14 * root.u
                        text: (root.liveMode
                               ? [ProfileService.currentProfileSummary.title || "", planColumn.bean]
                               : [root.shotData.profileName || "",
                                  [root.shotData.beanBrand || "", root.shotData.beanType || ""].filter(x => x.length > 0).join(" "),
                                  root.shotData.grinderSetting
                                      ? TranslationManager.translate("lab.home.groundAt", "ground at %1").arg(root.shotData.grinderSetting) : "",
                                  (root.shotData.enjoyment0to100 || 0) > 0 ? root.shotData.enjoyment0to100 + "%" : "",
                                  root.shortDate(Number(root.shotData.timestamp || 0))])
                              .filter(x => x.length > 0).join("  \u00b7  ")
                    }
                    // "1 of 8 ×": tap it to go back to all shots.
                    Rectangle {
                        id: browsePill
                        visible: root.browsing && !root.liveMode
                        Layout.preferredWidth: browseRow.implicitWidth + 20 * root.u
                        Layout.preferredHeight: 22 * root.u
                        radius: height / 2
                        color: "transparent"
                        border.color: root.valueColor
                        border.width: Math.max(1, root.u)
                        Row {
                            id: browseRow
                            anchors.centerIn: parent
                            spacing: 6 * root.u
                            Text {
                                id: browseCount
                                anchors.verticalCenter: parent.verticalCenter
                                color: root.valueColor
                                font.family: Theme.bodyFont.family
                                font.pixelSize: 15 * root.u
                                font.bold: true
                                Accessible.ignored: true
                                text: root.browseEmpty
                                      ? TranslationManager.translate("lab.home.browseNoShots", "No shots yet")
                                      : TranslationManager.translate("lab.home.browseShotCount", "%1 of %2")
                                            .arg(root.currentIndex + 1).arg(root.shotIds.length)
                            }
                            Image {
                                anchors.verticalCenter: parent.verticalCenter
                                source: "qrc:/icons/cross.svg"
                                sourceSize.height: 12 * root.u
                                height: 12 * root.u; width: 12 * root.u
                                Accessible.ignored: true
                                layer.enabled: true
                                layer.effect: MultiEffect { colorization: 1.0; colorizationColor: root.valueColor }
                            }
                        }
                        AccessibleTapHandler {
                            anchors.fill: parent
                            anchors.margins: -10 * root.u
                            accessibleName: browseCount.text + ". "
                                + TranslationManager.translate("lab.home.browseAll", "Go back to all shots")
                            onAccessibleClicked: root.endBrowse()
                        }
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.topMargin: 4 * root.u
                    Layout.bottomMargin: 4 * root.u
                    Layout.preferredHeight: 1
                    color: Theme.borderColor
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 6 * root.u

                    ColumnLayout {
                        Layout.preferredWidth: root.width * 0.21
                        Layout.minimumWidth: root.width * 0.21
                        Layout.maximumWidth: root.width * 0.21
                        Layout.fillHeight: true
                        spacing: 4 * root.u
                        // Kept in place during a shot, so the graph does not move; its text
                        // would be the previous shot's.
                        opacity: root.liveMode ? 0 : 1
                        enabled: !root.liveMode
                        // Shot summary, with the AI microphone.
                        Rectangle {
                            id: summaryBox
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            color: "transparent"
                            clip: true

                            // Microphone: fixed in the corner, outside the Flickable, so a scroll can
                            // never swallow the second tap of a double tap.
                            Image {
                                z: 2
                                x: 8 * root.u; y: 8 * root.u
                                width: 26 * root.u; height: 26 * root.u
                                source: Theme.emojiToImage("🎙️")
                                sourceSize.height: 26 * root.u
                                fillMode: Image.PreserveAspectFit
                                layer.enabled: true
                                layer.effect: MultiEffect { colorization: 1.0; colorizationColor: Theme.textColor }
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -8 * root.u
                                    onClicked: {
                                        if (micSingle.running) {
                                            micSingle.stop()
                                            root.askAi(TranslationManager.translate("lab.ai.whatDidYouThink", "What did you think of this shot?"), false)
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
                                Accessible.onPressAction: root.askAi(TranslationManager.translate("lab.ai.whatDidYouThink", "What did you think of this shot?"), false)
                            }

                            Flickable {
                                anchors.fill: parent
                                anchors.margins: 8 * root.u
                                contentHeight: summaryColumn.implicitHeight
                                clip: true

                                Column {
                                    id: summaryColumn
                                    width: parent.width
                                    spacing: 6 * root.u

                                    // Room for the microphone, which sits outside the scrolling area.
                                    Item { width: 1; height: 26 * root.u }
                                    Text {
                                        width: summaryColumn.width
                                        visible: root.aiAsking || root.notes !== ""
                                        wrapMode: Text.Wrap
                                        text: (root.notes !== "" ? root.notes + (root.aiAsking ? "\n\n" : "") : "")
                                              + (root.aiAsking ? TranslationManager.translate("lab.ai.waiting", "Asking the AI — one moment…") : "")
                                        font.family: Theme.bodyFont.family
                                        font.pixelSize: 14 * root.u
                                        color: Theme.textColor
                                    }
                                    Repeater {
                                        model: root.aiAsking || root.notes !== "" ? []
                                               : root.shotData && root.shotData.summaryLines ? root.shotData.summaryLines : []
                                        delegate: Text {
                                            required property var modelData
                                            width: summaryColumn.width
                                            wrapMode: Text.Wrap
                                            text: (modelData.text || "") + (modelData.type === "verdict" ? root.verdictNumber : "")
                                            font.family: Theme.bodyFont.family
                                            font.pixelSize: (modelData.type === "verdict" ? 15 : 13) * root.u
                                            color: modelData.type === "verdict" ? Theme.textColor : Theme.textSecondaryColor
                                        }
                                    }
                                }
                            }

                        }

                        // Always there: a long text scrolls above it.
                        DialInPanel {
                            id: dialPanel
                            Layout.fillWidth: true
                            Layout.leftMargin: 8 * root.u
                            Layout.rightMargin: 4 * root.u
                            u: root.u
                            valueColor: root.valueColor
                            trail: root._testDial || root.dialTrail
                            suggestion: root.geniusRequest.suggestion
                            latest: root.isLatestShot
                            hasBean: !!(root.shotData.beanBrand || root.shotData.beanType)
                            askSetting: root.askGrind
                            recordedSetting: String(root.shotData.grinderSetting || "")
                            visible: hasContent
                            onAnswered: (setting) => root.answerGrind(setting)
                        }

                        RowLayout {
                            id: controlsRow
                            Layout.fillWidth: true
                            spacing: 0
                            LabAppControls { size: 30 * root.u }
                            Item { Layout.fillWidth: true }
                            // Copy the box's text; then offer to keep it in the shot notes or email it.
                            Item {
                                id: copyButton
                                Layout.preferredWidth: 40 * root.u
                                Layout.preferredHeight: 38 * root.u
                                Image {
                                    id: copyRow
                                    anchors.centerIn: parent
                                    source: "qrc:/icons/save.svg"
                                    sourceSize.height: 30 * root.u
                                    height: 30 * root.u; width: 30 * root.u
                                    fillMode: Image.PreserveAspectFit
                                    layer.enabled: true
                                    layer.effect: MultiEffect { colorization: 1.0; colorizationColor: Theme.textColor }
                                }
                                AccessibleTapHandler {
                                    anchors.fill: parent
                                    accessibleName: TranslationManager.translate("lab.copy.accessible", "Copy, save or share this text")
                                    onAccessibleClicked: root.copyBoxText()
                                }
                            }
                        }
                    }
                    Rectangle {
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                        color: Theme.borderColor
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

                            readonly property real gap: 1.5 * width
                            readonly property bool moving: drag.active || slideAnim.running
                            function finishDrag(dx: real): void {
                                const towardNext = dx < 0
                                const target = towardNext ? root.nextData : root.prevData
                                const canGo = target && target.id
                                slideAnim.to = Math.abs(dx) > width / 5 && canGo ? (towardNext ? -gap : gap) : 0
                                slideAnim.from = slide.x
                                slideAnim.start()
                            }

                            // Older shot on the right, newer on the left. All three stay rendered;
                            // while moving they are drawn from a cached texture.
                            ShotGraphFor {
                                width: swipeArea.width; height: swipeArea.height
                                x: slide.x - swipeArea.gap
                                visible: !!root.prevData.id
                                layer.enabled: swipeArea.moving
                                shot: root.prevData
                            }
                            ShotGraphFor {
                                width: swipeArea.width; height: swipeArea.height
                                x: slide.x + swipeArea.gap
                                visible: !!root.nextData.id
                                layer.enabled: swipeArea.moving
                                shot: root.nextData
                            }
                            Item {
                                id: slide
                                width: swipeArea.width
                                height: swipeArea.height
                                layer.enabled: swipeArea.moving

                                ShotGraphFor {
                                    id: homeGraph
                                    anchors.fill: parent
                                    visible: root.hasCurves
                                    shot: root.shotData
                                    layer.enabled: lockButton.locked
                                    layer.effect: MultiEffect { saturation: -1.0 }
                                }
                                // The locked master shot, grey, under whichever shot is shown.
                                ShotGraphFor {
                                    id: masterGraph
                                    anchors.fill: parent
                                    visible: root.hasCurves && !!root.lockedShot.id && !lockButton.locked
                                    phaseMarkers: []
                                    // Without labels its plot is laid out larger; stretch that
                                    // plot exactly onto the shown graph's plot.
                                    transform: [
                                        Scale {
                                            xScale: masterGraph.plotArea.width > 0 ? homeGraph.plotArea.width / masterGraph.plotArea.width : 1
                                            yScale: masterGraph.plotArea.height > 0 ? homeGraph.plotArea.height / masterGraph.plotArea.height : 1
                                        },
                                        Translate {
                                            x: homeGraph.plotArea.x - masterGraph.plotArea.x
                                               * (masterGraph.plotArea.width > 0 ? homeGraph.plotArea.width / masterGraph.plotArea.width : 1)
                                            y: homeGraph.plotArea.y - masterGraph.plotArea.y
                                               * (masterGraph.plotArea.height > 0 ? homeGraph.plotArea.height / masterGraph.plotArea.height : 1)
                                        }
                                    ]
                                    enabled: false
                                    opacity: 0.45
                                    shot: root.lockedShot
                                    showLabels: false
                                    pressureAxisMax: homeGraph.pressureAxisMax
                                    fixedAxisMax: homeGraph.timeAxisMax
                                    layer.enabled: true
                                    layer.effect: MultiEffect { saturation: -1.0 }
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
                                id: slideAnim
                                target: slide; property: "x"; duration: 380; easing.type: Easing.InOutCubic
                                onFinished: {
                                    if (slide.x === 0) return
                                    const toNext = slide.x < 0
                                    root.currentIndex += toNext ? 1 : -1
                                    root.shotData = toNext ? root.nextData : root.prevData
                                    slide.x = 0
                                    root.prefetchNeighbours()
                                }
                            }

                            // The whole graph is the swipe surface; a tap opens the shot.
                            DragHandler {
                                id: drag
                                target: null
                                xAxis.enabled: true
                                yAxis.enabled: false
                                grabPermissions: PointerHandler.CanTakeOverFromAnything
                                onActiveTranslationChanged: if (active) slide.x = activeTranslation.x
                                onActiveChanged: if (!active) swipeArea.finishDrag(slide.x)
                            }
                            TapHandler {
                                grabPermissions: PointerHandler.CanTakeOverFromAnything
                                onTapped: (eventPoint, button) => root.openShotOrComparison(eventPoint.scenePosition)
                            }
                        }

                        // Padlock in the graph's bottom-left corner: locks this shot as the grey
                        // comparison drawn under the next shot.
                        Rectangle {
                            id: lockButton
                            z: 5
                            // Inside the plot, in its bottom-left corner.
                            x: swipeArea.x + homeGraph.plotArea.x + 3 * root.u
                            y: swipeArea.y + homeGraph.plotArea.y + homeGraph.plotArea.height - height - 3 * root.u
                            width: 30 * root.u; height: 30 * root.u
                            radius: 6 * root.u
                            visible: !root.liveMode && !!root.shotData.id
                            readonly property bool locked: LabPrefs.lockedShotId > 0
                                                           && LabPrefs.lockedShotId === Number(root.shotData.id || 0)
                            color: locked ? Theme.textColor : Theme.cardBackgroundColor
                            border.color: Theme.borderColor
                            border.width: Math.max(1, root.u)
                            Image {
                                anchors.centerIn: parent
                                source: lockButton.locked ? "qrc:/icons/lock.svg" : "qrc:/icons/unlock.svg"
                                sourceSize.height: 20 * root.u
                                height: 20 * root.u; width: 20 * root.u
                                layer.enabled: true
                                layer.effect: MultiEffect {
                                    colorization: 1.0
                                    colorizationColor: lockButton.locked ? Theme.backgroundColor : Theme.textColor
                                }
                            }
                            AccessibleTapHandler {
                                anchors.fill: parent
                                anchors.margins: -16 * root.u
                                accessibleName: lockButton.locked
                                    ? TranslationManager.translate("lab.home.unlock", "Stop comparing with this shot")
                                    : TranslationManager.translate("lab.home.lock", "Compare the next shot with this one")
                                onAccessibleClicked: LabPrefs.lockedShotId = lockButton.locked ? 0 : Number(root.shotData.id)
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
                            // Makes the shot on screen the next shot.
                            GraphChip {
                                id: loadChip
                                anchors.verticalCenter: parent.verticalCenter
                                // Centred under the padlock (chipRow starts at the graph's left edge).
                                x: Math.max(0, lockButton.x + lockButton.width / 2 - width / 2)
                                visible: !!root.shotData.id
                                checkable: false
                                active: true
                                label: TranslationManager.translate("lab.home.load", "Load")
                                // Loading a shot makes it the grey comparison straight away.
                                onToggled: {
                                    LabPrefs.lockedShotId = Number(root.shotData.id || 0)
                                    HistoryService.loadShotWithMetadata(root.shotData.id)
                                }
                            }
                            GraphChipRow {
                                anchors.centerIn: parent
                                spacing: 10 * root.u
                                visible: root.hasCurves
                                fullLabels: true
                                alwaysShowAll: true
                                basicOnly: true
                                curveSource: LabPrefs
                                portalAvailable: (root.shotData.portalSamples || []).length > 0
                            }
                        }
                    }

                }
                }
                }
            }
    }

    // Typing a question: a tap anywhere else closes the box.
    MouseArea {
        anchors.fill: parent
        z: 70
        visible: root.aiTyping
        onClicked: (mouse) => {
            root.closeQuestion()
            // The copy button sits under this catcher; let a tap on it count.
            const p = copyButton.mapFromItem(root, mouse.x, mouse.y)
            if (copyButton.contains(p)) root.copyBoxText()
        }
    }
    // Covers the summary box while typing (placed over it when opened).
    Rectangle {
        id: questionBox
        z: 71
        visible: root.aiTyping
        // Where the summary text is, in this item's coordinates.
        property real restX: 0
        property real restY: 0
        property real restWidth: 0
        property real restHeight: 0
        // On a touch device it is a tall column left of the graph, ending above where any
        // keyboard starts. Fixed, not taken from Keyboard.rectangle: Android's position
        // for it squashed this box to nothing.
        readonly property bool tall: Qt.platform.os === "android" || Qt.platform.os === "ios" || root._testTouch
        x: tall ? 8 * root.u : restX
        y: tall ? Theme.pageTopMargin + 4 * root.u : restY
        width: tall ? restX + restWidth - x : restWidth
        height: tall ? root.height * 0.47 - y : restHeight
        color: Theme.surfaceColor
        border.color: Theme.borderColor
        border.width: Math.max(1, root.u)
        radius: 10 * root.u
        MouseArea { anchors.fill: parent; onClicked: questionField.forceActiveFocus() }
        Flickable {
            id: notesFlick
            anchors.fill: parent
            anchors.margins: 10 * root.u
            anchors.bottomMargin: askRow.height + 16 * root.u
            contentHeight: questionField.implicitHeight
            clip: true
            // Keep the cursor in view while typing.
            function ensureVisible(r: rect): void {
                if (contentY >= r.y) contentY = r.y
                else if (contentY + height <= r.y + r.height) contentY = r.y + r.height - height
            }
            TextEdit {
                id: questionField
                width: notesFlick.width
                // Hidden, it must not hold focus: a popup closing would hand it back
                // and Android would raise the keyboard.
                enabled: root.aiTyping
                onCursorRectangleChanged: notesFlick.ensureVisible(cursorRectangle)
                wrapMode: TextEdit.Wrap
                color: Theme.textColor
                font.family: Theme.bodyFont.family
                font.pixelSize: 16 * root.u
                Accessible.role: Accessible.EditableText
                Accessible.name: TranslationManager.translate("lab.ai.askPlaceholder", "Ask about this shot…")
                Text {
                    visible: questionField.text === "" && !questionField.inputMethodComposing
                    text: TranslationManager.translate("lab.ai.askHint2", "Add a note, or type a question for the AI…")
                    color: Theme.textSecondaryColor
                    font: questionField.font
                    width: parent.width
                    wrapMode: Text.Wrap
                }
            }
        }
        Row {
            id: askRow
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 8 * root.u
            spacing: 8 * root.u
            AccessibleButton {
                text: TranslationManager.translate("lab.ai.done", "Done")
                accessibleName: text
                onClicked: root.closeQuestion()
            }
            AccessibleButton {
                text: TranslationManager.translate("lab.ai.askButton", "Ask AI")
                accessibleName: text
                onClicked: root.askFromBox()
            }
        }
    }

    Rectangle {
        id: copiedToast
        property bool copied: true
        visible: false
        z: 60
        width: copiedText.implicitWidth + 24 * root.u
        height: copiedText.implicitHeight + 12 * root.u
        radius: height / 2
        color: Theme.cardBackgroundColor
        border.color: Theme.borderColor
        Text {
            id: copiedText
            anchors.centerIn: parent
            text: copiedToast.copied ? TranslationManager.translate("lab.copy.copied", "Copied to Clipboard")
                                     : TranslationManager.translate("lab.copy.failed", "Could not copy, please try again")
            color: Theme.textColor
            font.family: Theme.bodyFont.family
            font.pixelSize: 14 * root.u
        }
    }
    Timer { id: copiedHide; interval: 2500; onTriggered: copiedToast.visible = false }

    Popup {
        id: copyMenu
        // Its foot: the menu knows its height only once it has opened, and must not cover
        // the "Copied" note or the button.
        property real bottomY: 0
        y: Math.max(8 * root.u, bottomY - height)
        padding: 6 * root.u
        background: Rectangle { color: Theme.cardBackgroundColor; border.color: Theme.borderColor; radius: 10 * root.u }
        contentItem: Column {
            spacing: 4 * root.u
            Repeater {
                model: [
                    { label: TranslationManager.translate("lab.copy.share", "Share"), act: "share" },
                    { label: TranslationManager.translate("lab.copy.sendTo", "Send to %1").arg(LabShare.lastTargetLabel), act: "last" }
                ]
                delegate: Rectangle {
                    id: menuRow
                    required property var modelData
                    width: Math.max(menuText.implicitWidth + 28 * root.u, 200 * root.u)
                    height: 40 * root.u
                    radius: 8 * root.u
                    color: menuTap.isPressed ? Theme.borderColor : "transparent"
                    Text {
                        id: menuText
                        anchors.verticalCenter: parent.verticalCenter
                        x: 14 * root.u
                        text: menuRow.modelData.label
                        color: Theme.textColor
                        font.family: Theme.bodyFont.family
                        font.pixelSize: 16 * root.u
                    }
                    AccessibleTapHandler {
                        id: menuTap
                        anchors.fill: parent
                        accessibleName: menuRow.modelData.label
                        onAccessibleClicked: {
                            copyMenu.close()
                            if (menuRow.modelData.act === "share") LabShare.share(root.shareSubject(), root.boxText())
                            else LabShare.shareToLast(root.shareSubject(), root.boxText())
                        }
                    }
                }
            }
        }
    }

    // Shown while the tank level is rising; hides a few seconds after it stops.
    readonly property WeightCaptureState milk: PreparationService.state.milk
    readonly property bool milkPromptVisible: openList === "steam" && milk.active && milk.seeded
                                              && milk.rawWeight - milk.virtualZero < 50
    // Shown once the level has risen 100 ml from its lowest point since the machine last changed state (sensor wobble stays
    // below that), kept up while it keeps rising, gone as soon as it stops rising or the screen is touched.
    property bool tankFilling: false
    property int _waterBaseline: -1
    property int _lastWaterMl: -1
    Connections {
        target: DE1Device
        function onWaterLevelChanged() {
            const ml = DE1Device.waterLevelMl
            if (root._waterBaseline < 0 || ml < root._waterBaseline) root._waterBaseline = ml
            if (!root.tankFilling && ml >= root._waterBaseline + 100) root.tankFilling = true
            if (root.tankFilling && ml > root._lastWaterMl) tankFillHide.restart()
            root._lastWaterMl = ml
        }
    }
    Timer {
        id: tankFillHide
        interval: 1500
        onTriggered: { root.tankFilling = false; root._waterBaseline = root._lastWaterMl }
    }

    // Filling the tank: big, half-transparent water volume in the middle.
    Text {
        anchors.centerIn: parent
        z: 50
        visible: root.tankFilling
        text: DE1Device.waterLevelMl + " " + TranslationManager.translate("waterlevel.unit.ml", "ml")
        font.family: Theme.bodyFont.family
        font.pixelSize: 140 * root.u
        font.bold: true
        color: Theme.primaryColor
        opacity: 0.5
    }

    // Any touch anywhere on the home screen, or a change of mode, clears the big readouts.
    function hideBigReadouts(): void {
        if (root.tankFilling) { tankFillHide.stop(); root.tankFilling = false; root._waterBaseline = root._lastWaterMl }
        if (root.scaleBig) { scaleBigHide.stop(); root.scaleBig = false }
    }
    PointHandler {
        onActiveChanged: {
            if (!active) return
            if (root.scaleBig) root._pourHidden = true
            root.hideBigReadouts()
        }
    }
    onOpenListChanged: {
        hideBigReadouts()
    }
    Connections {
        target: MachineState
        function onPhaseChanged() {
            root.hideBigReadouts()
            if (!MachineState.isFlowing) return
            root.milkPour = false
            root._pourTareSeen = false
            root._pourHidden = false
        }
    }

    // After a tare at idle: the scale weight big and half-transparent in the middle, like
    // the tank volume, kept up while the weight changes and gone 6 s after it settles.
    property bool scaleBig: false
    // From the scale being zeroed as steam stops until the cup is lifted, a tare by hand or
    // the next drink. A touch while the number is up hides it for the rest of the pour.
    property bool milkPour: false
    property bool _pourTareSeen: false
    property bool _pourHidden: false
    readonly property bool _milkPourReady: PreparationService.state.milkPourReady
    on_MilkPourReadyChanged: if (_milkPourReady) milkPour = true
    property real _lastWeight: 0
    Connections {
        target: MachineState
        function onScaleWeightChanged() {
            const w = MachineState.scaleWeight
            const tared = Math.abs(w) < 0.3 && Math.abs(root._lastWeight) >= 1
            const idle = !MachineState.isFlowing
            const rise = w - root._lastWeight
            // The app's own zeroing as steam stops, and again when that cup is lifted, stays
            // quiet; milk going in brings the number up. A jump is no pour.
            const steamTare = tared && (MachineState.phase === MachineState.Phase.Steaming
                                        || (root.milkPour && !root._pourTareSeen))
            const quiet = steamTare || (tared && root.milkPour && root._lastWeight <= -10)
            if (steamTare) root._pourTareSeen = true
            else if (tared) root.milkPour = false
            if (idle && root.milkPour && !root._pourHidden && w >= 3 && rise >= 0.1 && rise < 15) {
                root.scaleBig = true
                scaleBigHide.restart()
            } else if (quiet) root.scaleBig = false
            else if (idle && tared) { root.scaleBig = true; scaleBigHide.restart() }
            else if (root.scaleBig && Math.abs(w - root._lastWeight) >= 0.1) scaleBigHide.restart()
            root._lastWeight = w
        }
    }
    Timer {
        id: scaleBigHide
        interval: 6000
        onTriggered: root.scaleBig = false
    }
    Text {
        anchors.centerIn: parent
        z: 50
        visible: root.scaleBig && !root.tankFilling
        text: MachineState.scaleWeight.toFixed(1) + " " + TranslationManager.translate("common.unit.grams", "g")
        font.family: Theme.bodyFont.family
        font.pixelSize: 140 * root.u
        font.bold: true
        color: Theme.weightColor
        opacity: 0.5
    }

    // Where the big status word is drawn: on the shot screen, a layer above the live graph.
    property Item overlayParent: null

    Text {
        id: statusWord
        parent: root.overlayParent ? root.overlayParent : root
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
