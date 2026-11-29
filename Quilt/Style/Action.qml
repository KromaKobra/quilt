import QtQml
import QtQuick.Templates as T

// Qt's Action, so that menus need no other import:
//
//     Menu { Action { text: "Open…"; shortcut: StandardKey.Open; onTriggered: openFile() } }
//
// A checkable action can simply be bound to the application's state. It
// shows that state again after every click, even one that changed nothing:
//
//     Action { text: "Grid"; checkable: true; checked: view.grid; onTriggered: view.grid = !view.grid }
//
// T.Action is Qt's Action: a command with text, an icon, a shortcut and
// optionally a checked state, which menus and buttons can show.
T.Action {
    id: action

    // When a click flips `checked`, re-read the application's binding afterwards
    // (see Rebind.qml for why).
    onToggled: Qt.callLater(_rebind.refresh)

    // An Action isn't a visual item, so it can't hold child objects directly.
    // Declaring the Rebind as a property value is the way to give it one.
    property Rebind _rebind: Rebind {
        target: action
        property: "checked"
    }
}
