import QtQuick
// QtQuick.Controls provides ApplicationWindow (a window with header, menu
// bar and footer slots).
import QtQuick.Controls
import Quilt.Style

// The window a popped-out panel lives in. It hosts a full DockArea, so more
// panels can be docked into it, and it closes itself when its last panel
// leaves. Closing it returns its panels to the main window (see
// DockArea.windowClosePolicy).
//
// To give pop-outs your app's own chrome, set DockArea.windowComponent to a
// Component whose root is a DockWindow; header, menuBar, footer and title
// all work as on any ApplicationWindow.
//
// DockManager.createWindow() creates these; an application never does.
ApplicationWindow {
    id: window

    // `required`: the manager passes itself in when creating the window.
    required property var manager
    // The DockArea inside this window (declared below with id `area`).
    readonly property DockArea dockArea: area

    // Panel content inherits palette and font from the window it is in, so
    // a pop-out copies them from the main window to look the same.
    readonly property var mainWindow: manager.mainArea ? manager.mainArea.Window.window : null

    width: 480
    height: 360
    // Never smaller than the panels inside allow.
    minimumWidth: Math.max(160, area.minimumWidth)
    minimumHeight: Math.max(120, area.minimumHeight)
    // The window title: the titles of the visible tabs, joined with " · ".
    title: area.title
    // See-through when frameless, as Quilt's ApplicationWindow is, so that a
    // TitleBar can round the corners; the background fills it.
    color: window.flags & Qt.FramelessWindowHint ? "transparent" : window.theme.palette.canvas
    background: Rectangle { color: window.theme.palette.canvas }

    // A pop-out draws in the main area's theme, ThemeScope included: a
    // window has no enclosing scope of its own.
    readonly property ThemeInstance _mainTheme: manager.mainArea ? manager.mainArea.theme : null
    ThemeScope.spec: _mainTheme ? _mainTheme.spec : null
    ThemeScope.dark: _mainTheme ? _mainTheme.dark : Theme.dark
    ThemeScope.overrides: _mainTheme ? _mainTheme.overrides : ({})
    // The theme the window itself draws in (its background).
    readonly property ThemeInstance theme: ThemeScope.instance

    // `Binding on palette { when: ...; value: ... }` sets palette to `value`
    // while `when` is true. Here: copy the main window's palette and font.
    Binding on palette { when: !!window.mainWindow; value: window.mainWindow.palette }
    Binding on font { when: !!window.mainWindow; value: window.mainWindow.font }

    // The window's docking area. Giving it the shared `manager` is what makes
    // it a secondary area of the same docking system (see DockArea's onCompleted).
    DockArea {
        id: area
        anchors.fill: parent
        manager: window.manager
        style: window.manager.style
    }

    // A theme's overlay painter, if it has one (see Quilt/Style/WindowOverlay.qml).
    WindowOverlay { }

    // The user closed this window: the manager decides what happens to its panels.
    onClosing: window.manager.windowClosing(window)
}
