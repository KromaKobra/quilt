import QtQuick
import "Paint.js" as Paint

// The track and thumb of a switch. `thumb` is where the thumb is drawn,
// 0 (off) to 1 (on); it eases there, except while the switch is held, when
// it follows the pointer. A theme redraws it with `skins.toggle`. Provisional.
//
// Used by Switch (Quilt/Controls/Switch.qml). This is a *host* (see
// Paint.js): a theme can redraw it.
Rectangle {
    id: indicator

    property bool on: false             // the value: on or off
    property bool mixed: false          // the thumb waits in the middle
    property bool driven: false         // computed elsewhere: drawn in Theme.driven
    property bool hovered: false
    property bool pressed: false
    property bool focused: false
    property real position: 0           // 0..1, where the thumb belongs

    property real thumb: mixed ? 0.5 : position     // read-only: where the thumb is drawn now
    // `Behavior on thumb` animates every change of `thumb`: instead of jumping,
    // it slides there over Theme.duration ms. While pressed the Behavior is off,
    // so the thumb follows the pointer exactly.
    Behavior on thumb { enabled: !indicator.pressed; NumberAnimation { duration: Theme.duration; easing.type: Theme.easing } }

    // The track's colour: accent (or driven) when on, neutral when off.
    readonly property color fill: on ? (driven ? Theme.driven : Theme.accent)
                                     : hovered ? Theme.mix(Theme.controlFill, Theme.text, 0.1) : Theme.controlFill
    readonly property color ink: on ? Theme.accentInk : Theme.textSecondary     // the thumb

    readonly property Component painter: Theme.skins.toggle
    readonly property bool skinned: painter !== null

    implicitWidth: 26
    implicitHeight: 14
    radius: height / 2
    color: skinned ? "transparent" : fill
    // Fades the track colour when the switch flips (off when a painter draws).
    Behavior on color { enabled: !indicator.skinned; ColorAnimation { duration: Theme.durationFast } }

    // The painter and the focus ring, created on demand (see Paint.js).
    property Item _painted: null
    property Item _ring: null
    onPainterChanged: Paint.apply(indicator, painter)
    onFocusedChanged: Paint.ring(indicator, () => indicator.focused, () => indicator.radius, 1.5)
    Component.onCompleted: {
        if (painter)
            Paint.apply(indicator, painter);
        if (focused)
            Paint.ring(indicator, () => indicator.focused, () => indicator.radius, 1.5);
    }

    // The thumb (Quilt's own look only): a 10 px circle that travels from 2 px in
    // from the left (thumb = 0) to 2 px in from the right (thumb = 1).
    Rectangle {
        readonly property real travel: parent.width - width - 4
        visible: !indicator.skinned
        x: 2 + indicator.thumb * travel
        y: 2
        width: 10
        height: 10
        radius: width / 2
        color: indicator.ink
    }
}
