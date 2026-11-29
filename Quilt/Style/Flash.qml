import QtQuick

// The accent flash over a field whose value Quilt corrected (see
// Paint.flash).
Rectangle {
    id: flash

    // Starts (or restarts) the flash.
    function run() { animation.restart(); }

    anchors.fill: parent
    color: Theme.accent
    opacity: 0
    // Invisible items cost nothing to draw, so hide it once it has faded out.
    visible: opacity > 0

    // The flash itself: fade up to 40% quickly, then fade out four times as slowly.
    // `SequentialAnimation` plays its animations one after another.
    SequentialAnimation {
        id: animation
        NumberAnimation { target: flash; property: "opacity"; from: 0; to: 0.4; duration: Theme.durationFast * 0.75 }
        NumberAnimation { target: flash; property: "opacity"; to: 0; duration: Theme.durationFast * 4; easing.type: Theme.easing }
    }
}
