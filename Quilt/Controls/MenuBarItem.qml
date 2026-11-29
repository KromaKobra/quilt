import QtQuick
import QtQuick.Templates as T
import Quilt.Style

// One title in a MenuBar.
//
// Built on T.MenuBarItem. `highlighted`: the keyboard or pointer is on it;
// `down`: its menu is open.
T.MenuBarItem {
    id: control

    // The theme this control draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset, implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: control.theme.metrics.controlHeight
    horizontalPadding: 9
    verticalPadding: 0

    font.family: control.theme.type.fontFamily
    font.pixelSize: control.theme.type.fontSize

    contentItem: Text {
        text: control.text.replace(/&(.)/g, "$1")      // drop mnemonic markers
        font: control.font
        renderType: control.theme.type.textRenderType
        color: !control.enabled ? control.theme.palette.textTertiary
             : control.highlighted || control.down ? control.theme.palette.text : control.theme.palette.textSecondary
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
    }

    background: Part {
        kind: Part.ToolButton
        theme: control.theme
        hovered: control.down || control.highlighted
    }
}
