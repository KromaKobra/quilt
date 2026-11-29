import QtQuick
import Quilt.Style

// A checkbox's box and its tick (or dash, when `mixed`). The theme draws the
// box (Part.CheckBox, checked when ticked) and colours the tick (CheckMark's
// ink).
Part {
    id: box

    property bool on: false             // ticked, or mixed
    property bool mixed: false          // a dash instead of a tick
    property bool readOnly: false       // can't be changed: drawn faded

    kind: Part.CheckBox
    checked: on
    focusRing: true
    ringOffset: 1.5
    opacity: readOnly ? 0.6 : 1
    implicitWidth: theme ? theme.metrics.checkSize : 14
    implicitHeight: implicitWidth

    // Resolves the tick's colour; draws nothing itself.
    Part {
        id: mark
        kind: Part.CheckMark
        theme: box.theme
        showFace: false
        checked: box.checked
        driven: box.driven
        hovered: box.hovered
        pressed: box.pressed
    }
    Icon {
        anchors.centerIn: parent
        visible: box.on
        theme: box.theme
        name: box.mixed ? "dash" : "check"
        size: Math.round(box.width * 0.72)
        strokeWidth: 1.8
        color: mark.ink
    }
}
