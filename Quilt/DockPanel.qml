import QtQuick
import Quilt.Style

// One dockable panel. Its children are the panel's content and fill it:
//
//     DockPanel { panelId: "inspector"; title: "Inspector"; area: Dock.Right
//                 Inspector { } }
//
// A panel is created once and never re-created: docking, tabbing, popping
// out and closing only move it to a new parent, so its content keeps all of
// its state. Quilt drives `visible` and the geometry; don't bind them.
//
// For applications, a DockPanel is mostly configuration: set panelId, title
// and the properties below, and put your content inside. DockArea and
// DockManager do the rest; they read these properties and set the internal
// ones at the bottom.
Item {
    id: panel

    // The theme this panel draws in: the ThemeScope it sits in. A ThemeScope
    // set on the panel itself themes its tab group too.
    readonly property ThemeInstance theme: ThemeScope.instance

    // Unique, stable id. Saved layouts refer to panels by it.
    required property string panelId

    property string title: panelId   // the tab's text (defaults to the id)
    property url icon   // optional image shown before the title

    // Placement used when no saved/default layout or previous position
    // applies. Panels with the same area share one tab group; Center panels
    // form the middle of the layout and edge panels dock around it in
    // declaration order. areaSize is the fraction of the window it takes.
    property int area: Dock.Center   // Dock.Center, Dock.Left, Dock.Right, Dock.Top or Dock.Bottom
    property real areaSize: 0.25                // fraction of the window an edge panel takes (0.25 = a quarter)
    property bool openOnStart: true             // false: registered, but closed until open() is called

    // Restrictions. The defaults allow everything.
    property bool movable: true                 // can be dragged to a new place; false locks it there,
                                                // also when its tab group is dragged
    property bool floatable: true               // can live in a pop-out window
    property bool closable: true                // shows a close button
    property bool tabbable: true                // can share a tab group; false gives it its
                                                // own group with a plain title bar
    // Size limits of the content area (the tab bar comes on top of these).
    // Number.POSITIVE_INFINITY means "no limit". min == max gives a fixed size.
    property real minimumWidth: 120
    property real minimumHeight: 80
    property real maximumWidth: Number.POSITIVE_INFINITY
    property real maximumHeight: Number.POSITIVE_INFINITY

    // Fill behind the content: a colour, or better a palette role, so that it
    // follows the theme: `background: Theme.palette.well`. The tab strip keeps
    // the theme's panel colour; to change both, override `surface` with a
    // ThemeScope on the panel. Set "transparent" to let whatever is behind
    // the dock area show through.
    // The theme's panel colour unless set; the panel keeps the theme's shape
    // and shadow either way.
    property color background: panel.theme.palette.surface

    // State (read-only for applications)
    // `readonly` properties are computed from the internal ones below; apps
    // can read them (e.g. `checked: myPanel.isOpen`) but not set them.
    readonly property bool isOpen: _area !== null
    readonly property bool isCurrent: _current      // the visible tab of its group
    readonly property bool isPoppedOut: _area !== null && !_area.isMain
    readonly property var dockArea: _area           // the DockArea showing it, or null

    // Methods an app can call on a panel; each asks the manager to do it.
    function open() { if (_manager) _manager.openPanel(panelId); }
    function close() { if (_manager) _manager.closePanel(panelId); }
    function popOut() { if (_manager) _manager.popOut(panelId); }
    // Opens the panel if needed, makes it the current tab and raises its window.
    function raise() { open(); }

    // Internal: maintained by DockManager / DockArea.
    property var _manager: null   // the DockManager, set when the panel is registered
    property var _area: null   // the DockArea showing it, or null when closed (parked)
    property bool _current: false   // whether it is the visible tab of its group
    property string _stackId: ""   // id of the stack (tab group) it is in
    property string _lastStackId: ""   // the stack it was in when closed, to reopen it there

    // Hidden until DockArea places it in a tab group.
    visible: false
}
