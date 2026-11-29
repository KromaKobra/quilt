import QtQuick
// A JavaScript file imported under a name; its functions are called as Paint.xxx().
import "Paint.js" as Paint

// A surface something sits on: the window's canvas, a docked panel, a popup,
// a tooltip, the title bar, or the overlay over everything. `slot` says
// which, and so which painter of the theme's `skins` redraws it:
//
//     Surface { slot: "popup"; fill: Theme.raised; edge: Theme.border; radius: Theme.radius }
//
// Without a painter it is a plain rectangle in `fill` and `edge`. A panel
// draws its tab strip as `header`, a strip of `headerFill` along the top.
// Provisional: the properties may change in the next release.
//
// This is a *host* (see Paint.js): it draws Quilt's look itself, and a theme
// can replace that drawing with a painter.
// `Rectangle { ... }` as the outermost object means: a Surface IS a Rectangle,
// with every Rectangle property (color, border, radius, ...) plus the ones below.
Rectangle {
    // `id` names this object so code below (and inside children) can refer to it.
    id: surface

    property string slot: "panel"       // canvas | panel | popup | toolTip | bar | overlay
    property color fill: "transparent"  // the background colour Quilt draws
    property color edge: "transparent"  // the outline colour Quilt draws
    property real edgeWidth: 1          // the outline's width in pixels
    property real header: 0             // height of the tab strip, for a panel
    property color headerFill: fill
    property bool active: false         // a panel that holds the focus; an active window's bar

    // Which painter the current theme supplies for this slot (null: none). This is
    // a binding written as a block of JavaScript: whatever the block returns
    // becomes the value, and it re-runs whenever Theme.skins or `slot` changes.
    readonly property Component painter: {
        const s = Theme.skins;
        switch (slot) {
        case "canvas": return s.canvas;
        case "panel": return s.panel;
        case "popup": return s.popup;
        case "toolTip": return s.toolTip ?? s.popup;
        case "bar": return s.bar;
        case "overlay": return s.overlay;
        default: return null;
        }
    }
    // True when a theme painter draws this surface instead of Quilt.
    readonly property bool skinned: painter !== null

    // When skinned, Quilt's own rectangle draws nothing (transparent, no border)
    // and the painter, created as a child, does all the drawing.
    color: skinned ? "transparent" : fill
    border.color: edge
    border.width: skinned ? 0 : edgeWidth

    // The painter item, once Paint.apply has created it (internal).
    property Item _painted: null
    // When the theme changes, swap the painter; on creation, make the first one.
    onPainterChanged: Paint.apply(surface, painter)
    Component.onCompleted: if (painter) Paint.apply(surface, painter)
}
