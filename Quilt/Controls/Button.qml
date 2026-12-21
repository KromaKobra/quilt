import QtQuick
import QtQuick.Templates as T
import Quilt.Style

// A push button. Qt's Button API, plus:
//   primary   the one main action of a view; drawn in the accent colour
//   iconName  an Icon name shown before the text
//   styleName a style of the theme's own for this button ("dangerButton"):
//             a PartStyle of that name in its Look. A theme without one
//             draws the button as it would without the name
//
// Built on T.Button (Qt's template: clicked(), pressed/down, checkable,
// keyboard activation, accessibility). Quilt supplies the look: a Part
// background and a content row of an optional Icon and the text.
T.Button {
    id: control

    // The theme this control draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    property bool primary: false
    property string iconName
    property string styleName

    // The colour of the label and icon: the theme's ink for this button.
    readonly property color _ink: face.ink

    // The standard template sizing rule (see Quilt/Style/Menu.qml).
    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset, implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: control.theme.metrics.controlHeight

    horizontalPadding: 12
    verticalPadding: 0
    spacing: 6
    hoverEnabled: true
    opacity: enabled ? 1 : 0.5

    font.family: control.theme.type.fontFamily
    font.pixelSize: control.theme.type.fontSize

    // A checkable button goes back to showing what its `checked` is bound to.
    onToggled: Qt.callLater(rebind.refresh)
    Rebind { id: rebind; target: control; property: "checked" }

    // Pressed, the face and its label sink (control.theme.motion.pressTravel); what
    // takes the click stays put.
    // A Translate is a transform that shifts an item; both the background and
    // the content use this one, so they sink together.
    Translate { id: travel; y: control.down ? control.theme.motion.pressTravel : 0 }

    contentItem: Item {
        transform: travel
        scale: face.squish                  // squeezed with the face, in a theme whose press squeezes
        implicitWidth: row.implicitWidth
        implicitHeight: row.implicitHeight
        Row {
            id: row
            anchors.centerIn: parent
            spacing: control.spacing
            Icon {
                theme: control.theme
                anchors.verticalCenter: parent.verticalCenter
                visible: control.iconName !== ""
                name: control.iconName
                color: control._ink
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: text !== ""
                // "&Save" marks a mnemonic letter; show it without the &.
                text: control.text.replace(/&(.)/g, "$1")
                font: control.font
                renderType: control.theme.type.textRenderType
                color: control._ink
            }
        }
    }

    background: Part {
        id: face
        implicitWidth: 24
        transform: travel
        kind: control.primary ? Part.PrimaryButton : Part.Button
        name: control.styleName
        theme: control.theme
        hovered: control.hovered
        pressed: control.down
        checked: control.checked
        flat: control.flat
        focused: control.visualFocus
        focusRing: true
    }
}
