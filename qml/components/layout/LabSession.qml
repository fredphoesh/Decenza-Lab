pragma Singleton
import QtQuick

// Decenza-Lab: hand-offs between pages for this session only (never saved).
QtObject {
    // The shot the home screen already loaded, so Shot Review can show it at once.
    property var cachedShot: null
    // Where the home graph was tapped, in window coordinates (Shot Review zooms out of it).
    property point zoomOrigin: Qt.point(-1, -1)
    // A picture of the home screen, shown behind Shot Review while it grows.
    property url backdrop
    // The CI test run slows the Lab animations so its frame captures can see them.
    property int slowMotion: 1
}
