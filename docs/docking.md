# Docking

[Documentation](README.md) · [Docking API](reference/docking.md) · [Working example](../examples/minimal.qml)

Use one main `DockArea`. Give every panel a unique, stable `panelId` so saved
layouts survive title changes. Quilt manages the parent, geometry and visibility
of each panel. Bind the host window's minimum size to `dock.minimumWidth` and
`dock.minimumHeight`.

## Initial layout

Place this inside a [themed window](getting-started.md#first-window).

```qml
DockArea {
    id: dock
    anchors.fill: parent
    DockPanel { panelId: "view"; title: "Viewport"; closable: false }
    DockPanel { panelId: "tools"; title: "Tools"; area: Dock.Right; areaSize: 0.25 }
    DockPanel { panelId: "log"; title: "Log"; area: Dock.Bottom }
}
```

The log spans the full width because it comes last. Declare it before Tools
to give Tools the full height. Panels with the same area share a tab group.
Set `openOnStart: false` to hide a panel until `dock.openPanel("log")`.

### An explicit `defaultLayout`

Use this for anything the hints can't express. Use a layout tree like the `main` member of `saveLayout()`.

```qml
DockArea {
    defaultLayout: ({
        row: [
            { tabs: ["outliner", "assets"], size: 0.2 },
            { column: [
                { tabs: ["viewport", "uv"], current: "viewport" },
                { tabs: ["timeline"], size: 0.25 }
            ] },
            { tabs: ["inspector"], size: 0.22 }
        ]
    })
    // ... DockPanels ...
}
```

The node types are:

- `{ row: [...] }` lays its children out left to right.
- `{ column: [...] }` lays its children out top to bottom.
- `{ tabs: ["id", ...], current: "id" }` is a tab group.

Any child can carry `size`, its fraction of the parent. Children without one share whatever is left.

Panels missing from `defaultLayout` are still placed by their hints, unless `openOnStart: false`.

## Moving panels

Drag a tab to move that panel. Drag the empty header to the right of the tabs
to move the whole group; it stays one group wherever it lands.

Set `movable: false` to lock a panel in place. A group drag leaves locked tabs
behind, and can't start while the tab in view is locked. A group that includes
a `floatable: false` panel can't leave the main window.

## Closing a panel by its edge

Set `style.pullToClose: true` to let people pull a panel shut. A split line
that has pushed a panel to its minimum can be pulled on: the panel resists,
snaps shut once the pointer is halfway across it, and closes if it is let go
there. That takes at least 60 px, however small the panel is, so making one
small in a quick move doesn't close it. Pulling back opens it again. The
neighbour across the line gets the space.

What snaps shut closes: every panel along the line, and every tab of a group.
Ctrl-dragging moves a single segment of a line, and closes one group at most.
The line stops at the minimum, as it does without the option, when

- one of the panels has `closable: false`, also if its tab isn't in view;
- there is another panel behind one of them, which the line doesn't touch;
- the line runs past several rows (or columns) and the panels beside it aren't
  equally deep. Only the narrowest is at its minimum then.

To ask first, or to do more than close the panels, handle the signal:

```qml
DockArea {
    style.pullToClose: true
    onPanelsPulledShut: event => {
        if (!event.panelIds.some(hasUnsavedEdits))
            return                     // Quilt closes them
        event.accepted = false         // they spring back to their size
        confirmClose(() => closePanels(event.panelIds, event.side))
    }
}
```

## Pop-out windows

- The new window is a full dock host, so other panels can be docked into it.
- When its last panel leaves, the window closes itself.
- When the user closes it, its panels go back to the main window. Set `windowClosePolicy: Dock.ClosePanels` to close them instead. Non-closable panels always go back.
- `dock.popOut(id, { width: 640, height: 480 })` says how large it is, and where the platform allows, `x` and `y` say where. Without them it is as large as the panel was.
- A panel that moves between windows is never hidden on the way.

To ask first, or to do something else with the panels, handle the signal:

```qml
onPopOutClosing: event => {
    if (!event.panelIds.some(hasUnsavedEdits))
        return                     // windowClosePolicy decides
    event.accepted = false         // the window stays, until its last panel leaves
    confirmClose(() => closePanels(event.panelIds))
}
```

`raiseWindow()` on any area brings its window to the front, also when it is
minimized. `panel("log").dockArea.raiseWindow()` shows the window the log is in.

Set `floatable: false` on a panel to keep it in the main window. Set
`allowPopOut: false` on the area to disable pop-outs throughout the app.
The [sandbox](../examples/sandbox.qml) uses `windowComponent` to customise the new window.

## Save and restore

Set `autoSaveKey: "main"` on the main area to persist the layout across runs.
For a C++ host, set the application and organisation names before loading QML.
For per-document layouts, store the result yourself.

```qml
Button { text: "Save";  onClicked: myStore.layout = JSON.stringify(dock.saveLayout()) }
Button { text: "Load";  onClicked: dock.restoreLayout(myStore.layout) }
Button { text: "Reset"; onClicked: dock.resetLayout() }   // back to defaultLayout + hints
```

Restoring is forgiving, so layouts survive app updates:

- Unknown panel ids are skipped, and their empty groups collapse.
- Panels that exist now but aren't in the saved layout are placed by their hints. This covers panels added in a newer version of your app.
- Panels listed in `closed` stay closed.
- A non-floatable panel is never restored into a pop-out window.
- A pop-out window that is open, and in the saved layout, stays open and moves to its saved place. `restoreLayout(layout, { keepGeometry: true })` leaves it where it is, which suits an undo.
- `restoreLayout` returns `false`, and changes nothing, for invalid JSON or an unknown `version`.

## Panels created at runtime

Panels can be created on the fly, for example one per open document:

```qml
Component {
    id: documentPanel
    DockPanel {
        property url file
        title: file.toString().split("/").pop()
        Editor { anchors.fill: parent; source: parent.file }
    }
}

function openDocument(file) {
    const id = "doc:" + file;
    if (dock.panel(id)) { dock.openPanel(id); return; }
    const p = documentPanel.createObject(dock, { panelId: id, file: file });
    dock.addPanel(p);                     // opens it (Center group) unless openOnStart is false
}

function forgetDocument(id) {
    const p = dock.panel(id);
    dock.removePanel(id);                 // closes and unregisters; the object is yours
    p.destroy();
}
```

Create dynamic panels with the `DockArea` as their parent (`createObject(dock, ...)`) so they live as long as it does.

A saved layout may mention dynamic panels. Recreate and `addPanel` them before calling `restoreLayout`, or their places are dropped.
