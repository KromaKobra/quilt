pragma ComponentBehavior: Bound
import QtQuick

// The surface of anything that floats over the interface: a menu, a
// dropdown list, a picker, a tooltip.
//
//     T.Popup { background: PopupBackground { } }
//
// With Theme.shadow set (the light theme sets it) it casts a soft shadow,
// drawn as a few widening rings rather than with a shader. The dark theme
// has none: a lighter surface already reads as nearer there. A theme
// redraws it with `skins.popup` (`skins.toolTip` for a tooltip's).
//
// A Surface (see Surface.qml) with the popup's colours; the shadow is added
// by the Repeater below.
Surface {
    id: surface

    slot: "popup"
    radius: Theme.radius
    fill: Theme.raised
    edge: Theme.border

    // The shadow. A Repeater creates its `delegate` once per entry of its
    // `model`; with a number as the model it creates that many copies, each with
    // its own `index`. Here: 4 rectangles, each 1 px wider than the last, each
    // a quarter of the shadow's opacity. Overlapping, they fade out like a blur.
    // With no shadow colour (or a theme painter) the model is 0: nothing is made.
    Repeater {
        model: !surface.skinned && Theme.shadow.a > 0 ? 4 : 0
        delegate: Rectangle {
            // `required property int index` asks the Repeater to hand this copy its
            // index (0, 1, 2, 3).
            required property int index
            readonly property real spread: index + 1
            z: -1                               // behind the surface
            anchors {
                fill: parent
                leftMargin: -spread
                rightMargin: -spread
                topMargin: -spread + 2          // light comes from above
                bottomMargin: -spread - 2
            }
            radius: surface.radius + spread
            color: Theme.alpha(Theme.shadow, Theme.shadow.a / 4)
        }
    }
}
