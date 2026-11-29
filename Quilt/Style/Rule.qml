import QtQuick
import "Paint.js" as Paint

// A separator: between menu rows, under a section, between columns. Size it
// like a Rectangle; `vertical` tells a painter which way it runs. A theme
// redraws it with `skins.rule`. Provisional.
//
// This is a *host* (see Paint.js): a theme can redraw it.
Rectangle {
    id: rule

    property color ink: Theme.border   // the line's colour
    property bool vertical: height > width   // which way it runs: assumed from its shape unless set

    readonly property Component painter: Theme.skins.rule
    readonly property bool skinned: painter !== null

    color: skinned ? "transparent" : ink

    // The painter, created on demand (see Paint.js).
    property Item _painted: null
    onPainterChanged: Paint.apply(rule, painter)
    Component.onCompleted: if (painter) Paint.apply(rule, painter)
}
