import QtQuick
import Decenza

// Decenza-Lab: the two-line shot plan, shared by the home screen and Shot Review.
// Line 1: PROFILE, BEAN, RECIPE on one line; never wraps. The recipe always keeps a
// visible share and ends in "…"; the bean gives way before it does.
// Line 2: GRIND, DOSE, YIELD, TEMP.
Column {
    id: plan

    property string profile: ""
    property string bean: ""
    property string recipe: ""
    property string grind: ""
    property int rpm: 0
    property real dose: 0
    property real yieldG: 0
    property real tempC: 0
    property real fontSize: 16
    property color valueColor: Theme.warningColor

    readonly property real gap: fontSize * 1.2

    function part(label: string, value: string): string {
        return "<b>" + Theme.escapeHtml(label) + "</b> - <font color='" + plan.valueColor + "'>"
               + Theme.escapeHtml(value !== "" ? value : "–") + "</font>"
    }

    component Segment: Text {
        textFormat: Text.StyledText
        elide: Text.ElideRight
        maximumLineCount: 1
        color: Theme.textColor
        font.family: Theme.bodyFont.family
    }

    Item {
        id: firstLine
        width: plan.width
        height: profileSeg.implicitHeight
        readonly property bool hasRecipe: plan.recipe !== ""
        readonly property real recipeMin: hasRecipe ? width * 0.22 : 0
        readonly property real gaps: plan.gap * (hasRecipe ? 2 : 1)
        Segment {
            id: profileSeg
            font.pixelSize: plan.fontSize
            width: Math.min(implicitWidth, firstLine.width * 0.4)
            text: plan.part(TranslationManager.translate("lab.plan.profile", "PROFILE"), plan.profile)
        }
        Segment {
            id: beanSeg
            font.pixelSize: plan.fontSize
            x: profileSeg.width + plan.gap
            width: Math.max(0, Math.min(implicitWidth, firstLine.width - profileSeg.width - firstLine.recipeMin - firstLine.gaps))
            text: plan.part(TranslationManager.translate("lab.plan.bean", "BEAN"), plan.bean)
        }
        Segment {
            visible: firstLine.hasRecipe
            font.pixelSize: plan.fontSize
            x: beanSeg.x + beanSeg.width + plan.gap
            width: Math.max(0, firstLine.width - x)
            text: plan.part(TranslationManager.translate("lab.plan.recipe", "RECIPE"), plan.recipe)
        }
    }

    Segment {
        width: plan.width
        font.pixelSize: plan.fontSize
        text: plan.part(TranslationManager.translate("lab.plan.grind", "GRIND"),
                        plan.grind + (plan.rpm > 0 ? " + " + plan.rpm + "rpm" : ""))
              + "&nbsp;&nbsp;&nbsp;&nbsp;"
              + plan.part(TranslationManager.translate("lab.plan.dose", "DOSE"), plan.dose > 0 ? plan.dose.toFixed(1) + "g" : "")
              + "&nbsp;&nbsp;&nbsp;&nbsp;"
              + plan.part(TranslationManager.translate("lab.plan.yield", "YIELD"), plan.yieldG > 0 ? plan.yieldG.toFixed(1) + "g" : "")
              + "&nbsp;&nbsp;&nbsp;&nbsp;"
              + plan.part(TranslationManager.translate("lab.plan.temp", "TEMP"), plan.tempC > 0 ? plan.tempC.toFixed(0) + "°C" : "")
    }
}
