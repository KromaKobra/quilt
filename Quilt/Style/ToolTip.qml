import QtQuick
import Quilt.Style
import QtQuick.Templates as T

// Help on hover. It waits Theme.toolTipDelay, but appears at once when
// another tooltip was showing a moment ago. It sits above its parent, or
// below when there is no room above.
//
// Usually created through Tip.qml (so it only exists while needed). Built on
// T.ToolTip, the Qt Quick template, which handles the delay and showing.
//
// `styleName` asks for a tooltip style of the theme's own (a PartStyle of
// that name in its Look); the text then takes its ink. A theme without one
// draws the tooltip as usual.
T.ToolTip {
    id: control

    // The theme this control draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    property string styleName     // a tooltip style of the theme's own

    property bool _below: false   // internal: no room above the parent, so show below it
    property double _closedAt: 0

    // Centred over the parent, 6 px above it (or 6 px below when `_below`).
    x: parent ? Math.round((parent.width - implicitWidth) / 2) : 0
    y: _below && parent ? parent.height + 6 : -implicitHeight - 6

    // The standard template sizing rule (see Menu.qml).
    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset, contentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset, contentHeight + topPadding + bottomPadding)

    margins: 4
    horizontalPadding: 8
    verticalPadding: 5
    delay: Theme.toolTipDelay
    // Closes on Esc, or on a press or release anywhere outside its parent.
    closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutsideParent | T.Popup.CloseOnReleaseOutsideParent

    // Just before showing: is the parent too close to the window's top for the
    // tooltip to fit above it? `mapToItem(null, 0, 0)` converts the parent's
    // top-left corner into window coordinates.
    onAboutToShow: _below = !!parent && parent.mapToItem(null, 0, 0).y < implicitHeight + 10

    enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: control.theme.motion.durationFast } }
    exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: control.theme.motion.durationFast } }

    contentItem: Text {
        text: control.text
        color: face.named ? face.ink : control.theme.palette.text
        font.family: control.theme.type.fontFamily
        font.pixelSize: control.theme.type.fontSizeSmall
        renderType: control.theme.type.textRenderType
        wrapMode: Text.Wrap
        // Wrap long help text instead of growing without limit.
        width: Math.min(implicitWidth, 280)
    }

    background: Part {
        id: face
        kind: Part.ToolTip
        name: control.styleName
        theme: control.theme
    }
}
