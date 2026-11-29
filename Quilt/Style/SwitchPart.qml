import QtQuick
import Quilt.Style

// The track and thumb of a switch. `thumb` is where the thumb is drawn, 0
// (off) to 1 (on); it eases there, except while the switch is held, when it
// follows the pointer. The theme draws the track (Part.SwitchTrack, checked
// when on) and the thumb (Part.SwitchThumb).
Part {
    id: indicator

    property bool on: false             // the value: on or off
    property bool mixed: false          // the thumb waits in the middle
    property real position: 0           // 0..1, where the thumb belongs

    property real thumb: mixed ? 0.5 : position     // read-only: where the thumb is drawn now
    Behavior on thumb {
        enabled: !indicator.pressed && !!indicator.theme
        NumberAnimation { duration: indicator.theme ? indicator.theme.motion.duration : 0; easing.type: indicator.theme ? indicator.theme.motion.easing : Easing.Linear }
    }

    kind: Part.SwitchTrack
    checked: on
    focusRing: true
    ringOffset: 1.5
    implicitWidth: theme ? theme.metrics.switchWidth : 26
    implicitHeight: theme ? theme.metrics.switchHeight : 14

    Part {
        readonly property real pad: Math.max(2, Math.round(indicator.height * 0.14))
        kind: Part.SwitchThumb
        theme: indicator.theme
        checked: indicator.checked
        driven: indicator.driven
        hovered: indicator.hovered
        pressed: indicator.pressed
        width: height
        height: indicator.height - 2 * pad
        x: pad + indicator.thumb * (indicator.width - width - 2 * pad)
        y: pad
    }
}
