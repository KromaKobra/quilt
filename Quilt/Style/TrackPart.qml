import QtQuick
import Quilt.Style

// The groove of a slider or progress bar (`progress`), filled from its start
// up to `position`. `inset` keeps the fill's end under the centre of a thumb
// that can't leave the groove. With `indeterminate` a short run of fill
// sweeps along it instead. The theme draws the groove (Part.SliderTrack or
// Part.ProgressTrack) and the fill (SliderFill, ProgressFill).
Part {
    id: track

    property bool progress: false       // a progress bar's parts rather than a slider's
    property bool horizontal: true
    property real position: 0           // 0..1
    property real inset: 0              // where position 0 and 1 fall, in from each end
    property bool indeterminate: false
    property bool animated: false       // the fill eases to a new position (a progress bar)
    property bool mixed: false          // no fill: the selection holds different values

    // The track's long side, in pixels.
    readonly property real length: horizontal ? width : height
    // Pixels of fill from the start. Override it to round.
    property real fillLength: inset + position * (length - 2 * inset)
    // For a progress bar, the fill glides to each new value instead of jumping.
    Behavior on fillLength {
        enabled: track.animated && !!track.theme
        NumberAnimation { duration: track.theme ? track.theme.motion.duration : 0; easing.type: track.theme ? track.theme.motion.easing : Easing.Linear }
    }

    kind: progress ? Part.ProgressTrack : Part.SliderTrack

    // The filled part, from the start of the track. A vertical track fills from
    // the bottom up, so the fill sits at the bottom (y = height - fill).
    Part {
        kind: track.progress ? Part.ProgressFill : Part.SliderFill
        theme: track.theme
        visible: !track.mixed && !track.indeterminate
        driven: track.driven
        hovered: track.hovered
        pressed: track.pressed
        y: track.horizontal ? 0 : track.height - height
        width: track.horizontal ? track.fillLength : track.width
        height: track.horizontal ? track.height : track.fillLength
    }

    // Indeterminate: a short run of fill that sweeps along the track forever.
    // `clip: true` hides the parts of it outside the track.
    Item {
        anchors.fill: parent
        clip: true
        visible: track.indeterminate
        Part {
            id: runner
            kind: track.progress ? Part.ProgressFill : Part.SliderFill
            theme: track.theme
            width: parent.width * 0.3
            height: parent.height
            // On the render thread: it keeps moving while the application is busy.
            XAnimator on x {
                running: track.indeterminate && track.visible
                from: -runner.width
                to: track.width
                duration: 1100
                loops: Animation.Infinite
                easing.type: Easing.InOutCubic
            }
        }
    }
}
