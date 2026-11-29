import QtQuick
import QtQuick.Templates as T
import Quilt.Style

// An overlay scroll bar: it takes no room, so content doesn't shift when it
// appears. Hidden at rest; shown while scrolling or under the pointer.
//
//     Flickable { ScrollBar.vertical: ScrollBar { } }
//
// Set policy: ScrollBar.AlwaysOn to keep it visible.
//
// Built on T.ScrollBar (Qt's template: `size` is the visible fraction of the
// content, `position` where it is scrolled to, `active` while scrolling).
T.ScrollBar {
    id: control

    // The theme this control draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    // Whether to show it now: always (AlwaysOn), or when there is something to
    // scroll and it is being used or hovered.
    readonly property bool _shown: policy === T.ScrollBar.AlwaysOn
                                   || (policy === T.ScrollBar.AsNeeded && size < 1.0 && (active || hovered || pressed))

    implicitWidth: horizontal ? 0 : 10
    implicitHeight: horizontal ? 10 : 0
    padding: 2
    minimumSize: 24 / Math.max(24, horizontal ? availableWidth : availableHeight)   // the thumb is never shorter than 24 px
    hoverEnabled: true
    visible: policy !== T.ScrollBar.AlwaysOff && size < 1.0

    contentItem: Item {
        implicitWidth: 6
        implicitHeight: 6
        opacity: control._shown ? 1 : 0
        // Appearing is immediate; disappearing waits 700 ms, then fades.
        Behavior on opacity {
            SequentialAnimation {
                PauseAnimation { duration: control._shown ? 0 : 700 }
                NumberAnimation { duration: control.theme.motion.duration }
            }
        }

        // Thin at rest, full width under the pointer.
        Part {
            property real thickness: control.hovered || control.pressed ? 6 : 3
            kind: Part.ScrollThumb
            theme: control.theme
            x: control.horizontal ? 0 : parent.width - width
            y: control.horizontal ? parent.height - height : 0
            width: control.horizontal ? parent.width : thickness
            height: control.horizontal ? thickness : parent.height
            hovered: control.hovered
            pressed: control.pressed
            Behavior on thickness { NumberAnimation { duration: control.theme.motion.durationFast } }
        }
    }
}
