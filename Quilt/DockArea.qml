pragma ComponentBehavior: Bound
import QtQuick
// `import Quilt.Style` gives this file Theme, ThemeScope, Part and the other style types.
import Quilt.Style
// The layout engine (a plain JavaScript file), used below as Tree.xxx().
import "LayoutTree.js" as Tree

// A docking surface. Declare one in your main window and put DockPanels in it:
//
//     DockArea {
//         anchors.fill: parent
//         DockPanel { panelId: "viewport"; title: "Viewport"; Viewport { } }
//         DockPanel { panelId: "outliner"; title: "Outliner"; area: Dock.Left; Outliner { } }
//     }
//
// That first area is the *main* area: it owns the panels, the configuration
// below and the shared DockManager. Every pop-out window hosts a secondary
// DockArea that shares the same manager, so panels move freely between them.
//
// HOW IT WORKS, in brief:
//   - `root` holds this area's layout tree: plain JS objects from LayoutTree.js.
//   - Every change goes through mutate(fn): fn returns the new tree, and the
//     area then brings the screen up to date (_sync).
//   - `geometry` turns the tree into rectangles (Tree.computeLayout) whenever
//     the tree or the area's size changes.
//   - A Repeater creates one DockStack (a tab group on screen) per stack in
//     the tree; each DockStack positions itself from `geometry`.
//   - Panels are never created or destroyed here: _placePanels() moves each
//     DockPanel into its DockStack by changing its `parent`.
//   - Drags use the platform's drag-and-drop (Drag.Automatic on dragProxy),
//     and the DropAreas at the bottom receive them.
Item {
    // `id: area` lets every child below refer to this DockArea as `area`.
    id: area

    // The theme this control draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    // ---------------------------------------------------------------------
    //  Configuration (read from the main area)

    // `default property` means: objects declared directly inside a DockArea
    // (the DockPanels) are put in this list automatically.
    default property list<DockPanel> panels

    // Optional starting layout in LayoutTree's compact JSON form, e.g.
    // { row: [ { tabs: ["outliner"], size: 0.2 }, { tabs: ["viewport"] } ] }.
    // Panels it doesn't mention are placed by their `area` hint.
    property var defaultLayout: null

    // Docking's sizes and timings. A DockStyle's defaults come from the
    // area's theme; an app can override any of them (`style.gap: 1`) or
    // assign a new DockStyle. Colours are the theme's: put a ThemeScope on
    // the area, or on a panel, to change them.
    property DockStyle style: DockStyle { }
    Binding { target: area.style; property: "theme"; value: area.theme }

    // Creates pop-out windows. Defaults to DockWindow; supply your own
    // DockWindow { ... } to add menus, toolbars or a different title.
    property Component windowComponent: null

    property bool allowPopOut: true   // false: no pop-out windows at all
    property int windowClosePolicy: Dock.ReturnPanels   // what closing a pop-out does with its panels (see Dock.qml)

    // When set, the layout (including pop-out windows) is saved under this
    // key with QtCore Settings and restored on the next start.
    property string autoSaveKey: ""

    // ---------------------------------------------------------------------
    //  State

    // Shared with every area of this docking system. Only set it yourself
    // when writing a custom pop-out window (see DockWindow).
    property var manager: null
    // True for the main area (the one in the app's own window). `!!x` turns x
    // into true/false.
    readonly property bool isMain: !!manager && manager.mainArea === area
    // The panel the user last clicked in or switched to (any window).
    readonly property var activePanel: manager ? manager.activePanel : null

    // True from split drag activation until release or cancellation.
    readonly property bool resizing: _resizeState !== null
    // True while a panel that was pulled past its minimum (style.pullToClose)
    // springs back after the release.
    readonly property bool settling: pull.settling

    // Smallest size that fits every docked panel's minimum; bind your
    // window's minimumWidth/minimumHeight to these.
    readonly property real minimumWidth: _minimum.width
    readonly property real minimumHeight: _minimum.height

    // Titles of the visible tabs, e.g. for a window title.
    // A binding written as a block: it returns the visible tab titles joined
    // with " · ". `s => {...}` is an arrow function, called once per stack.
    readonly property string title: {
        return Tree.stacks(_tree(revision)).map(s => {
            const p = area.panel(s.current);
            return p ? p.title : s.current;
        }).join(" · ");
    }

    // How many tab groups and panels this area shows.
    readonly property int stackCount: Tree.stackIds(_tree(revision)).length
    readonly property int panelCount: Tree.panelIds(_tree(revision)).length

    // Main area: emitted after any change to any area's layout.
    // A `signal` is an event other code can react to. An app writes
    // `onLayoutChanged: ...` on its DockArea to run code after every change.
    signal layoutChanged()

    // Main area: a split line in any area was let go with panels pulled shut
    // (style.pullToClose), and they are about to close. `event` has
    //   panelIds   the panels, all that lie along the line
    //   side       which side of them gets the space ("left", "right", "top" or "bottom")
    //   accepted   set it to false to keep them open, or to close them yourself,
    //              with closePanels(panelIds, side), now or later
    // The layout has the sizes from before the drag by now, and panels that
    // stay open go back to their own.
    signal panelsPulledShut(event: var)

    // Main area: the user is closing a pop-out window. `event` has
    //   window     the window
    //   panelIds   the panels in it
    //   accepted   set it to false to keep the window open, or to close or move
    //              its panels yourself, now or later: it goes with its last one
    // Otherwise windowClosePolicy says what becomes of the panels.
    signal popOutClosing(event: var)

    // ---------------------------------------------------------------------
    //  API (forwards to the shared manager)
    //
    // Every area offers the same methods; they act on the whole docking system
    // (all windows), so they simply call the manager. `manager ? a : b` guards
    // against the moment before the manager exists.

    // The DockPanel with this id, or null.
    function panel(panelId) { return manager ? manager.panel(panelId) : null; }
    // Open a panel (if closed), make it the visible tab, raise its window.
    function openPanel(panelId) { if (manager) manager.openPanel(panelId); }
    // `side` (optional) says which neighbour gets the space: the one to the
    // "left", "right", "top" or "bottom" of its group.
    function closePanel(panelId, side) { if (manager) manager.closePanel(panelId, side); }
    // Several panels as one change.
    function closePanels(panelIds, side) { if (manager) manager.closePanels(panelIds, side); }
    // Move a panel into a new pop-out window; returns that window's DockArea.
    // `geometry` (optional) has any of x, y, width, height and maximized. What it
    // leaves out is as the panel was.
    function popOut(panelId, geometry) { return manager ? manager.popOut(panelId, geometry) : null; }
    // Maximize the panel's tab group within its window, or restore it.
    function toggleMaximized(panelId) { if (manager) manager.toggleMaximized(panelId); }
    // Save the whole arrangement (all windows) as a plain JS object; restore
    // one; or go back to defaultLayout plus the panels' hints. A pop-out that is
    // open and in the state stays open. With `options.keepGeometry` it also stays
    // where it is and as large.
    function saveLayout() { return manager ? manager.saveLayout() : null; }
    function restoreLayout(state, options) { return manager ? manager.restoreLayout(state, options) : false; }
    function resetLayout() { if (manager) manager.resetLayout(); }

    // Runs a function that changes the layouts of several areas, as one change
    // (see DockManager.batch).
    function batch(changes) { if (manager) manager.batch(changes); }

    // Brings the window this area is in to the front, the main window included,
    // and out of the taskbar if it was minimized. (On Wayland that takes a
    // compositor that lets applications activate their own windows, as most do.)
    function raiseWindow() {
        const w = Window.window;
        if (!w)
            return;
        if (w.visibility === Window.Minimized)
            w.visibility = _visibility;
        w.raise();
        w.requestActivate();
    }

    // Registers a panel created at runtime (e.g. with Component.createObject).
    // It opens unless `open` is false (default: the panel's openOnStart).
    function addPanel(p, open) {
        if (!manager || !manager.addPanel(p))
            return false;
        if (open === undefined ? p.openOnStart : open)
            manager.openPanel(p.panelId);
        return true;
    }

    // Closes and unregisters a panel. The panel object is not destroyed.
    // `side` as in closePanel().
    function removePanel(panelId, side) { if (manager) manager.removePanel(panelId, side); }

    // ---------------------------------------------------------------------
    //  Internals: the layout tree of this area and its rendering
    // (Names starting with _ are internal. Others here are used by DockStack,
    // SplitHandles and DockManager, but aren't meant for applications.)

    property var root: null                     // the layout tree (see LayoutTree.js); null when the area is empty
    property int revision: 0                    // bumped on every layout change
    property string maximizedStackId: ""        // id of the maximized stack, or "" when none is
    property bool _animate: false               // true for a moment after a change, so stacks animate to their new places
    property int _geometryRevision: 0           // bumped when sizes change without the structure changing (split drags)
    property var _stackItems: ({})              // stackId -> DockStack
    property var _placed: ({})                  // panelIds placed here last time
    property var _held: ({})                    // where the stacks were before the change that is being made
    property var _resizeState: null             // the split-line drag in progress (see beginResize)
    readonly property SplitPull _pull: pull     // a panel being pulled shut by that drag
    property var _target: null                  // current drop target while dragging
    property bool _dragOver: false              // a panel drag is over this area
    property int _visibility: Window.Windowed   // how the window shows when it isn't minimized or hidden
    Window.onVisibilityChanged: {
        const now = Window.visibility;
        if (now !== Window.Minimized && now !== Window.Hidden)
            _visibility = now;
    }

    // A panel's size limits, in the shape LayoutTree's functions expect.
    function _constraints(panelId) {
        const p = panel(panelId);
        return p ? { minimumWidth: p.minimumWidth, minimumHeight: p.minimumHeight,
                     maximumWidth: p.maximumWidth, maximumHeight: p.maximumHeight } : null;
    }

    // The options LayoutTree's layout functions take.
    function _options() {
        return { gap: style.gap, margin: style.margin, tabHeight: style.tabHeight,
                 hideSingleTabs: style.hideSingleTabs, constraints: _constraints };
    }

    // Where everything is: Tree.computeLayout's result for this area's size.
    // Re-evaluated when the tree changes (revision), when a split line moves
    // (_geometryRevision), or when the area resizes (width, height).
    readonly property var geometry: {
        const o = _options();
        o.maximized = maximizedStackId;
        o.squeeze = pull.squeeze;
        return Tree.computeLayout(_tree(revision + _geometryRevision), width, height, o);
    }

    // The smallest size the layout fits in; feeds minimumWidth/minimumHeight.
    readonly property var _minimum: Tree.minimumSize(_tree(revision), _options())

    // The tree is plain JS data, so bindings can't see it change. They read
    // it through this, passing a revision counter as the dependency.
    //
    // How that works: a QML binding re-runs when a property it *read* changes.
    // Writing `_tree(revision)` reads `revision`, so the binding re-runs every
    // time mutate() bumps revision, even though `rev` itself is never used.
    function _tree(rev) {
        return root;
    }

    // Replaces the tree with fn(tree) and brings the view up to date.
    // Geometry changes animate unless `animate` is false. This is the ONLY way
    // the tree changes, so everything that must follow a change is done here,
    // or in _letGo().
    function mutate(fn, animate) {
        // Until its panels are somewhere else, a stack that goes is still there. They
        // would notice if it wasn't, and be hidden and shown again.
        if (!Object.keys(_held).length)
            _held = geometry.rects;
        root = fn(root);
        // A maximized group that no longer exists can't stay maximized.
        if (maximizedStackId && !Tree.findStack(root, maximizedStackId))
            maximizedStackId = "";
        // Turn animations on for one animation's length (see animationTimer).
        if (animate !== false && style.animationDuration > 0) {
            _animate = true;
            animationTimer.restart();
        }
        // Bumping revision re-runs every binding that reads _tree(revision).
        revision += 1;
        _sync();
        if (!manager)
            return;
        // An emptied pop-out window closes itself (the manager does it shortly).
        if (!isMain && !root)
            manager.scheduleCleanup();
        // This calls _letGo(), now or at the end of a batch.
        manager.changed(area);
    }

    // Makes a panel the visible tab of its group, and the active panel.
    function setCurrent(panelId) {
        const s = Tree.findStackOf(root, panelId);
        if (!s)
            return;
        if (s.current !== panelId)
            // `r => { ...; return r; }`: change the stack in place, keep the same root.
            mutate(r => { s.current = panelId; return r; }, false);
        if (manager)
            manager.activePanel = panel(panelId);
    }

    // A fresh snapshot of one stack, for DockStack's bindings. `rev` is unused;
    // like _tree(rev), passing the revision makes the binding re-run on changes.
    function stackInfo(stackId, rev) {
        const s = Tree.findStack(root, stackId);
        return s ? { panels: s.panels.slice(), current: s.current } : null;
    }

    // The lines a stack draws where it touches the ones to its left and above
    // (see LayoutTree.dividers). `rev` is unused, as in stackInfo().
    function dividers(stackId, rev) {
        return Tree.dividers(geometry, stackId, style.tabHeight, _stackColors);
    }

    // The colours a stack shows, for dividers(): its tab strip is the panel
    // colour of its current panel's theme, and the content below it that
    // panel's own `background` over it (Qt.tint allows for a see-through one).
    function _stackColors(stackId) {
        const s = Tree.findStack(root, stackId);
        const p = s ? panel(s.current) : null;
        const surface = (p ? p.theme : theme).palette.surface;
        const content = String(p ? Qt.tint(surface, p.background) : surface);
        // With no strip, the content colour reaches the very top.
        return { strip: style.hideSingleTabs && s && s.panels.length === 1 ? content : String(surface), content: content };
    }

    // Rough geometry of a panel, used to size (and, where allowed, place) a
    // pop-out window where the panel was.
    function panelGeometry(panelId) {
        const s = Tree.findStackOf(root, panelId);
        const r = s ? geometry.rects[s.id] : null;
        if (!r)
            return null;
        // mapToGlobal converts area coordinates to screen coordinates.
        const g = mapToGlobal(r.x, r.y);
        return { x: g.x + 32, y: g.y + 32, width: r.width, height: r.height };
    }

    // Brings the stack items in line with the tree, in two halves: _sync() makes
    // what is new and moves panels in, and _letGo() drops what is gone. Between
    // the two another area can take a panel over (see DockManager.batch).
    // `stackModel` (a ListModel) lists the stack ids the Repeater should show; it
    // is changed by id (only additions and removals), so existing DockStacks are
    // kept, not rebuilt.
    function _sync() {
        const have = {};
        for (let i = 0; i < stackModel.count; ++i)
            have[stackModel.get(i).stackId] = true;
        // New stacks first, then move panels in. Old stacks go last, so a panel
        // is never left inside a delegate that is being destroyed.
        Tree.stackIds(root).forEach(id => { if (!have[id]) stackModel.append({ stackId: id }); });
        _placePanels();
    }

    // Moves every panel into the DockStack that should show it.
    function _placePanels() {
        const now = {};
        Tree.stacks(root).forEach(s => {
            const item = _stackItems[s.id];
            if (!item)
                return;
            s.panels.forEach(pid => {
                const p = panel(pid);
                if (!p)
                    return;
                now[pid] = true;
                // Only re-parent when it changed. Re-parenting moves the item, with all its
                // state, into its new place; nothing is recreated. Anchors are cleared first
                // so the panel isn't briefly anchored to an item it is no longer inside.
                if (p.parent !== item.contentHost) {
                    p.anchors.fill = undefined;
                    p.parent = item.contentHost;
                    p.anchors.fill = item.contentHost;
                }
                // Internal bookkeeping on the panel: where it is and whether it shows.
                p._area = area;
                p._stackId = s.id;
                p._current = pid === s.current;
                // Only the current tab of a group is visible.
                p.visible = p._current;
            });
        });
        // The ones that left are still in here until _letGo().
        _placed = Object.assign({}, _placed, now);
    }

    // Parks the panels that left this area (see DockManager.parkPanel) and drops
    // the stacks that are gone.
    function _letGo() {
        const here = {};
        Tree.panelIds(root).forEach(id => { here[id] = true; });
        // If another area took a panel, its _area says so. Otherwise it was closed.
        // `for (const pid in obj)` loops over an object's keys.
        for (const pid in _placed) {
            const p = panel(pid);
            if (!here[pid] && p && p._area === area)
                manager.parkPanel(p);
        }
        _placed = here;
        const want = {};
        Tree.stackIds(root).forEach(id => { want[id] = true; });
        for (let i = stackModel.count - 1; i >= 0; --i)
            if (!want[stackModel.get(i).stackId])
                stackModel.remove(i);
        _held = {};
    }

    // ---- split handles (the gaps between panels, dragged to resize) ----
    //
    // Handles that continue each other in a straight line move together (see
    // LayoutTree "Lines of split handles"). `independent` (Ctrl) moves only
    // the segment under the cursor and turns snapping off. SplitHandles.qml
    // handles the pointer and calls these functions.

    // The handle under (x, y), or "".
    function handleAt(x, y) {
        return Tree.handleAt(geometry, x, y, style.handleGrabSize);
    }

    // Rects to highlight for a hover at (x, y) over handle `key`.
    function handleHighlight(key, independent, x, y) {
        const h = key ? geometry.handles[key] : null;
        if (!h)
            return [];
        if (independent)
            return [Tree.segmentAt(root, geometry, key, h.horizontal ? y : x)];
        return Tree.linkedHandles(geometry, key, { gap: style.gap }).map(k => geometry.handles[k]);
    }

    // Starts dragging the handle line at (x, y). Returns false if there is
    // no handle there.
    function beginResize(x, y, independent) {
        let key = handleAt(x, y);
        if (!key)
            return false;
        // A panel that is still springing back is there at once.
        pull.stop();
        // Ctrl-drag: first re-shape the tree so the segment under the pointer is a
        // handle of its own (if it is part of a longer one), then find it again.
        if (independent) {
            const isolated = Tree.isolateSegment(root, geometry, key);
            if (isolated) {
                mutate(() => isolated, false);
                key = handleAt(x, y);
            }
        }
        // The handles to move: one (Ctrl) or the whole line.
        const keys = independent ? [key] : Tree.linkedHandles(geometry, key, { gap: style.gap });
        const opts = _options();
        // One resize state per handle, recording where things were at the start.
        const states = keys.map(k => {
            const h = geometry.handles[k];
            return Tree.beginResize(root, geometry, h.splitId, h.index, opts);
        }).filter(st => !!st);
        if (!states.length)
            return false;
        const h = geometry.handles[key];
        // Everything the drag needs on each move: what moves, which way, where the
        // line started, and which nearby lines it could snap onto.
        _resizeState = {
            keys: keys,
            states: states,
            horizontal: h.horizontal,
            origin: h.horizontal ? h.x + h.width / 2 : h.y + h.height / 2,
            candidates: Tree.snapCandidates(geometry, keys, { gap: style.gap }),
            snapKey: ""
        };
        pull.start(states, h.horizontal, independent);
        return true;
    }

    // `translation` is how far the pointer moved since the press. With
    // `snap`, the line jumps onto a handle it is about to continue.
    function resize(translation, snap) {
        const r = _resizeState;
        if (!r)
            return;
        // The distance the whole line may move, then the pointer's distance clamped
        // to it.
        const range = Tree.lineRange(r.states);
        const pointer = r.horizontal ? translation.x : translation.y;
        let d = Math.min(range[1], Math.max(range[0], pointer));
        r.snapKey = "";
        // Snapping: if a candidate line is within snapDistance pixels, jump onto it.
        // Not while a panel is being pulled shut, which starts at its minimum.
        if (snap && !pull.isPast(pointer, range)) {
            const raw = d;
            let best = style.snapDistance + 0.001;
            r.candidates.forEach(c => {
                const to = c.pos - r.origin;
                if (Math.abs(to - raw) < best && to >= range[0] && to <= range[1]) {
                    best = Math.abs(to - raw);
                    d = to;
                    r.snapKey = c.key;
                }
            });
        }
        // Apply the move to every handle of the line, then refresh `geometry`.
        Tree.applyLineResize(r.states, d);
        _geometryRevision += 1;
        pull.follow(pointer, range, d);
    }

    // The split-line drag ended: tell the manager, so autosave notices. If it
    // pulled a panel shut, that closes once it is certain that the drag wasn't
    // interrupted (cancelResize), and the drag counts as going on until then.
    function endResize() {
        if (pull.shut) {
            Qt.callLater(_closePulled);
            return;
        }
        pull.settle();
        _resizeState = null;
        if (manager)
            manager.layoutChanged();
    }

    // The drag was taken away instead of released. That closes nothing.
    function cancelResize() {
        if (_resizeState && pull.shut)
            _closePulled(true);
    }

    // Closes the panels that were pulled shut, or puts them back.
    function _closePulled(cancelled) {
        const r = _resizeState;
        if (!r || !pull.shut)
            return;
        const side = pull.side, stacks = pull.stackIds, open = Tree.panelIds(root);
        const ids = pull.panelIds.filter(id => open.includes(id));
        // Undoing the close should give the panels the size they had, not their minimum.
        r.states.forEach(Tree.restoreResize);
        _geometryRevision += 1;
        // (Hidden or disabled, the area loses the pointer without being told why.)
        if (ids.length && manager && cancelled !== true && visible && enabled) {
            const event = { panelIds: ids.slice(), side: side, accepted: true };
            manager.mainArea.panelsPulledShut(event);
            if (event.accepted)
                manager.closePanels(ids, side);
        }
        // If any are still here they spring back to that size.
        if (stacks.some(id => !!Tree.findStack(root, id)))
            pull.settle(r.states[0][pull.afterLine ? "b" : "a"]);
        else
            pull.stop();
        _resizeState = null;
        if (manager)
            manager.layoutChanged();
    }

    // ---- drag and drop of panels ----
    //
    // The sequence:
    //   1. A tab starts a drag: startDrag() -> manager.beginDrag(), and
    //      dragProxy's Drag.active = true starts the platform drag loop.
    //   2. While it moves, the DropArea below calls dragMoved(), which asks
    //      Tree.hitTest() what a drop here would do and shows a preview.
    //   3. On release over an area, dropped() hands the target to the manager.
    //   4. When the platform drag ends, dragProxy's onDragFinished calls
    //      manager.finishDrag(), which moves the panel (or tears it off).
    // ---- drag and drop ----

    // Starts the platform drag for a panel; returns when the drag is over.
    // `ids` (default: the panel alone) are the panels that move with it.
    // Ignore if there is no panel, it can't move, or a drag is already running.
    function startDrag(p, imageUrl, hotSpot, ids) {
        if (!manager || !p || !p.movable || manager.dragPanel)
            return;
        manager.beginDrag(p, area, ids);
        // What the drag carries: the panel's id, under a Quilt-specific type, so
        // only Quilt's DropAreas (keys: [...]) react to it.
        dragProxy.Drag.mimeData = { "application/x-quilt-panel": p.panelId };
        // The picture under the pointer (a snapshot of the panel, from DockStack).
        dragProxy.Drag.imageSource = imageUrl || "";
        dragProxy.Drag.hotSpot = hotSpot || Qt.point(0, 0);
        // Starting the drag. With Drag.Automatic this hands control to the
        // platform's drag loop until the drag ends.
        dragProxy.Drag.active = true;
    }

    // Whether this drag is ours: a panel drag of this docking system (and not,
    // say, of a second copy of the app, which would have its own manager).
    function _ownsDrag(drag) {
        return !!manager && !!manager.dragPanel
            && (!drag.source || drag.source.quiltManager === manager);
    }

    // The drag moved to (x, y) in this area's coordinates.
    function dragMoved(x, y) {
        const p = manager ? manager.dragPanel : null;
        if (!p)
            return;
        const ids = manager.dragIds;
        // Tell the manager where the pointer was last seen, in window coordinates;
        // on release it uses this to tell "dropped outside" from "cancelled".
        const w = Window.window;
        if (w) {
            const pt = mapToItem(null, x, y);
            manager.trackDrag(w, pt.x, pt.y);
        }
        _dragOver = true;
        let t = Tree.hitTest(root, geometry, width, height, x, y, {
            tabHeight: style.tabHeight,
            hideSingleTabs: style.hideSingleTabs,
            indicatorSize: style.dropIndicatorSize,
            indicatorInset: 8,
            edgeFraction: p.areaSize,
            tabIndexAt: (id, lx) => _stackItems[id] ? _stackItems[id].tabIndexAt(lx) : -1,
            canTab: id => ids.every(pid => Tree.canJoin(Tree.findStack(root, id), pid, manager.canShare))
        });
        if (t === null)
            return;                             // over a gap: keep the current target
        // A non-floatable panel can't land in a pop-out window, and a drop that
        // would change nothing shows no target.
        if (!ids.every(pid => manager.canEnter(pid, area)) || Tree.isNoop(root, ids, t))
            t = null;
        _target = t;
    }

    // The drag was released over this area. Returns whether it was accepted.
    function dropped() {
        const t = _target;
        clearDragState();
        if (!manager || !manager.dragPanel)
            return false;
        if (!t) {
            manager.cancelDrop();
            return false;
        }
        manager.proposeDrop(area, t);
        return true;
    }

    // The drag left this area (or ended): hide the preview and edge markers.
    function clearDragState() {
        _target = null;
        _dragOver = false;
    }

    // The rectangle to draw the drop preview in, or null. Over a tab bar it is
    // a thin vertical bar at the insertion point; otherwise the target's rect.
    readonly property var _previewRect: {
        const t = _target;
        if (!t)
            return null;
        if (t.kind === "tab" && t.inTabBar) {
            const s = _stackItems[t.stackId];
            const r = t.rect;
            const x = s ? s.tabInsertX(t.index) : 0;
            return { x: r.x + x - 2, y: r.y + 4, width: 4, height: style.tabHeight - 8 };
        }
        return t.rect;
    }

    // ---------------------------------------------------------------------
    //  Lifecycle

    // Runs once this DockArea has been created. The first area in an app has no
    // manager yet: it creates one (becoming the main area), registers its
    // declared panels, and loads the saved layout (or the default one). A
    // pop-out's area is given the manager and only registers itself.
    Component.onCompleted: {
        if (manager) {
            manager.registerArea(area);
            return;
        }
        // `createObject(parent, props)` builds a DockManager from the Component
        // declared below, setting its mainArea to this area.
        manager = managerComponent.createObject(area, { mainArea: area });
        manager.registerArea(area);
        for (let i = 0; i < panels.length; ++i)
            manager.addPanel(panels[i]);
        if (!manager.loadSaved())
            manager.resetLayout();
    }

    // Runs just before this area is destroyed.
    Component.onDestruction: {
        if (!manager)
            return;
        if (isMain)
            manager.shutdown();
        manager.unregisterArea(area);
    }

    // Called after the main window's close request: if the window really closed
    // (nobody cancelled it), shut docking down so pop-outs close and the app can
    // quit.
    function _mainWindowClosed() {
        const w = Window.window;
        if (manager && (!w || !w.visible))
            manager.shutdown();
    }

    // `Connections` listens to signals of another object (`target`). Here:
    // the main window's `closing` signal. `area.Window.window` is the window
    // this item is in (an *attached property*: Window.xxx is available on every
    // item). For a secondary area, target is null and nothing is listened to.
    Connections {
        target: area.isMain ? area.Window.window : null
        function onClosing() { Qt.callLater(area._mainWindowClosed); }
    }

    // Pass the manager's layoutChanged signal on as this area's own.
    Connections {
        target: area.isMain ? area.manager : null
        function onLayoutChanged() { area.layoutChanged(); }
    }

    // A Component is a template: nothing is created until createObject().
    Component {
        id: managerComponent
        DockManager { }
    }

    // Turns the stacks' move animations off again after one animation's length.
    Timer {
        id: animationTimer
        interval: area.style.animationDuration + 50
        onTriggered: area._animate = false
    }

    // ---------------------------------------------------------------------
    //  Visuals (declared in drawing order: later children are drawn on top,
    //  unless `z` says otherwise)

    // The background, visible in the gaps between panels (Part.Canvas).
    Part {
        anchors.fill: parent
        kind: Part.Canvas
        theme: area.theme
    }

    // A hint shown when the area is empty. qsTr() marks text for translation.
    Text {
        anchors.centerIn: parent
        visible: area.root === null
        text: area._dragOver ? qsTr("Drop to dock here") : qsTr("No panels open")
        color: area.theme.palette.textTertiary
        font.family: area.theme.type.fontFamilyTitle
        font.pixelSize: area.theme.type.fontSize
        renderType: area.theme.type.textRenderType
    }

    // One DockStack per stack id in stackModel. The Repeater creates a delegate
    // for each model entry, and destroys it when the entry is removed.
    Repeater {
        model: ListModel { id: stackModel }
        delegate: DockStack {
            area: area
        }
        // Keep a map from stack id to its DockStack item, for lookups by id.
        onItemAdded: (index, item) => { area._stackItems[(item as DockStack).stackId] = item; }
        onItemRemoved: (index, item) => {
            const id = (item as DockStack).stackId;
            if (area._stackItems[id] === item)
                delete area._stackItems[id];
        }
    }

    // What a split line does to a panel when it is pulled past its minimum.
    SplitPull {
        id: pull
        area: area
        anchors.fill: parent
        z: 1
    }

    // One item that handles every split line of this area (see SplitHandles.qml).
    SplitHandles {
        area: area
        anchors.fill: parent
        z: 2
    }

    // Drop preview: where the dragged panel will land.
    // When a new target appears while the preview is already visible, it glides
    // from the old rectangle to the new one; when it first appears, it fades in
    // in place (the `fade` Behavior is only enabled once it is visible).
    Part {
        id: preview
        readonly property var r: area._previewRect
        property var shown: ({ x: 0, y: 0, width: 0, height: 0 })
        onRChanged: {
            if (r) {
                fade.enabled = preview.opacity > 0;
                shown = r;
            }
        }
        z: 10
        x: shown.x
        y: shown.y
        width: shown.width
        height: shown.height
        radius: area.style.radius
        kind: Part.DropIndicator
        theme: area.theme
        opacity: r ? 1 : 0
        visible: opacity > 0
        // A `Behavior on x` animates every change of x instead of jumping.
        Behavior on opacity { NumberAnimation { duration: area.theme.motion.durationFast } }
        Behavior on x { id: fade; NumberAnimation { duration: area.theme.motion.durationFast; easing.type: area.style.easing } }
        Behavior on y { enabled: fade.enabled; NumberAnimation { duration: area.theme.motion.durationFast; easing.type: area.style.easing } }
        Behavior on width { enabled: fade.enabled; NumberAnimation { duration: area.theme.motion.durationFast; easing.type: area.style.easing } }
        Behavior on height { enabled: fade.enabled; NumberAnimation { duration: area.theme.motion.durationFast; easing.type: area.style.easing } }
    }

    // "Dock along the whole edge" indicators, shown while a drag is over us.
    Repeater {
        model: ["left", "right", "top", "bottom"]
        delegate: Rectangle {
            id: indicator
            required property string modelData
            readonly property var r: Tree.edgeIndicators(area.width, area.height, area.style.dropIndicatorSize, 8)[modelData]
            readonly property bool hot: !!area._target && area._target.kind === "edge" && area._target.side === modelData
            readonly property bool vertical: modelData === "left" || modelData === "right"
            z: 11
            visible: area._dragOver && area.root !== null
            x: r.x
            y: r.y
            width: r.width
            height: r.height
            radius: area.theme.metrics.controlRadius * 1.5
            color: hot ? area.theme.palette.accent : area.theme.palette.surface
            border.width: 1
            border.color: hot ? area.theme.palette.accent : area.theme.palette.border

            // A bar on the matching side of the square shows the edge.
            Rectangle {
                readonly property real inset: 7
                x: indicator.modelData === "right" ? indicator.width - inset - width : inset
                y: indicator.modelData === "bottom" ? indicator.height - inset - height : inset
                width: indicator.vertical ? indicator.width * 0.3 : indicator.width - 2 * inset
                height: indicator.vertical ? indicator.height - 2 * inset : indicator.height * 0.3
                radius: area.theme.metrics.controlRadius / 2
                color: indicator.hot ? area.theme.palette.surface : area.theme.palette.accent
            }
        }
    }

    // Receives panel drags over this area. `keys` filters by the drag's data
    // type. The `drag => {...}` handlers receive the drag event as a parameter.
    DropArea {
        anchors.fill: parent
        keys: ["application/x-quilt-panel"]
        onEntered: drag => {
            // Not our drag: refuse it, so this area shows no preview.
            if (!area._ownsDrag(drag)) {
                drag.accepted = false;
                return;
            }
            area.dragMoved(drag.x, drag.y);
        }
        onPositionChanged: drag => area.dragMoved(drag.x, drag.y)
        onExited: area.clearDragState()
        onDropped: drop => {
            if (area.dropped())
                // Accepting the drop tells the platform the drag succeeded (a move).
                drop.accept(Qt.MoveAction);
            else
                drop.accepted = false;
        }
    }

    // Covers the rest of the window (toolbars, menus) beneath everything
    // else, so a release there counts as "cancel", not "torn off".
    DropArea {
        parent: area.Window.contentItem
        anchors.fill: parent
        z: -1
        keys: ["application/x-quilt-panel"]
        onEntered: drag => {
            if (!area._ownsDrag(drag)) {
                drag.accepted = false;
                return;
            }
            area.manager.trackDrag(area.Window.window, drag.x, drag.y);
        }
        onPositionChanged: drag => {
            if (area.manager)
                area.manager.trackDrag(area.Window.window, drag.x, drag.y);
        }
        onDropped: drop => {
            if (area.manager)
                area.manager.cancelDrop();
            drop.accepted = false;
        }
    }

    // Runs the platform drag. It lives as long as the area, so rebuilding
    // tabs never destroys the object that owns an active drag.
    // `Drag.xxx` are *attached properties*: they make this plain Item the
    // source of a drag. Drag.Automatic means a real platform drag (the only
    // kind that can cross windows on Wayland).
    Item {
        id: dragProxy
        // How DropAreas recognise drags from this docking system (_ownsDrag).
        readonly property var quiltManager: area.manager
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.MoveAction
        Drag.proposedAction: Qt.MoveAction
        // Called by the platform when the drag is over, with what happened:
        // Qt.MoveAction (dropped on a target) or Qt.IgnoreAction (cancelled, or
        // dropped where nobody accepted it).
        Drag.onDragFinished: dropAction => {
            if (area.manager)
                area.manager.finishDrag(dropAction);
        }
    }
}
