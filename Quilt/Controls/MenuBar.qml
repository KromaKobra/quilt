pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import Quilt.Style

// A row of dropdown menus. Qt's MenuBar API:
//
//     MenuBar {
//         Menu { title: "File"; Action { text: "Open…"; shortcut: StandardKey.Open; onTriggered: … } }
//         Menu { title: "Edit"; … }
//     }
//
// For a menu bar in the window's title bar, put the menus in a TitleBar.
//
// Built on T.MenuBar (Qt's template: opening menus, moving between them,
// Alt+letter). Each Menu becomes a MenuBarItem (its title) in the Row.
T.MenuBar {
    id: control

    // The theme this control draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    // The standard template sizing rule (see Quilt/Style/Menu.qml).
    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset, contentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset, contentHeight + topPadding + bottomPadding)

    delegate: MenuBarItem { }

    // The titles, laid out in a row. `contentModel` holds the declared menus.
    contentItem: Row {
        spacing: control.spacing
        Repeater {
            model: control.contentModel
        }
    }

    background: Item {
        implicitHeight: control.theme.metrics.controlHeight
    }
}
