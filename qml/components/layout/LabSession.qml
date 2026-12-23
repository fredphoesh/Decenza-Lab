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
    // The Shot Review zoom: its scale (driven from the home screen, so it starts on the
    // tap) and whether the real page has been drawn and can take over.
    property real zoomScale: 1
    property bool reviewReady: false
    // Where Shot Review sits in the window, so its stand-in lines up with it.
    property rect reviewRect: Qt.rect(0, 0, 0, 0)
    // A picture of the last Shot Review page shown (kept in memory, this session only),
    // zoomed up as a stand-in while the real page is built.
    property url standInUrl
    property var standInGrab: null   // keeps the grabbed image alive for its url
    // Where Shot Review sits in the window, so its stand-in lines up with it.
    property rect reviewRect: Qt.rect(0, 0, 0, 0)
    // A picture of the last Shot Review page shown, zoomed up as a stand-in while the
    // real page is built.
    readonly property url standInUrl: StandardPaths.writableLocation(StandardPaths.AppDataLocation) + "/lab-review-standin.png"
}
