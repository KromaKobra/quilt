import QtQuick
// QtCore provides Settings (saving to the platform's settings store).
import QtCore
import "LayoutTree.js" as Tree

// Shared state behind all DockAreas of one docking system: the panel
// registry, pop-out windows, the drag session and persistence. The main
// DockArea creates it. Applications reach it as DockArea.manager, but the
// DockArea and DockPanel methods cover normal use.
//
// One manager exists per docking system, however many windows it spans:
//
//     main window: DockArea (main) ──┐
//     pop-out 1:   DockArea ─────────┼──► DockManager: panels, areas, windows,
//     pop-out 2:   DockArea ─────────┘    active panel, drag, save/restore
//
// Each DockArea owns its own layout tree; the manager owns everything that
// crosses windows. Operations that may involve two areas (moving a panel
// from one window to another) live here.
//
// A QtObject is the plainest QML object: properties, functions and
// signals, but nothing drawn on screen.
QtObject {
    id: manager

    // `required property`: whoever creates the manager must set this.
    required property var mainArea
    readonly property DockStyle style: mainArea ? mainArea.style : null

    // Note on these lists and maps: the code never changes them in place (no
    // push or delete on the existing object); it builds a new one and assigns
    // it (`panels = next`). Assigning is what notifies bindings that read the
    // property; changing an array's contents in place would not.
    property var panels: ({})          // panelId -> DockPanel
    property var panelOrder: []        // declaration order; drives hint placement
    property var areas: []             // every live DockArea, main first
    property var windows: []           // pop-out windows (DockWindow)
    property var activePanel: null     // last panel the user interacted with

    // The panel being dragged, or null. Only one platform drag can run at a
    // time, so a non-null value also identifies the drag as ours. When a tab
    // group is dragged by its header, this is its visible tab.
    property var dragPanel: null
    // The ids of every panel the drag moves, in tab order: dragPanel's, and for
    // a group its other unlocked tabs' (see DockStack.groupIds).
    property var dragIds: []

    // Emitted after any change to any area's layout.
    signal layoutChanged()

    // Wayland doesn't let applications place windows; elsewhere Quilt restores
    // pop-out positions.
    readonly property bool _canPlaceWindows: !Qt.platform.pluginName.startsWith("wayland")

    // Drag decisions are logged here; enable with
    // QT_LOGGING_RULES="quilt.drag.debug=true".
    // A named logging category: `console.debug(_log, ...)` prints only when the
    // category is enabled with that environment variable.
    property LoggingCategory _log: LoggingCategory {
        name: "quilt.drag"
        defaultLogLevel: LoggingCategory.Warning
    }
    property var _drop: null            // { area, target } or { cancel: true }
    property var _track: null           // last drag position over one of our windows
    property int _batches: 0            // how many batch() calls are running, one inside the other
    property var _batched: []           // the areas they have changed so far
    property int _lastWindow: 0         // the highest number given out in a windowId
    property bool _quitting: false      // true while shutting down: ignore window-close events and stop saving
    property Component _windowComponent: null   // the default pop-out window type, loaded on first use

    // ---------------------------------------------------------------------
    //  Registry: which panels and areas exist

    // The DockPanel with this id, or null. `a || null` turns undefined into null.
    function panel(panelId) {
        return panels[panelId] || null;
    }

    // Registers a panel. Returns false (with a warning) for a missing or duplicate id.
    function addPanel(p) {
        if (!p || !p.panelId) {
            console.warn("Quilt: a DockPanel needs a panelId");
            return false;
        }
        const existing = panels[p.panelId];
        if (existing === p)
            return true;
        if (existing) {
            console.warn("Quilt: duplicate panelId", p.panelId);
            return false;
        }
        // Copy the map, add the panel, assign the copy (see the note at the top).
        const next = Object.assign({}, panels);
        next[p.panelId] = p;
        panels = next;
        panelOrder = panelOrder.concat([p.panelId]);
        p._manager = manager;   // the panel finds its manager through this
        return true;
    }

    // Closes and unregisters a panel. The panel object itself is not destroyed.
    function removePanel(panelId, side) {
        const p = panel(panelId);
        if (!p)
            return;
        closePanel(panelId, side);
        const next = Object.assign({}, panels);
        delete next[panelId];
        panels = next;
        panelOrder = panelOrder.filter(id => id !== panelId);
        p._lastStackId = "";
        p._manager = null;
    }

    // Every DockArea registers itself on creation and unregisters on destruction.
    function registerArea(area) {
        if (areas.indexOf(area) < 0)
            areas = areas.concat([area]);
    }

    function unregisterArea(area) {
        areas = areas.filter(a => a !== area);
    }

    // The area whose layout contains the panel, or null if it's closed.
    // `for (const a of areas)` loops over the list's elements.
    function areaOf(panelId) {
        for (const a of areas)
            if (Tree.findStackOf(a.root, panelId))
                return a;
        return null;
    }

    // Called by an area for a panel that left its layout (closed, or not placed
    // by a restored layout). The panel is hidden and taken out of the item tree
    // (`parent = null`), but not destroyed: its content keeps its state, and
    // `_lastStackId` remembers which group to return to when it reopens.
    function parkPanel(p) {
        p._lastStackId = p._stackId;
        p.anchors.fill = undefined;
        p.parent = null;
        p.visible = false;
        p._area = null;
        p._current = false;
        p._stackId = "";
        if (activePanel === p)
            activePanel = null;
    }

    // The placement hint LayoutTree.placeByHint expects, from a panel's
    // `area`/`areaSize`. `group` is every panel with the same `area`, so panels
    // declared with the same hint end up tabbed together.
    function hintFor(p, activate) {
        const sides = {};
        sides[Dock.Center] = "center";
        sides[Dock.Left] = "left";
        sides[Dock.Right] = "right";
        sides[Dock.Top] = "top";
        sides[Dock.Bottom] = "bottom";
        return {
            side: sides[p.area] || "center",
            fraction: p.areaSize,
            group: panelOrder.filter(id => panels[id].area === p.area),
            activate: activate,
            canShare: canShare
        };
    }

    // Whether a panel may share a tab group (DockPanel.tabbable).
    function canShare(panelId) {
        return !panels[panelId] || panels[panelId].tabbable;
    }

    // Whether a panel may live in a pop-out window.
    function canFloat(p) {
        return !!p && p.floatable && mainArea.allowPopOut;
    }

    // ---------------------------------------------------------------------
    //  Changes that involve several areas

    // Runs `changes`, a function that calls mutate() on any number of areas, as
    // one change. An area takes in its new panels at once but only lets go of the
    // ones it lost at the end. So a panel that is in one window before and in
    // another after goes straight there: it is never hidden or without a parent.
    // layoutChanged comes once.
    function batch(changes) {
        _batches += 1;
        try {
            changes();
        } finally {
            _batches -= 1;
            if (!_batches) {
                const areas = _batched;
                _batched = [];
                areas.forEach(a => a._letGo());
                if (areas.length)
                    layoutChanged();
            }
        }
    }

    // An area's layout changed (DockArea.mutate calls this).
    function changed(area) {
        if (!_batches) {
            area._letGo();
            layoutChanged();
        } else if (_batched.indexOf(area) < 0) {
            _batched = _batched.concat([area]);
        }
    }

    // ---------------------------------------------------------------------
    //  Panel operations (what DockArea's and DockPanel's methods call)

    // Opens a panel: if already open, makes it the current tab; if closed,
    // puts it back where it was closed from (if that tab group still exists in
    // some window), or else places it in the main window by its hint.
    function openPanel(panelId) {
        const p = panel(panelId);
        if (!p)
            return;
        let area = areaOf(panelId);
        if (area) {
            area.setCurrent(panelId);
        } else {
            // `areas.find(f)` returns the first area for which f is true.
            area = areas.find(a => Tree.canJoin(Tree.findStack(a.root, p._lastStackId), panelId, canShare)) || null;
            if (area)
                area.mutate(root => Tree.insertTab(root, p._lastStackId, panelId, -1, true));
            else {
                area = mainArea;
                area.mutate(root => Tree.placeByHint(root, panelId, hintFor(p, true)));
            }
        }
        activePanel = p;
        raiseArea(area);
    }

    function closePanel(panelId, side) { closePanels([panelId], side); }

    // Several at once, which is one change to the layout of each area.
    function closePanels(panelIds, side) {
        batch(() => new Set(panelIds.map(areaOf)).forEach(area => {
            if (area)
                area.mutate(root => panelIds.reduce((tree, id) => Tree.removePanel(tree, id, side), root));
        }));
    }

    // Moves a panel into its own window. Returns the window's DockArea.
    // `geometry` as in popOutPanels().
    function popOut(panelId, geometry) {
        return popOutPanels([panelId], panelId, geometry);
    }

    // Moves panels of one tab group into a window of their own, still one
    // group, with `current` showing. Returns the window's DockArea, or null
    // (and moves nothing) if one of them can't float. `geometry` (optional) has
    // any of x, y, width, height and maximized; the rest is as the panels were.
    // It may also have an id, a windowId that no other open window has.
    function popOutPanels(ids, current, geometry) {
        if (!ids.every(id => canFloat(panel(id))))
            return null;
        const src = areaOf(current);
        // Already alone in a pop-out is "popped out" already: just raise it.
        if (src && !src.isMain && Tree.panelIds(src.root).length === ids.length) {
            raiseArea(src);
            return src;
        }
        // Open the new window where the panels were, about the same size.
        const win = createWindow(Object.assign({}, src ? src.panelGeometry(current) : null, geometry), geometry && geometry.id);
        if (!win)
            return null;
        batch(() => {
            if (src)
                src.mutate(root => _without(root, ids));
            // The new window's area starts with a tree of one stack: these panels.
            win.dockArea.mutate(() => Tree.makeStack(ids, current, 1));
        });
        activePanel = panel(current);
        return win.dockArea;
    }

    // Moves a panel onto a drop target (see LayoutTree.applyDrop) in `area`.
    function movePanel(panelId, area, target) {
        movePanels([panelId], panelId, area, target);
    }

    // Moves panels of one tab group onto a drop target together, with
    // `current` showing.
    function movePanels(ids, current, area, target) {
        // Refuse unknown panels and areas, and non-floatable panels in pop-outs.
        if (areas.indexOf(area) < 0 || !ids.every(id => canEnter(id, area)))
            return;
        const src = areaOf(current);
        batch(() => {
            // Moving between areas: take them out of the old area first.
            if (src && src !== area)
                src.mutate(root => _without(root, ids));
            area.mutate(root => Tree.applyDrop(root, ids, target, canShare, current));
        });
        activePanel = panel(current);
        raiseArea(area);
    }

    // Whether a panel may be docked in `area`: in a pop-out, only a floatable one.
    function canEnter(panelId, area) {
        const p = panel(panelId);
        return !!p && (area.isMain || p.floatable);
    }

    // The tree without these panels.
    function _without(root, ids) {
        return ids.reduce((tree, id) => Tree.removePanel(tree, id), root);
    }

    // Maximizing is a per-area display flag: the tree itself doesn't change.
    function toggleMaximized(panelId) {
        const area = areaOf(panelId);
        if (!area)
            return;
        const s = Tree.findStackOf(area.root, panelId);
        if (area.style.allowMaximize || area.maximizedStackId === s.id)
            area.maximizedStackId = area.maximizedStackId === s.id ? "" : s.id;
    }

    // Brings a pop-out window to the front (the main window is left alone).
    function raiseArea(area) {
        if (area && !area.isMain)
            area.raiseWindow();
    }

    // ---------------------------------------------------------------------
    //  Windows: pop-outs are created here and destroyed here

    // Creates and shows a pop-out window. `geometry` (optional) suggests a size
    // and, where the platform allows, a position. `id` (optional) is the
    // windowId it had in a saved layout. Returns the window, or null.
    function createWindow(geometry, id) {
        let component = mainArea.windowComponent;
        if (!component) {
            if (!_windowComponent)
                // Loaded by URL, not by type name: DockArea uses DockWindow, which contains
                // a DockArea, which would make the types depend on each other in a cycle.
                _windowComponent = Qt.createComponent(Qt.resolvedUrl("DockWindow.qml"));
            component = _windowComponent;
        }
        if (component.status !== Component.Ready) {
            console.warn("Quilt: cannot create a pop-out window:", component.errorString());
            return null;
        }
        const g = geometry || {};
        const props = {
            manager: manager,
            windowId: _windowId(id),
            width: Math.round(Math.max(g.width || 0, 320)),
            height: Math.round(Math.max(g.height || 0, 240))
        };
        if (_canPlaceWindows && g.x !== undefined) {
            props.x = Math.round(g.x);
            props.y = Math.round(g.y);
        }
        // `createObject(null, ...)`: a window has no parent item; it is top-level.
        const win = component.createObject(null, props);
        if (!win || !win.dockArea) {
            console.warn("Quilt: windowComponent must create a window with `manager` and `dockArea` properties (see DockWindow)");
            if (win)
                win.destroy();
            return null;
        }
        win.normalGeometry = Qt.rect(win.x, win.y, win.width, win.height);
        windows = windows.concat([win]);
        if (g.maximized)
            win.showMaximized();
        else
            win.show();
        if (_canPlaceWindows)
            win.requestActivate();
        return win;
    }

    // The id for a new window: `wanted`, or one that no window has had if that
    // isn't given or is in use.
    function _windowId(wanted) {
        const number = /^window-(\d+)$/.exec(wanted || "");
        if (number)
            _lastWindow = Math.max(_lastWindow, Number(number[1]));
        return wanted && !windows.some(w => w.windowId === wanted) ? wanted : "window-" + (++_lastWindow);
    }

    // The user is closing a pop-out window (DockWindow calls this from
    // onClosing, with its close event). The app may refuse, with popOutClosing.
    // Otherwise its panels go back to the main window, or close, by
    // windowClosePolicy; a panel that can't be closed always goes back.
    function windowClosing(win, close) {
        if (_quitting || windows.indexOf(win) < 0)
            return;
        const ids = Tree.panelIds(win.dockArea.root);
        const event = { window: win, panelIds: ids.slice(), accepted: true };
        mainArea.popOutClosing(event);
        if (!event.accepted) {
            if (close)
                close.accepted = false;
            return;
        }
        windows = windows.filter(w => w !== win);
        batch(() => {
            win.dockArea.mutate(() => null);
            for (const id of ids) {
                const p = panel(id);
                if (!p || (mainArea.windowClosePolicy === Dock.ClosePanels && p.closable))
                    continue;
                mainArea.mutate(root => Tree.placeByHint(root, id, hintFor(p, true)));
            }
        });
        // Destroy the window only after this event is finished: destroying an object
        // while one of its own signal handlers is running is unsafe.
        Qt.callLater(() => win.destroy());
    }

    // Pop-out windows close themselves once their last panel leaves.
    function scheduleCleanup() {
        Qt.callLater(_closeEmptyWindows);
    }

    // Closes every pop-out whose layout became empty.
    function _closeEmptyWindows() {
        const empty = windows.filter(w => !w.dockArea.root);
        if (!empty.length)
            return;
        windows = windows.filter(w => !!w.dockArea.root);
        empty.forEach(w => { w.visible = false; w.destroy(); });
    }

    // Closes these pop-outs, as part of a batch that has places for the panels
    // in them that stay open.
    function _closeWindows(list) {
        windows = windows.filter(w => list.indexOf(w) < 0);
        list.forEach(w => {
            w.dockArea.mutate(() => null);
            // The panels only leave at the end of the batch, so the window goes after it.
            Qt.callLater(() => { w.visible = false; w.destroy(); });
        });
    }

    // Where a window is and how big: x, y, width, height, and whether it is
    // maximized. The size is then the one it has when it isn't.
    function _geometryOf(win) {
        const g = win.visibility === Window.Windowed ? win : win.normalGeometry;
        return { x: g.x, y: g.y, width: g.width, height: g.height, maximized: win.visibility === Window.Maximized };
    }

    // Puts an open window where a saved layout has it.
    function _applyGeometry(win, g) {
        if (g.maximized) {
            win.normalGeometry = Qt.rect(g.x || 0, g.y || 0, g.width || 320, g.height || 240);
            win.showMaximized();
            return;
        }
        if (win.visibility !== Window.Windowed)
            win.showNormal();
        win.width = Math.round(Math.max(g.width || 0, 320));
        win.height = Math.round(Math.max(g.height || 0, 240));
        if (_canPlaceWindows && g.x !== undefined) {
            win.x = Math.round(g.x);
            win.y = Math.round(g.y);
        }
    }

    // The main window closed or the main area is going away: save, then close
    // every pop-out so nothing keeps the application running.
    function shutdown() {
        if (_quitting)
            return;
        saveNow();
        _quitting = true;
        _saveTimer.stop();
        const list = windows;
        windows = [];
        list.forEach(w => { w.visible = false; w.destroy(); });
    }

    // ---------------------------------------------------------------------
    //  Drag session. A drag is one platform drag-and-drop operation, started
    //  by DockArea.startDrag; every DockArea's DropArea reports into it.
    //
    //  The manager collects, during the drag: the panels (dragPanel, dragIds),
    //  the last place the pointer was seen (_track) and the accepted drop
    //  (_drop). Only when the platform says the drag is over (finishDrag) does
    //  it act.

    // `ids` (default: p alone) are the panels that move, p among them.
    function beginDrag(p, sourceArea, ids) {
        dragIds = ids || [p.panelId];
        console.debug(_log, "begin", dragIds.join(", "), "from", sourceArea.isMain ? "main window" : "pop-out");
        dragPanel = p;
        _drop = null;
        _track = null;
        activePanel = p;
        // A maximized group would hide the drop targets: restore it.
        sourceArea.maximizedStackId = "";
    }

    // Records where the pointer was last seen, (x, y) in window coordinates.
    function trackDrag(window, x, y) {
        _track = { window: window, x: x, y: y };
    }

    // An area accepted the drop on `target`; finishDrag() will carry it out.
    function proposeDrop(area, target) {
        console.debug(_log, "drop accepted:", target.kind, target.side || target.index, "in", area.isMain ? "main window" : "pop-out");
        _drop = { area: area, target: target };
    }

    // The drop landed somewhere that isn't a valid target: do nothing.
    function cancelDrop() {
        console.debug(_log, "drop refused (no valid target there)");
        _drop = { cancel: true };
    }

    // Called once the platform drag has ended. The layout is only changed
    // afterwards, from the event loop, never inside the drag loop itself.
    function finishDrag(dropAction) {
        // The debug log line: the decision and where the pointer was last seen.
        const p = dragPanel, ids = dragIds, drop = _drop, track = _track;
        console.debug(_log, "finished, action", dropAction, "last seen",
                      track ? Math.round(track.x) + "," + Math.round(track.y) + " in " + track.window.width + "x" + track.window.height : "nowhere",
                      "->", drop && drop.area ? "move" : (!drop && dropAction === Qt.IgnoreAction && _leftWindow(track) ? "tear off" : "cancel"));
        dragPanel = null;
        dragIds = [];
        _drop = null;
        _track = null;
        areas.forEach(a => a.clearDragState());
        if (!p)
            return;
        if (drop && drop.area) {
            // A drop was accepted: move the panels there, once the drag loop has finished.
            Qt.callLater(() => movePanels(ids, p.panelId, drop.area, drop.target));
            return;
        }
        // No window accepted the drop. Released outside every window means
        // "tear off"; anything else (Esc, an invalid spot) cancels. The
        // platform reports both the same way, so look at where the cursor
        // was last seen: near a window border means it left.
        if (!drop && dropAction === Qt.IgnoreAction && _leftWindow(track))
            Qt.callLater(() => popOutPanels(ids, p.panelId));
    }

    // Whether the last seen position was within 48 px of the window's border,
    // i.e. the pointer was on its way out of the window.
    function _leftWindow(t) {
        if (!t || !t.window)
            return false;
        const margin = 48;
        return t.x < margin || t.y < margin
            || t.x > t.window.width - margin || t.y > t.window.height - margin;
    }

    // ---------------------------------------------------------------------
    //  Persistence: saving and restoring the arrangement of every window

    // The whole arrangement as a plain object (see docs/docking.md):
    // { version, main: <tree>,
    //   windows: [{ id, x, y, width, height, maximized, layout }],
    //   closed: [ids of panels that are registered but not open] }.
    // `w => ({...})` returns an object literal; the parentheses stop the braces
    // being read as a function body.
    function saveLayout() {
        const open = {};
        areas.forEach(a => Tree.panelIds(a.root).forEach(id => { open[id] = true; }));
        return {
            version: 1,
            main: Tree.serialize(mainArea.root),
            windows: windows.map(w => Object.assign({ id: w.windowId }, _geometryOf(w),
                                                    { layout: Tree.serialize(w.dockArea.root) })),
            closed: panelOrder.filter(id => !open[id])
        };
    }

    // Restores a saved arrangement (an object, or a JSON string). Returns false,
    // and changes nothing, if the input can't be read. Forgiving by design:
    // unknown panels are dropped, panels new since the save are placed by their
    // hints, and a non-floatable panel is never put in a pop-out.
    //
    // A pop-out that is open and has the id of one in the state is that one: it
    // stays open and changes only what is in it, and its size and place. With
    // `options.keepGeometry` it keeps those too.
    function restoreLayout(state, options) {
        let s = state;
        if (typeof s === "string") {
            // `try { ... } catch (e) { ... }`: JSON.parse throws an error on bad text;
            // catch handles it instead of letting it stop the program.
            try {
                s = JSON.parse(s);
            } catch (e) {
                console.warn("Quilt: restoreLayout: invalid JSON:", e);
                return false;
            }
        }
        if (!s || s.version !== 1) {
            console.warn("Quilt: restoreLayout: unsupported layout");
            return false;
        }
        // Each panel may be placed only once: `claim(id)` says yes the first time
        // it sees a registered panel's id, and no after that (or for unknown ids).
        const claimed = {};
        const claim = id => {
            if (!panels[id] || claimed[id])
                return false;
            claimed[id] = true;
            return true;
        };
        let main = Tree.separateSolo(Tree.parse(s.main, claim), canShare);
        // The windows the state has, as { win, root }: one that is open, or a new one.
        const next = [];
        // `(s.windows || [])`: an absent list counts as empty.
        (s.windows || []).forEach(w => {
            const root = Tree.separateSolo(Tree.parse(w.layout, id => !!panels[id] && panels[id].floatable && claim(id)), canShare);
            if (!root)
                return;
            const open = windows.find(one => !!w.id && one.windowId === w.id && !next.some(n => n.win === one));
            const win = !mainArea.allowPopOut ? null : open || createWindow(w, w.id);
            if (open && win && !(options && options.keepGeometry))
                _applyGeometry(open, w);
            if (win)
                next.push({ win: win, root: root });
            else
                // No window could be created: un-claim its panels so they go to main below.
                Tree.panelIds(root).forEach(id => { delete claimed[id]; });
        });
        const closed = {};
        (s.closed || []).forEach(id => { closed[id] = true; });
        // Panels not mentioned anywhere (new since the save) are placed by hint.
        panelOrder.forEach(id => {
            if (!claimed[id] && !closed[id] && panels[id].openOnStart)
                main = Tree.placeByHint(main, id, hintFor(panels[id], false));
        });
        batch(() => {
            mainArea.mutate(() => main);
            next.forEach(n => n.win.dockArea.mutate(() => n.root));
            _closeWindows(windows.filter(w => !next.some(n => n.win === w)));
            // In the order of the state, so that saving gives the same state again.
            windows = next.map(n => n.win);
        });
        return true;
    }

    // Rebuilds the starting layout: DockArea.defaultLayout, then the panels'
    // area hints (centre panels first, so edge panels wrap around them).
    function resetLayout() {
        const claimed = {};
        const claim = id => {
            if (!panels[id] || claimed[id])
                return false;
            claimed[id] = true;
            return true;
        };
        // The default layout first (if any); each panel it mentions is claimed.
        let root = Tree.separateSolo(mainArea.defaultLayout ? Tree.parse(mainArea.defaultLayout, claim) : null, canShare);
        // Then every unclaimed panel, by hint: centre panels before edge panels.
        const centre = panelOrder.filter(id => panels[id].area === Dock.Center);
        const edges = panelOrder.filter(id => panels[id].area !== Dock.Center);
        centre.concat(edges).forEach(id => {
            if (!claimed[id] && panels[id].openOnStart)
                root = Tree.placeByHint(root, id, hintFor(panels[id], false));
        });
        batch(() => {
            mainArea.mutate(() => root);
            _closeWindows(windows);
        });
    }

    // Autosave, enabled by DockArea.autoSaveKey. The Settings object is only
    // created when used: QSettings needs the application's organization name
    // (or domain) and complains without one. Layouts are stored as JSON text
    // under the key, in the settings category "QuiltLayouts".
    property var _settings: null
    property Component _settingsComponent: Component {
        Settings { category: "QuiltLayouts" }
    }

    // The Settings object, created on first use.
    function _store() {
        if (!_settings)
            _settings = _settingsComponent.createObject(manager);
        return _settings;
    }

    // Saves 500 ms after the last change, so a burst of changes saves once.
    property Timer _saveTimer: Timer {
        interval: 500
        onTriggered: manager.saveNow()
    }

    // Writes the layout to settings right now (if autosave is on).
    function saveNow() {
        if (_quitting || !mainArea || !mainArea.autoSaveKey)
            return;
        _store().setValue(mainArea.autoSaveKey, JSON.stringify(saveLayout()));
        _store().sync();
    }

    // Restores the autosaved layout, if there is one. Returns whether it did.
    function loadSaved() {
        if (!mainArea.autoSaveKey)
            return false;
        const saved = _store().value(mainArea.autoSaveKey, "");
        return saved ? restoreLayout(String(saved)) : false;
    }

    // Every change restarts the save timer.
    onLayoutChanged: {
        if (!_quitting && mainArea && mainArea.autoSaveKey)
            _saveTimer.restart();
    }

    // Also save when the application is about to quit.
    property Connections _quitHook: Connections {
        target: Qt.application
        function onAboutToQuit() { manager.saveNow(); }
    }
}
