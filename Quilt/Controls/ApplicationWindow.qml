// The scrim below is a Component that reads this window's theme by id.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import Quilt.Style

// Qt's ApplicationWindow in Quilt's theme: the canvas colour behind
// everything, the theme's font, and a palette that makes any stock Qt Quick
// controls inside it match.
//
//     ApplicationWindow {
//         frameless: true
//         menuBar: TitleBar { Menu { title: "File"; … } }
//         DockArea { anchors.fill: parent; … }
//     }
//
// `frameless` removes the system's title bar and border; a TitleBar then
// provides the window buttons, moving and resizing, and rounds the window's
// corners where the theme does (Metrics.windowRadius). A theme draws the
// canvas with its `canvas` painter and may lay an `overlay` over the whole
// window, popups included.
//
// Built on T.ApplicationWindow (Qt's template: a window with `header`,
// `footer` and `menuBar` slots). Everything here is look; behaviour is Qt's.
T.ApplicationWindow {
    id: window

    // The theme this control draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    property bool frameless: false

    // Window flags: FramelessWindowHint asks the system for no title bar/border.
    flags: frameless ? Qt.Window | Qt.FramelessWindowHint : Qt.Window
    // A frameless window is see-through behind its background, so that its
    // corners can be rounded. (Always, not only in a theme that rounds them: a
    // window can't become see-through once it is open.) Set an opaque `color`
    // for square corners.
    color: frameless ? "transparent" : window.theme.palette.canvas

    font.family: window.theme.type.fontFamily
    font.pixelSize: window.theme.type.fontSize

    // A palette is the set of colours Qt's stock controls draw with. Filling it
    // from the theme makes any Qt Quick Controls inside this window match Quilt.
    palette {
        window: window.theme.palette.canvas
        windowText: window.theme.palette.text
        base: window.theme.palette.control
        alternateBase: window.theme.palette.controlHover
        text: window.theme.palette.text
        button: window.theme.palette.control
        buttonText: window.theme.palette.text
        brightText: window.theme.palette.text
        light: window.theme.palette.controlFill
        midlight: window.theme.palette.controlHover
        mid: window.theme.palette.border
        dark: window.theme.palette.canvas
        shadow: window.theme.palette.canvas
        highlight: window._settledAccent
        highlightedText: window.theme.palette.accentInk
        link: window._settledAccent
        placeholderText: window.theme.palette.textTertiary
        toolTipBase: window.theme.palette.raised
        toolTipText: window.theme.palette.text
    }

    // The accent in that palette. Qt hands each change of a window's palette on to
    // every item in the window, so an accent that keeps changing (one the user is
    // dragging, or that fades) gets there once it has settled. Quilt's own
    // controls read the theme and follow at once.
    property color _settledAccent
    readonly property color _accent: window.theme.palette.accent
    on_AccentChanged: settle.restart()
    onThemeChanged: window._settledAccent = window.theme.palette.accent
    Timer { id: settle; interval: 250; onTriggered: window._settledAccent = window._accent }

    // The background: the theme's canvas (Part.Canvas), over its plain colour
    // for a theme that leaves the part unstyled.
    background: Rectangle {
        color: window.theme.palette.canvas
        Part {
            anchors.fill: parent
            kind: Part.Canvas
            theme: window.theme
        }
    }

    // Behind a modal popup the window is dimmed with the theme's scrim;
    // behind others, nothing. Popups take this from the window's overlay item
    // (T.Overlay.overlay) unless they set their own T.Overlay.modal; the
    // window's own T.Overlay.modal is never read.
    Component.onCompleted: {
        window._settledAccent = window._accent;
        T.Overlay.overlay.modal = scrim;
    }
    Component { id: scrim; Rectangle { color: window.theme.palette.scrim } }

    // A theme's overlay painter, if any (see Quilt/Style/WindowOverlay.qml).
    WindowOverlay { }
}
