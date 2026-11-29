import QtQuick
import "Paint.js" as Paint

// What marks a tab in a panel's tab strip: an underline under the current
// one, in the accent when its panel is the active one. It covers the whole
// tab, so a theme's painter (`skins.tab`) may mark it any way it likes.
// Provisional.
//
// Used by DockStack.qml for each tab. This is a *host* (see Paint.js).
Item {
    id: tab

    property bool current: false        // this is the tab whose panel is showing
    property bool active: false         // current, and its panel holds the focus
    property bool hovered: false        // the pointer is over the tab
    property real inset: 10             // from each side to the title
    property color accent: Theme.accent // the underline of the active panel's tab
    property color faint: Theme.textTertiary   // the underline of other panels' current tabs

    // The underline's colour: accent for the active panel, faint otherwise.
    readonly property color ink: active ? accent : faint

    readonly property Component painter: Theme.skins.tab
    readonly property bool skinned: painter !== null

    // The painter, created on demand (see Paint.js).
    property Item _painted: null
    onPainterChanged: Paint.apply(tab, painter)
    Component.onCompleted: if (painter) Paint.apply(tab, painter)

    // Quilt's own look: a 2 px rounded underline, shown on the current tab only.
    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: tab.inset; rightMargin: tab.inset }
        height: 2
        radius: height / 2
        color: tab.ink
        visible: tab.current && !tab.skinned
    }
}
