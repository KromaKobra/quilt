import QtQuick
import "Paint.js" as Paint

// The ring that shows which control has keyboard focus, or that a field's
// value is invalid. It sits `offset` outside its parent:
//
//     FocusRing { shown: control.visualFocus; baseRadius: parent.radius }
//
// A theme redraws it with `skins.focusRing`; the painter reads the ring's
// `invalid`, `radius` and `color`.
//
// Rings are created on demand by Paint.ring() rather than declared in every
// control, so a control that never gets focus never pays for one. This is a
// *host* (see Paint.js): a theme can redraw it.
Rectangle {
    id: ring

    property bool shown: false              // whether the ring is drawn at all
    property bool invalid: false            // drawn in Theme.error
    property real extra: 0                  // further out than the theme puts rings
    property real offset: Theme.focusOffset + extra     // how far outside the parent; negative is inside
    property real baseRadius: 0             // the parent's corner radius

    readonly property Component painter: Theme.skins.focusRing
    readonly property bool skinned: painter !== null

    // Cover the parent, then grow outwards by `offset` on every side (negative
    // margins push the edges out). The radius grows by the same amount so the
    // ring stays parallel to the parent's corners.
    anchors.fill: parent
    anchors.margins: -offset
    radius: baseRadius + offset
    color: "transparent"
    border.width: skinned ? 0 : Theme.focusWidth
    // Let the 1.5 px line sit between pixels rather than rounding it to 1 or 2.
    border.pixelAligned: false
    border.color: invalid ? Theme.error : Theme.focus
    visible: shown

    property Item _painted: null
    // Only create the theme's painter while the ring is actually shown.
    readonly property Component _wanted: shown ? painter : null
    // QML turns the property `_wanted` into the handler name `on_WantedChanged`.
    on_WantedChanged: Paint.apply(ring, _wanted)
    Component.onCompleted: if (_wanted) Paint.apply(ring, _wanted)
}
