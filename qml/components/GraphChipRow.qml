pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Decenza

// The chips under a shot graph: one per curve (the Settings.graph toggles the
// live graph's GraphLegend shows, rarely used ones behind "+N"), then one per
// phase, then an optional extra chip such as the comparison's pour alignment.
// They are the graph's legend as well as its switches.
Flow {
    id: root

    // [{label, color}], one per phase, in the order the shot entered them.
    property var phaseEntries: []
    property var hiddenPhaseLabels: ({})

    property bool showAlign: false
    property bool alignActive: false

    property bool showAllCurves: false
    // A single shot recorded with a PORTAL shows its curves; a comparison never does.
    property bool portalAvailable: false

    PreferenceWrite { id: tracePreferenceWrite; onFailed: message => writeError.show(message) }
    StatusToast {
        id: writeError
        parent: Overlay.overlay
        error: true
    }

    readonly property var curveEntries: {
        let out = []
        for (const e of GraphSeries.entries) {
            if (e.portal && !portalAvailable) continue
            if (e.advanced && (!Settings.graph.advancedMode || root.basicOnly)) continue
            out.push(e)
        }
        return out
    }
    readonly property int hiddenCurveCount: {
        let n = 0
        for (const e of curveEntries)
            if (!(root.curveSource ? root.curveSource.curveOn(e.key) : (RecipeContext.preferences[e.key] ?? false))) n++
        return n
    }

    // Decenza-Lab: show every curve chip with its full name, no "+N" chip.
    property bool fullLabels: false
    // Decenza-Lab: otherwise the curve chips still use their full names whenever the
    // whole row then fits on one line.
    readonly property bool _useFullLabels: fullLabels || _fullLabelsFit
    readonly property bool _fullLabelsFit: {
        const pad = Theme.scaled(18) + Theme.scaled(5) + Theme.scaled(7)
        let total = 0
        for (let i = 0; i < children.length; ++i) {
            const c = children[i]
            if (!c.visible || c.width === 0) continue
            total += (c.curveLabel !== undefined ? labelMetrics.advanceWidth(c.curveLabel) + pad : c.implicitWidth) + spacing
        }
        return total - spacing <= width
    }
    FontMetrics { id: labelMetrics; font: Theme.captionFont }
    property bool alwaysShowAll: false
    // Decenza-Lab: the home screen keeps the basic curves whatever the advanced setting.
    property bool basicOnly: false
    // Decenza-Lab: when set, chips read and toggle this source's own line choice.
    property var curveSource: null
    // Decenza-Lab: one "Shot stages" chip shows or hides every phase label together.
    property bool stagesAsOne: false
    signal allPhasesToggled(bool show)

    signal phaseToggled(string label)
    signal alignToggled()

    spacing: Theme.scaled(6)

    Repeater {
        model: root.curveEntries
        delegate: GraphChip {
            required property var modelData
            visible: active || root.showAllCurves || root.alwaysShowAll
            readonly property string curveLabel: modelData.label
            label: root._useFullLabels ? modelData.label : modelData.shortLabel
            tip: modelData.label + (modelData.tip ? ": " + modelData.tip : "")
            dotColor: modelData.sColor
            active: root.curveSource ? root.curveSource.curveOn(modelData.key)
                                     : (RecipeContext.preferences[modelData.key] ?? false)
            enabled: root.curveSource ? true : tracePreferenceWrite.ready
            onToggled: {
                if (root.curveSource) root.curveSource.setCurve(modelData.key, !active)
                else tracePreferenceWrite.submit(modelData.key, !active)
            }
        }
    }
    GraphChip {
        visible: root.hiddenCurveCount > 0 && !root.alwaysShowAll
        checkable: false
        active: false
        tip: root.showAllCurves ? ComparisonText.txt("tip.fewerCurves") : ComparisonText.txt("tip.moreCurves")
        label: root.showAllCurves ? ComparisonText.txt("ui.fewerCurves") : "+" + root.hiddenCurveCount
        onToggled: root.showAllCurves = !root.showAllCurves
    }

    GraphChip {
        visible: root.stagesAsOne && root.phaseEntries.length > 0
        readonly property bool anyShown: root.phaseEntries.some(e => !root.hiddenPhaseLabels[e.label])
        label: TranslationManager.translate("lab.graph.shotStages", "Shot stages")
        tip: label
        dotColor: Theme.textSecondaryColor
        active: anyShown
        onToggled: root.allPhasesToggled(!anyShown)
    }

    Rectangle {
        visible: root.phaseEntries.length > 0 && !root.stagesAsOne
        width: 1
        height: Theme.scaled(28)
        color: Theme.borderColor
    }

    Repeater {
        model: root.stagesAsOne ? [] : root.phaseEntries
        delegate: GraphChip {
            required property var modelData
            label: modelData.label
            tip: ComparisonText.txt("tip.phase").arg(modelData.label)
            dotColor: modelData.color
            active: !root.hiddenPhaseLabels[modelData.label]
            onToggled: root.phaseToggled(modelData.label)
        }
    }

    GraphChip {
        visible: root.showAlign
        label: ComparisonText.txt("ui.alignPours")
        tip: ComparisonText.txt("tip.alignPours")
        active: root.alignActive
        onToggled: root.alignToggled()
    }
}
