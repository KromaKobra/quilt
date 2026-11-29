import QtQuick
import "Paint.js" as Paint

// The box of a checkbox: empty, ticked, or a dash for a mixed selection.
// A theme redraws it with `skins.check`. Provisional.
//
// Used by CheckBox (Quilt/Controls/CheckBox.qml), which sets the states below
// from its own. This is a *host* (see Paint.js): a theme can redraw it.
Rectangle {
    id: box

    property bool on: false             // ticked, or mixed
    property bool mixed: false          // a dash instead of a tick
    property bool driven: false         // the value is computed elsewhere: drawn in Theme.driven instead of the accent
    property bool hovered: false
    property bool pressed: false
    property bool readOnly: false       // can't be changed: drawn faded
    property bool focused: false   // has keyboard focus: shows a focus ring

    // Colours Quilt draws with, also offered to a theme's painter: the box's
    // fill (accent when ticked), its outline, and the tick's colour.
    readonly property color fill: on ? (driven ? Theme.driven : Theme.accent) : pressed ? Theme.controlHover : "transparent"
    readonly property color edge: hovered ? Theme.textSecondary : Theme.textTertiary
    readonly property color ink: Theme.accentInk

    readonly property Component painter: Theme.skins.check
    readonly property bool skinned: painter !== null

    // 14 x 14 px unless the parent sizes it.
    implicitWidth: 14
    implicitHeight: 14
    radius: Theme.innerRadius
    color: skinned ? "transparent" : fill
    // An empty box is an outline; a ticked one is a solid fill with no outline.
    border.width: on || skinned ? 0 : 1.5
    border.pixelAligned: false
    border.color: edge
    opacity: readOnly ? 0.6 : 1

    // The painter and the focus ring, created on demand (see Paint.js).
    property Item _painted: null
    property Item _ring: null
    onPainterChanged: Paint.apply(box, painter)
    onFocusedChanged: Paint.ring(box, () => box.focused, () => box.radius, 1.5)
    Component.onCompleted: {
        if (painter)
            Paint.apply(box, painter);
        if (focused)
            Paint.ring(box, () => box.focused, () => box.radius, 1.5);
    }

    // The tick (or the dash for "mixed"), drawn by Quilt's own look only.
    Icon {
        anchors.centerIn: parent
        visible: box.on && !box.skinned
        name: box.mixed ? "dash" : "check"
        size: 10
        strokeWidth: 1.8
        color: box.ink
    }
}
