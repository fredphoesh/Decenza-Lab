pragma Singleton
import QtQuick

// Decenza-Lab: hand-offs between pages for this session only (never saved).
QtObject {
    // The shot the home screen already loaded, so Shot Review can show it at once.
    property var cachedShot: null
    // Where the home graph was tapped, in window coordinates (Shot Review zooms out of it).
    property point zoomOrigin: Qt.point(-1, -1)
}
