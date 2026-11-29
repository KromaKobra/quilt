import QtQuick
import QtQuick.Templates as T
import Quilt.Style

// A square button that shows one Icon. An icon alone is a guess, so give
// it a `tip`:
//
//     IconButton { iconName: "reset"; tip: "Reset view"; onClicked: view.reset() }
//
// Built on T.AbstractButton (Qt's button template with no text layout).
T.AbstractButton {
    id: control

    // The theme this control draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    property string iconName                    // one of Icon's names (see Quilt/Style/Icon.qml)
    property string iconPath                    // or your own 12 x 12 path data
    property string tip                         // tooltip text, also the screen-reader name
    property color color: control.theme.palette.textSecondary   // the glyph's colour at rest

    implicitWidth: control.theme.metrics.controlHeight
    implicitHeight: control.theme.metrics.controlHeight
    hoverEnabled: true
    opacity: enabled ? 1 : 0.5

    Accessible.name: tip                        // an icon has no text of its own

    // A checkable button goes back to showing what its `checked` is bound to.
    onToggled: Qt.callLater(rebind.refresh)
    Rebind { id: rebind; target: control; property: "checked" }

    // Sinks by control.theme.motion.pressTravel while pressed (most themes: 0, no movement).
    Translate { id: travel; y: control.down ? control.theme.motion.pressTravel : 0 }

    contentItem: Item {
        transform: travel
        scale: face.squish
        Icon {
            theme: control.theme
            anchors.centerIn: parent
            name: control.iconName
            path: control.iconPath
            // Checked: accent colour; hovered or pressed: full text colour.
            color: control.checked ? control.theme.palette.accent
                 : control.hovered || control.down ? control.theme.palette.text : control.color
        }
    }

    background: Part {
        id: face
        transform: travel
        kind: Part.ToolButton
        theme: control.theme
        hovered: control.hovered
        pressed: control.down
        checked: control.checked
        focused: control.visualFocus
        focusRing: true
    }

    Tip { text: control.tip; shown: control.hovered; pressed: control.down }
}
