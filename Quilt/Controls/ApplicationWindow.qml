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
// provides the window buttons, moving and resizing. A theme draws the
// canvas with its `canvas` painter and may lay an `overlay` over the whole
// window, popups included.
//
// Built on T.ApplicationWindow (Qt's template: a window with `header`,
// `footer` and `menuBar` slots). Everything here is look; behaviour is Qt's.
T.ApplicationWindow {
    id: window

    property bool frameless: false

    // Window flags: FramelessWindowHint asks the system for no title bar/border.
    flags: frameless ? Qt.Window | Qt.FramelessWindowHint : Qt.Window
    color: Theme.canvas

    font.family: Theme.fontFamily
    font.pixelSize: Theme.fontSize

    // A palette is the set of colours Qt's stock controls draw with. Filling it
    // from the theme makes any Qt Quick Controls inside this window match Quilt.
    palette {
        window: Theme.canvas
        windowText: Theme.text
        base: Theme.control
        alternateBase: Theme.controlHover
        text: Theme.text
        button: Theme.control
        buttonText: Theme.text
        brightText: Theme.text
        light: Theme.controlFill
        midlight: Theme.controlHover
        mid: Theme.border
        dark: Theme.canvas
        shadow: Theme.canvas
        highlight: Theme.accent
        highlightedText: Theme.accentInk
        link: Theme.accent
        placeholderText: Theme.textTertiary
        toolTipBase: Theme.raised
        toolTipText: Theme.text
    }

    // The background: a Surface (Quilt.Style) so a theme can redraw it.
    background: Surface {
        slot: "canvas"
        fill: Theme.canvas
    }

    // Behind a modal popup the window is dimmed; behind others, nothing.
    T.Overlay.modal: Rectangle { color: Theme.alpha(Theme.canvas, 0.6) }
    T.Overlay.modeless: Item { }

    // A theme's overlay painter, if any (see Quilt/Style/WindowOverlay.qml).
    WindowOverlay { }
}
