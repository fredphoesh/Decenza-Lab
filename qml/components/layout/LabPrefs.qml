pragma Singleton
import QtQuick
import QtCore as QC

// Decenza-Lab: which home screen is shown, kept in one place so every page follows it.
QC.Settings {
    category: "lab"
    property bool newHome: true
}
