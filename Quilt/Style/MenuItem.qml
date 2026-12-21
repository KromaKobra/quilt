import QtQuick
import Quilt.Style
import QtQuick.Templates as T

// One row of a Menu. Shows the action's shortcut at the right, a tick when
// checked, and an arrow when it opens a submenu.
//
// `styleName` asks for a row style of the theme's own (a PartStyle of that
// name in its Look, "dangerMenuItem" say); the label, tick and arrow then
// take its ink. A theme without one draws the row as usual.
//
// Built on T.MenuItem (the Qt Quick template), which supplies the behaviour:
// `text`, `checkable`, `checked`, `subMenu`, `highlighted`, `action`, and
// the `triggered()` and `toggled()` signals. This file draws the row.
T.MenuItem {
    id: control

    // The theme this control draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    // Shown at the right instead of the action's shortcut.
    property string shortcutText: shortcut.nativeText
    // Set by Menu: room for the tick, when any row of the menu can be ticked.
    property real leadingWidth: 0
    property string styleName                   // a row style of the theme's own

    // "&File" marks F as the mnemonic letter (Alt+F). The regular expression
    // /&(.)/g finds each & and the character after it; "$1" keeps the character.
    readonly property string _label: control.text.replace(/&(.)/g, "$1")     // drop mnemonic markers
    // Under a style of the theme's own, the label, tick and arrow take its ink.
    readonly property bool _inked: face.named && control.enabled

    // The standard template sizing rule (see Menu.qml).
    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset, implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: control.theme.metrics.controlHeight + 2                                  // 2 px taller than a control, for easy aiming

    leftPadding: 8 + leadingWidth
    rightPadding: 8 + (control.subMenu ? 16 : 0)
    verticalPadding: 0

    font.family: control.theme.type.fontFamily
    font.pixelSize: control.theme.type.fontSize

    // The row's content: the label at the left and the shortcut at the right.
    contentItem: Item {
        implicitWidth: label.implicitWidth + (keys.visible ? keys.implicitWidth + 28 : 0)
        implicitHeight: label.implicitHeight

        // The label: elided ("Long te…") when the menu is too narrow for it.
        Text {
            id: label
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            width: Math.min(implicitWidth, parent.width - (keys.visible ? keys.implicitWidth + 12 : 0))
            text: control._label
            font: control.font
            renderType: control.theme.type.textRenderType
            elide: Text.ElideRight
            color: control._inked ? face.ink : control.enabled ? control.theme.palette.text : control.theme.palette.textTertiary
        }
        // The shortcut, dimmed and smaller. Hidden on rows that open a sub-menu.
        Text {
            id: keys
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            visible: text !== "" && !control.subMenu
            text: control.shortcutText
            font.family: control.theme.type.fontFamily
            font.pixelSize: control.theme.type.fontSizeSmall
            renderType: control.theme.type.textRenderType
            color: control.theme.palette.textTertiary
        }
    }

    // The tick shown in front of a checked row. `indicator` and `arrow` are slots
    // the template provides; it places them and decides when they matter.
    indicator: Icon {
        theme: control.theme
        x: 8
        y: Math.round((control.height - height) / 2)
        name: "check"
        color: control._inked ? face.ink : control.enabled ? control.theme.palette.text : control.theme.palette.textTertiary
        visible: control.checked
    }

    // The arrow shown on a row that opens a sub-menu. `!!x` turns any value into
    // true or false (null becomes false, an object true).
    arrow: Icon {
        theme: control.theme
        x: control.width - width - 8
        y: Math.round((control.height - height) / 2)
        name: "chevron-right"
        size: 10
        color: control._inked ? face.ink : control.enabled ? control.theme.palette.textSecondary : control.theme.palette.textTertiary
        visible: !!control.subMenu
    }

    // The highlight behind the row under the pointer or keyboard selection.
    background: Part {
        id: face
        implicitWidth: 120
        implicitHeight: 0
        kind: Part.Item
        name: control.styleName
        theme: control.theme
        hovered: control.highlighted && control.enabled
    }

    // A checkable row goes back to showing what its `checked` is bound to.
    // Qt flips `checked` on click; Rebind then re-reads the application's
    // binding, so a click the application ignored doesn't leave a wrong tick.
    // `Qt.callLater(f)` runs f once the current event has finished, after the
    // application has had its chance to react to the click.
    onToggled: Qt.callLater(rebind.refresh)
    Rebind { id: rebind; target: control; property: "checked" }

    // A Shortcut that never fires (enabled: false). It exists only because its
    // `nativeText` turns a key sequence such as StandardKey.Open into the text
    // this platform shows for it ("Ctrl+O", or "⌘O" on macOS).
    Shortcut {
        id: shortcut
        enabled: false                          // only here to format the key sequence
        sequences: control.action && control.action.shortcut !== undefined ? [control.action.shortcut] : []
    }
}
