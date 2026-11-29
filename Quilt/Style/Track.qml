import QtQuick
import "Paint.js" as Paint

// The groove of a slider or progress bar, filled from its start up to
// `position`. `inset` keeps the fill's end under the centre of a thumb that
// can't leave the groove. With `indeterminate` a short run of fill sweeps
// along it instead. A theme redraws it with `skins.track`. Provisional.
//
// Used by Slider and ProgressBar. This is a *host* (see Paint.js): a theme
// can redraw it.
Rectangle {
    id: track

    property bool horizontal: true
    property real position: 0           // 0..1
    property real inset: 0              // where position 0 and 1 fall, in from each end
    property bool indeterminate: false
    property bool animated: false       // the fill eases to a new position (a progress bar)
    property bool mixed: false          // no fill: the selection holds different values
    property bool driven: false
    property bool hovered: false
    property bool pressed: false

    // The track's long side, in pixels.
    readonly property real length: horizontal ? width : height
    // Pixels of fill from the start. Override it to round.
    property real fillLength: inset + position * (length - 2 * inset)
    // For a progress bar, the fill glides to each new value instead of jumping.
    Behavior on fillLength { enabled: track.animated; NumberAnimation { duration: Theme.duration; easing.type: Theme.easing } }

    // Colours: the groove, and the filled part.
    readonly property color fill: Theme.controlFill
    readonly property color ink: driven ? Theme.driven : Theme.accent       // the filled part

    readonly property Component painter: Theme.skins.track
    readonly property bool skinned: painter !== null

    radius: Math.min(width, height) / 2
    color: skinned ? "transparent" : fill

    // The painter, created on demand (see Paint.js).
    property Item _painted: null
    onPainterChanged: Paint.apply(track, painter)
    Component.onCompleted: if (painter) Paint.apply(track, painter)

    // The filled part, from the start of the track. A vertical track fills from
    // the bottom up, so the fill sits at the bottom (y = height - fill).
    Rectangle {
        visible: !track.mixed && !track.indeterminate && !track.skinned
        y: track.horizontal ? 0 : track.height - height
        width: track.horizontal ? track.fillLength : track.width
        height: track.horizontal ? track.height : track.fillLength
        radius: track.radius
        color: track.ink
    }

    // Indeterminate mode: a short bar that sweeps along the track forever.
    // `clip: true` hides the parts of it outside the track.
    Item {
        anchors.fill: parent
        clip: true
        visible: track.indeterminate && !track.skinned
        Rectangle {
            id: runner
            width: parent.width * 0.3
            height: parent.height
            radius: height / 2
            color: track.ink
            // On the render thread: it keeps moving while the application is busy.
            // `XAnimator on x` animates the runner's x. An *Animator* (unlike a plain
            // NumberAnimation) runs on Qt's render thread.
            XAnimator on x {
                running: track.indeterminate && track.visible && !track.skinned
                from: -runner.width
                to: track.width
                duration: 1100
                loops: Animation.Infinite
                easing.type: Easing.InOutCubic
            }
        }
    }
}
