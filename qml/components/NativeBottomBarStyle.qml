import QtQuick
import Decenza

SharedBottomBarStyle {
    // Decenza-Lab: a slim bar, the thickness of the status bar at the top.
    property bool compact: false
    scaleFactor: Theme.scale
    barHeight: compact ? Theme.statusBarHeight : Theme.bottomBarHeight
    chartMarginSmall: Theme.chartMarginSmall
    spacingLarge: Theme.spacingLarge
    spacingMedium: Theme.spacingMedium
    titleFontSize: compact ? Theme.scaled(16) : Theme.scaled(20)
    backIconSize: Theme.scaled(28)
    backButtonWidth: compact ? Theme.scaled(52) : barHeight
    backIconSource: compact ? "qrc:/icons/back-bold.svg" : "qrc:/icons/back.svg"
    focusRadius: Theme.scaled(4)
    bodyFont: Theme.bodyFont
    defaultBarColor: Theme.bottomBarColor
    iconColor: Theme.iconColor
    glassBarColor: Theme.chromeFill(Theme.surfaceColor)
    borderColor: Theme.borderColor
    focusMargin: Theme.focusMargin
    focusBorderWidth: Theme.focusBorderWidth
    focusColor: Theme.focusColor
    glassChrome: Theme.glassChrome
}
