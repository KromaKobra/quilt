import QtQuick
import QtQuick.Controls
import QtTest
import Quilt
import Quilt.Style
import Quilt.Themes.Quilt
import "../Quilt/LayoutTree.js" as Tree

// Integration tests: real DockAreas, panels and pop-out windows, rendered
// with the offscreen platform. The platform drag-and-drop loop can't run
// headless, so drag tests drive the same entry points the DropAreas call.
//
// HOW THIS FILE WORKS (Qt Quick Test; see CONTRIBUTING.md)
//   - The root item is the test's window content.
//   - Each `Component { id: ... }` is a template for the thing under test;
//     every test creates a fresh one with make() / createTemporaryObject().
//   - The `TestCase` runs every function whose name starts with test_, one
//     after another, once the window is shown (`when: windowShown`). Inside
//     them, mousePress/mouseMove/keyClick simulate a user, and compare(),
//     verify(), tryCompare() and tryVerify() check the results (the try*
//     forms wait for something that happens a little later).
Item {
    id: root
    width: 1200
    height: 800

    // Quilt has no theme of its own; these tests run under the Quilt theme.
    QuiltSpec { id: quilt }
    Component.onCompleted: Theme.spec = quilt

    Component {
        id: dockComponent
        DockArea {
            anchors.fill: parent
            style.animationDuration: 0

            DockPanel {
                panelId: "viewport"; title: "Viewport"
                TextInput { anchors.fill: parent; text: "" }
            }
            DockPanel { panelId: "uv"; title: "UV" }
            DockPanel { panelId: "outliner"; title: "Outliner"; area: Dock.Left; areaSize: 0.2; minimumWidth: 150 }
            DockPanel {
                panelId: "inspector"; title: "Inspector"; area: Dock.Right; areaSize: 0.25
                Button { property int clicks: 0; text: "Apply"; onClicked: clicks += 1 }
            }
            DockPanel { panelId: "pinned"; title: "Pinned"; area: Dock.Right; movable: false; floatable: false; closable: false }
            DockPanel { panelId: "timeline"; title: "Timeline"; area: Dock.Bottom; areaSize: 0.25 }
            DockPanel { panelId: "hidden"; title: "Hidden"; openOnStart: false }
        }
    }

    Component {
        id: lateComponent
        DockPanel { title: "Late" }
    }

    Component { id: spyComponent; SignalSpy { } }

    // A pop-out window with a theme of its own.
    Component {
        id: themedWindow
        DockWindow { ThemeScope.overrides: ({ surface: "#654321" }) }
    }

    // Four plain panels for split-line tests, plus a non-tabbable one.
    Component {
        id: gridComponent
        DockArea {
            anchors.fill: parent
            style.animationDuration: 0
            style.gap: 4                        // the pixel positions below assume it
            DockPanel { panelId: "a"; title: "A" }
            DockPanel { panelId: "b"; title: "B" }
            DockPanel { panelId: "c"; title: "C" }
            DockPanel { panelId: "d"; title: "D" }
            DockPanel { panelId: "tools"; title: "Tools"; area: Dock.Left; tabbable: false; openOnStart: false }
        }
    }

    // Takes a drag away from whatever has it.
    DragHandler {
        id: thief
        enabled: false
        target: null
        dragThreshold: 300
        grabPermissions: PointerHandler.CanTakeOverFromAnything
    }

    // The tests. `name` prefixes every result line (Name::test_function).
    TestCase {
        id: test
        name: "DockArea"
        when: windowShown

        property var area: null

        // Runs before every test function.
        function init() {
            area = createTemporaryObject(dockComponent, root);
            verify(area);
            verify(area.isMain);
        }

        function cleanup() {
            Theme.reduceMotion = false;
        }

        // A tree as short text, e.g. "row(tabs[a*],tabs[b*])" (* marks the
        // current tab): easy to compare in an assertion.
        function shape(node) {
            if (!node)
                return "null";
            if (node.type === "tabs")
                return "tabs[" + node.panels.map(p => p === node.current ? p + "*" : p).join(",") + "]";
            return node.type + "(" + node.children.map(shape).join(",") + ")";
        }

        // The stack holding a panel in area `a`, and that stack's rectangle.
        function stackOf(panelId, a) {
            return Tree.findStackOf((a || area).root, panelId);
        }

        function stackRect(panelId, a) {
            const ar = a || area;
            return ar.geometry.rects[stackOf(panelId, ar).id];
        }

        // ---- placement -------------------------------------------------------

        function test_initial_layout_from_hints() {
            compare(shape(area.root),
                    "column(row(tabs[outliner*],tabs[viewport*,uv],tabs[inspector*,pinned]),tabs[timeline*])");
            const r = stackRect("outliner");
            compare(r.width, Math.round(0.2 * (1200 - 2 * area.style.gap)));
            verify(!area.panel("hidden").isOpen);
        }

        function test_panels_are_parented_into_their_stacks() {
            const vp = area.panel("viewport"), uv = area.panel("uv");
            verify(vp.isOpen && vp.isCurrent && vp.visible);
            verify(uv.isOpen && !uv.isCurrent && !uv.visible);
            compare(vp.parent, area._stackItems[stackOf("viewport").id].contentHost);
            compare(vp.parent, uv.parent);
            compare(vp.dockArea, area);
            verify(vp.width > 0 && vp.height > 0);
            compare(vp.Window.window, root.Window.window);
        }

        function test_default_layout_property() {
            const a = createTemporaryObject(dockComponent, root, {
                defaultLayout: { row: [ { tabs: ["timeline", "outliner"], size: 0.3 }, { tabs: ["viewport"] } ] }
            });
            // The panels it doesn't mention still get placed by their hints.
            compare(shape(a.root), "row(tabs[timeline*,outliner],tabs[viewport*,uv],tabs[inspector*,pinned])");
        }

        function test_single_strip_geometry_input_and_focus() {
            const left = area.panel("outliner");
            const main = area.panel("viewport");
            const stack = area._stackItems[stackOf("viewport").id];
            const bar = area.style.tabHeight;
            const initial = JSON.stringify(area.saveLayout());
            const minimum = area.minimumHeight;
            compare(left.parent.y, bar);
            area.style.hideSingleTabs = true;
            compare(left.parent.y, 0);
            compare(left.height, stackRect("outliner").height);
            compare(main.parent.y, bar);
            compare(area.minimumHeight, minimum - bar); // the timeline below the row
            mouseClick(left, 20, 10, Qt.MiddleButton);
            verify(left.isOpen);
            area.style.hideSingleTabs = false;
            compare(JSON.stringify(area.saveLayout()), initial);
            compare(left.parent.y, bar);
            area.style.hideSingleTabs = true;
            const strip = stack.children.find(c => c.activeFocusOnTab);
            verify(strip);
            root.Window.window.requestActivate();
            tryVerify(() => root.Window.window.active);
            strip.forceActiveFocus();
            keyClick(Qt.Key_Right);
            verify(area.panel("uv").isCurrent);
            keyClick(Qt.Key_Left);
            verify(main.isCurrent);
            verify(strip.activeFocus);
            area.closePanel("uv");
            compare(main.parent.y, 0);
            verify(!strip.visible && !strip.activeFocusOnTab);
            verify(main.activeFocus);
            area.openPanel("uv");
            compare(main.parent.y, bar);
            verify(strip.visible && strip.activeFocusOnTab);
        }

        function test_hidden_strip_is_a_split_target() {
            area.style.hideSingleTabs = true;
            const r = stackRect("outliner");
            const m = area.manager;
            m.beginDrag(area.panel("uv"), area);
            area.dragMoved(r.x + r.width / 2, r.y + 8);
            compare(area._target.kind, "split");
            compare(area._target.side, "top");
            area.style.hideSingleTabs = false;
            area.dragMoved(r.x + r.width / 2, r.y + 8);
            compare(area._target.kind, "tab");
            verify(area._target.inTabBar);
            m.cancelDrop();
            m.finishDrag(Qt.IgnoreAction);
        }

        function test_maximize_can_be_disabled_without_disabling_resize() {
            area.style.allowMaximize = false;
            area.toggleMaximized("viewport");
            compare(area.geometry.stackIds.length, 4);
            const h = area.geometry.handles[area.root.children[0].id + ":0"];
            verify(area.beginResize(h.x + h.width / 2, h.y + 40, false));
            verify(area.resizing);
            area.endResize();
            verify(!area.resizing);
        }

        // ---- interaction -----------------------------------------------------

        function test_clicking_a_tab_makes_it_current() {
            const s = area._stackItems[stackOf("viewport").id];
            mouseClick(s, s.tabInsertX(1) + 12, area.style.tabHeight / 2);
            const st = stackOf("uv");
            compare(st.current, "uv");
            verify(area.panel("uv").visible);
            verify(!area.panel("viewport").visible);
            compare(area.activePanel, area.panel("uv"));
        }

        function test_tab_menu_is_made_on_first_use() {
            const s = area._stackItems[stackOf("viewport").id];
            compare(s._tabMenu, null);                  // nothing until it's asked for
            mouseClick(s, s.tabInsertX(1) + 12, area.style.tabHeight / 2, Qt.RightButton);
            verify(s._tabMenu);
            tryVerify(() => s._tabMenu.opened);
            compare(s._tabMenu.panelId, "uv");
            compare(s._tabMenu.count, 4);
            s._tabMenu.itemAt(3).triggered();          // Close
            verify(!area.panel("uv").isOpen);
            tryVerify(() => !s._tabMenu.visible);
        }

        function test_resize_handle_respects_minimums() {
            const row = area.root.children[0];
            const h = area.geometry.handles[row.id + ":0"];
            verify(h);
            const before = stackRect("outliner").width;
            mouseDrag(area, h.x + h.width / 2, h.y + h.height / 2, 100, 0);
            tryVerify(() => Math.abs(stackRect("outliner").width - (before + 100)) <= 2);
            const h2 = area.geometry.handles[row.id + ":0"];
            mouseDrag(area, h2.x + h2.width / 2, h2.y + h2.height / 2, -600, 0);
            tryCompare(stackRect("outliner"), "width", 150);
            verify(!area.resizing);
        }

        function test_content_stays_interactive_and_tracks_active_panel() {
            const button = area.panel("inspector").children[0];
            mouseClick(button);
            compare(button.clicks, 1);
            compare(area.activePanel, area.panel("inspector"));
        }

        function test_maximize_toggles() {
            area.toggleMaximized("viewport");
            compare(area.geometry.stackIds.length, 1);
            compare(stackRect("viewport").width, area.width);
            verify(!area._stackItems[stackOf("outliner").id].visible);
            area.toggleMaximized("viewport");
            compare(area.geometry.stackIds.length, 4);
        }

        // ---- open / close ----------------------------------------------------

        function test_close_and_reopen_keeps_content_state() {
            const vp = area.panel("viewport");
            const input = vp.children[0];
            input.text = "unsaved work";
            vp.close();
            verify(!vp.isOpen);
            compare(vp.parent, null);
            compare(stackOf("uv").panels, ["uv"]);
            vp.open();
            verify(vp.isOpen && vp.isCurrent);
            compare(stackOf("viewport"), stackOf("uv"));          // back into the group it left
            compare(vp.children[0], input);
            compare(input.text, "unsaved work");
        }

        function test_reopen_uses_hint_when_group_is_gone() {
            area.closePanel("timeline");
            compare(shape(area.root), "row(tabs[outliner*],tabs[viewport*,uv],tabs[inspector*,pinned])");
            area.openPanel("timeline");
            compare(area.root.type, "column");
            compare(shape(area.root.children[1]), "tabs[timeline*]");
            area.openPanel("hidden");
            compare(stackOf("hidden"), stackOf("viewport"));
        }

        // ---- drag and drop ---------------------------------------------------

        function dragTo(panelId, targetArea, x, y) {
            const m = area.manager;
            m.beginDrag(area.panel(panelId), area);
            targetArea.dragMoved(x, y);
            const ok = targetArea.dropped();
            m.finishDrag(ok ? Qt.MoveAction : Qt.IgnoreAction);
            return ok;
        }

        function test_drop_splits_a_stack() {
            const r = stackRect("viewport");
            verify(dragTo("timeline", area, r.x + r.width - 10, r.y + r.height / 2));
            tryCompare(area, "panelCount", 7 - 1);
            tryVerify(() => shape(area.root) === "row(tabs[outliner*],row(tabs[viewport*,uv],tabs[timeline*]),tabs[inspector*,pinned])"
                            || shape(area.root) === "row(tabs[outliner*],tabs[viewport*,uv],tabs[timeline*],tabs[inspector*,pinned])");
        }

        function test_drop_into_tab_bar_inserts_at_index() {
            const r = stackRect("inspector");
            const s = area._stackItems[stackOf("inspector").id];
            verify(dragTo("outliner", area, r.x + s.tabInsertX(1) - 2, r.y + 10));
            tryCompare(stackOf("inspector"), "panels", ["inspector", "outliner", "pinned"]);
            compare(stackOf("inspector").current, "outliner");
        }

        function test_drop_on_edge_indicator_docks_full_edge() {
            verify(dragTo("outliner", area, area.width / 2, area.height - 20));
            tryVerify(() => shape(area.root) === "column(row(tabs[viewport*,uv],tabs[inspector*,pinned]),tabs[timeline*],tabs[outliner*])");
        }

        function test_drop_on_own_stack_is_ignored() {
            const before = JSON.stringify(area.saveLayout());
            const r = stackRect("outliner");
            verify(!dragTo("outliner", area, r.x + r.width / 2, r.y + r.height / 2));
            wait(20);
            compare(JSON.stringify(area.saveLayout()), before);
            compare(area.manager.windows.length, 0);
        }

        function test_release_near_window_edge_tears_off() {
            const m = area.manager;
            m.beginDrag(area.panel("uv"), area);
            area.dragMoved(600, 400);
            m.trackDrag(root.Window.window, 3, 400);      // last seen at the window border
            area.clearDragState();
            m.finishDrag(Qt.IgnoreAction);
            tryVerify(() => m.windows.length === 1);
            verify(area.panel("uv").isPoppedOut);
        }

        function test_cancel_inside_window_does_nothing() {
            const m = area.manager;
            const before = JSON.stringify(area.saveLayout());
            m.beginDrag(area.panel("uv"), area);
            area.dragMoved(600, 400);                       // Esc while over the middle
            area.clearDragState();
            m.finishDrag(Qt.IgnoreAction);
            wait(20);
            compare(m.windows.length, 0);
            compare(JSON.stringify(area.saveLayout()), before);
        }

        function test_unmovable_panel_cannot_start_a_drag() {
            area.startDrag(area.panel("pinned"), "", Qt.point(0, 0));
            compare(area.manager.dragPanel, null);
        }

        // ---- dragging a tab group by its header --------------------------------

        function stackItem(panelId) {
            return area._stackItems[stackOf(panelId).id];
        }

        function dragGroupTo(panelId, targetArea, x, y) {
            const m = area.manager;
            m.beginDrag(area.panel(panelId), area, stackItem(panelId).groupIds());
            targetArea.dragMoved(x, y);
            const ok = targetArea.dropped();
            m.finishDrag(ok ? Qt.MoveAction : Qt.IgnoreAction);
            return ok;
        }

        function test_header_drag_moves_the_whole_group() {
            area.setCurrent("uv");
            const r = stackRect("timeline");
            verify(dragGroupTo("uv", area, r.x + r.width - 10, r.y + r.height / 2));
            tryVerify(() => shape(area.root) === "column(row(tabs[outliner*],tabs[inspector*,pinned]),row(tabs[timeline*],tabs[viewport,uv*]))");
            compare(area.activePanel, area.panel("uv"));
        }

        function test_header_drag_leaves_locked_tabs_behind() {
            area.manager.movePanel("hidden", area, { kind: "tab", stackId: stackOf("pinned").id, index: -1 });
            area.openPanel("inspector");
            compare(stackOf("pinned").panels, ["inspector", "pinned", "hidden"]);
            compare(stackItem("pinned").groupIds(), ["inspector", "hidden"]);
            const r = stackRect("outliner");
            verify(dragGroupTo("inspector", area, r.x + r.width / 2, r.y + r.height / 2));
            tryCompare(stackOf("outliner"), "panels", ["outliner", "inspector", "hidden"]);
            compare(stackOf("outliner").current, "inspector");
            compare(stackOf("pinned").panels, ["pinned"]);
        }

        function test_header_drag_needs_an_unlocked_tab_in_view() {
            area.openPanel("inspector");
            verify(stackItem("pinned").canDragGroup);
            area.openPanel("pinned");
            verify(!stackItem("pinned").canDragGroup);
            area.startDrag(area.panel("pinned"), "", Qt.point(0, 0), ["inspector"]);
            compare(area.manager.dragPanel, null);
        }

        function test_header_is_the_room_right_of_the_tabs() {
            const s = stackItem("viewport");
            const grip = findChild(s, "groupGrip");
            verify(grip.visible);
            compare(grip.mapToItem(s, 0, 0).x, s.tabInsertX(2));    // starts where the last tab ends
            verify(grip.width > 100);
        }

        function test_group_tears_off_into_one_window() {
            const m = area.manager;
            m.beginDrag(area.panel("viewport"), area, stackItem("viewport").groupIds());
            area.dragMoved(600, 400);
            m.trackDrag(root.Window.window, 3, 400);
            area.clearDragState();
            m.finishDrag(Qt.IgnoreAction);
            tryVerify(() => m.windows.length === 1);
            compare(shape(m.windows[0].dockArea.root), "tabs[viewport*,uv]");
            verify(area.panel("uv").isPoppedOut);
        }

        function test_group_with_a_non_floatable_panel_stays_in_the_main_window() {
            const popArea = area.popOut("timeline");
            area.panel("uv").floatable = false;
            const before = shape(area.root);
            verify(!dragGroupTo("viewport", popArea, popArea.width / 2, popArea.height / 2));
            wait(20);
            compare(shape(area.root), before);
            compare(area.manager.popOutPanels(["viewport", "uv"], "viewport"), null);
            compare(area.manager.windows.length, 1);
        }

        // ---- flush panels ------------------------------------------------------

        function dividers(panelId) {
            return stackItem(panelId).children.filter(c => c.kind === Part.PanelDivider && c.visible);
        }

        function test_touching_panels_are_parted_by_a_line() {
            area.style.gap = 0;
            const left = stackRect("outliner"), right = stackRect("viewport");
            compare(left.x + left.width, right.x);      // nothing between them
            compare(dividers("outliner").length, 0);    // at the area's top left corner
            compare(dividers("viewport").length, 1);    // on its left
            compare(dividers("viewport")[0].width, 1);
            compare(dividers("viewport")[0].height, right.height);
            compare(dividers("timeline").length, 3);    // under each of the three above
            area.toggleMaximized("viewport");
            compare(dividers("viewport").length, 0);
            area.toggleMaximized("viewport");
            area.style.gap = 6;
            compare(dividers("viewport").length, 0);
        }

        function test_no_line_between_panels_of_different_colours() {
            area.style.gap = 0;
            area.panel("viewport").background = "#123456";
            compare(dividers("viewport").length, 1);
            compare(dividers("viewport")[0].height, area.style.tabHeight);  // the tab strips still match
            compare(dividers("timeline").length, 2);    // not under the viewport
            // It follows the tab in view.
            area.openPanel("uv");
            compare(dividers("viewport")[0].height, stackRect("viewport").height);
            compare(dividers("timeline").length, 3);
            // A see-through background shows the panel's own colour.
            area.panel("uv").background = "transparent";
            compare(dividers("timeline").length, 3);
        }

        // ---- pop-out windows -------------------------------------------------

        function test_pop_out_moves_panel_into_its_own_window() {
            const vp = area.panel("viewport");
            const input = vp.children[0];
            input.text = "kept";
            const popArea = area.popOut("viewport");
            verify(popArea);
            compare(area.manager.windows.length, 1);
            verify(vp.isPoppedOut);
            compare(vp.dockArea, popArea);
            compare(vp.Window.window, area.manager.windows[0]);
            compare(input.text, "kept");
            compare(stackOf("uv").panels, ["uv"]);
            verify(!area.panel("pinned").popOut());
            verify(!area.panel("pinned").isPoppedOut);
        }

        function test_panels_dock_into_pop_out_windows() {
            const popArea = area.popOut("viewport");
            const r = popArea.geometry.rects[popArea.root.id];
            verify(dragTo("uv", popArea, r.x + r.width / 2, r.y + r.height - 5));
            tryCompare(popArea, "panelCount", 2);
            compare(shape(popArea.root), "column(tabs[viewport*],tabs[uv*])");
            compare(area.panel("uv").Window.window, area.manager.windows[0]);
            // Non-floatable panels are refused by pop-out areas.
            verify(!dragTo("pinned", popArea, r.x + r.width / 2, r.y + 50));
            verify(!area.panel("pinned").isPoppedOut);
        }

        function test_empty_pop_out_window_closes_itself() {
            area.popOut("timeline");
            const win = area.manager.windows[0];
            const r = stackRect("viewport");
            verify(dragTo("timeline", area, r.x + r.width / 2, r.y + r.height / 2));
            tryVerify(() => area.manager.windows.length === 0);
            compare(stackOf("timeline"), stackOf("viewport"));
            verify(!area.panel("timeline").isPoppedOut);
        }

        function test_closing_pop_out_returns_panels() {
            area.popOut("timeline");
            const popArea = area.manager.windows[0].dockArea;
            popArea.manager.movePanel("uv", popArea, { kind: "tab", stackId: popArea.root.id, index: -1 });
            area.manager.windows[0].close();
            tryVerify(() => area.manager.windows.length === 0);
            verify(area.panel("timeline").isOpen && !area.panel("timeline").isPoppedOut);
            verify(area.panel("uv").isOpen && !area.panel("uv").isPoppedOut);
        }

        function test_close_panels_policy() {
            area.windowClosePolicy = Dock.ClosePanels;
            area.popOut("timeline");
            area.manager.windows[0].close();
            tryVerify(() => area.manager.windows.length === 0);
            verify(!area.panel("timeline").isOpen);
        }

        function test_pop_out_takes_a_geometry() {
            const win = area.popOut("viewport", { x: 40, y: 60, width: 640, height: 420 }).Window.window;
            compare(win, area.manager.windows[0]);
            compare([win.x, win.y, win.width, win.height], [40, 60, 640, 420]);
            // A size alone leaves the place to where the panel was.
            const other = area.popOut("uv", { width: 500 }).Window.window;
            compare(other.width, 500);
            verify(other.height >= 240);
        }

        // Counts how often a panel's `visible` changes.
        function blinks(panelId) {
            return createTemporaryObject(spyComponent, root, { target: area.panel(panelId), signalName: "visibleChanged" });
        }

        function test_a_panel_is_never_hidden_between_windows() {
            const spy = blinks("viewport"), other = blinks("timeline");
            const content = area.panel("viewport").children[0];
            const changes = createTemporaryObject(spyComponent, root, { target: area, signalName: "layoutChanged" });
            const popArea = area.popOut("viewport");
            compare(changes.count, 1);
            area.manager.movePanel("timeline", popArea, { kind: "edge", side: "right", fraction: 0.5 });
            compare(changes.count, 2);
            area.manager.movePanel("viewport", area, { kind: "edge", side: "right", fraction: 0.5 });
            // Two that change places between windows, as one change.
            const main = Tree.parse(Tree.serialize(area.root), () => true);
            const apart = Tree.makeStack(["viewport"], "viewport", 1);
            const at = Tree.findStackOf(main, "viewport");
            at.panels = ["timeline"];
            at.current = "timeline";
            changes.clear();
            area.batch(() => {
                area.mutate(() => main);
                popArea.mutate(() => apart);
            });
            compare(changes.count, 1);
            compare(area.panel("viewport").dockArea, popArea);
            compare(area.panel("timeline").dockArea, area);
            // And back by closing the window.
            popArea.Window.window.close();
            compare(area.panel("viewport").dockArea, area);
            verify(content.visible);
            compare(spy.count, 0);
            compare(other.count, 0);
        }

        function test_an_emptied_batch_closes_its_window() {
            const popArea = area.popOut("timeline");
            area.batch(() => {
                popArea.mutate(() => null);
                area.mutate(root => Tree.placeByHint(root, "timeline", { side: "bottom", fraction: 0.25, group: [], activate: true }));
            });
            verify(area.panel("timeline").visible);
            tryVerify(() => area.manager.windows.length === 0);
        }

        function test_closing_a_pop_out_can_be_refused() {
            const seen = [];
            const refuse = event => { seen.push(event.panelIds.slice()); event.accepted = false; };
            area.popOutClosing.connect(refuse);
            const win = area.popOut("timeline").Window.window;
            area.manager.movePanel("uv", win.dockArea, { kind: "edge", side: "right", fraction: 0.5 });
            win.close();
            compare(seen, [["timeline", "uv"]]);
            wait(20);
            verify(win.visible);
            compare(area.manager.windows, [win]);
            compare(area.panel("uv").dockArea, win.dockArea);
            // The app closes them itself, now or later, and the window goes with the last.
            area.closePanels(["timeline", "uv"]);
            tryVerify(() => area.manager.windows.length === 0);
            verify(!area.panel("uv").isOpen);
        }

        function test_raising_a_minimized_window_data() {
            return [{ tag: "normal", visibility: Window.Windowed }, { tag: "maximized", visibility: Window.Maximized }];
        }

        function test_raising_a_minimized_window(data) {
            const popArea = area.popOut("viewport"), win = popArea.Window.window;
            win.visibility = data.visibility;
            tryCompare(win, "visibility", data.visibility);
            win.showMinimized();
            tryCompare(win, "visibility", Window.Minimized);
            popArea.raiseWindow();
            tryCompare(win, "visibility", data.visibility);
            tryCompare(win, "active", true);
            // Any window, the main one included.
            area.raiseWindow();
            tryCompare(root.Window.window, "active", true);
        }

        function test_panels_keep_the_main_theme() {
            area.ThemeScope.overrides = { surface: "#123456" };
            area.windowComponent = themedWindow;
            const win = area.popOut("viewport").Window.window;
            compare(String(win.theme.palette.surface), "#654321");
            compare(String(area.panel("viewport").theme.palette.surface), "#123456");
            win.close();
        }

        // ---- persistence -----------------------------------------------------

        function test_a_restore_keeps_open_windows() {
            const spy = blinks("uv");
            const win = area.popOut("uv", { x: 40, y: 60, width: 500, height: 400 }).Window.window;
            const saved = area.saveLayout();
            verify(saved.windows[0].id);
            compare(saved.windows[0].id, win.windowId);
            win.x = 90;
            win.width = 620;
            area.closePanel("timeline");
            spy.clear();

            verify(area.restoreLayout(saved, { keepGeometry: true }));
            compare(area.manager.windows, [win]);
            compare([win.x, win.width], [90, 620]);
            verify(area.panel("timeline").isOpen);

            verify(area.restoreLayout(saved));
            compare(area.manager.windows, [win]);
            compare([win.x, win.y, win.width, win.height], [40, 60, 500, 400]);
            compare(spy.count, 0);
            compare(area.panel("uv").dockArea, win.dockArea);
        }

        function test_a_restore_makes_and_closes_what_differs() {
            area.popOut("uv");
            const both = area.saveLayout();
            const first = area.manager.windows[0];
            const second = area.popOut("timeline").Window.window;
            verify(second.windowId !== first.windowId);
            // Back to one window, and the panel of the other goes straight to the main one.
            const spy = blinks("timeline");
            verify(area.restoreLayout(both));
            compare(area.manager.windows, [first]);
            compare(area.panel("timeline").dockArea, area);
            compare(spy.count, 0);
            wait(20);
            verify(!second || !second.visible);
            // An id nobody has any more gets a new window with that id.
            area.manager.movePanel("uv", area, { kind: "edge", side: "right", fraction: 0.5 });
            tryVerify(() => area.manager.windows.length === 0);
            verify(area.restoreLayout(both));
            compare(area.manager.windows[0].windowId, both.windows[0].id);
            // And no window made later gets one that is in use.
            const third = area.popOut("timeline").Window.window;
            verify(third.windowId !== both.windows[0].id);
        }

        // Two layouts that have the same windows save the same, however they came about.
        function test_a_restore_puts_windows_in_the_order_of_the_layout() {
            const first = area.popOut("uv").Window.window;
            const second = area.popOut("timeline").Window.window;
            const saved = area.saveLayout();
            saved.windows.reverse();
            verify(area.restoreLayout(saved));
            compare(area.manager.windows, [second, first]);
            compare(area.saveLayout().windows.map(w => w.id), saved.windows.map(w => w.id));
        }

        // An app that puts one window back without the rest of a layout.
        function test_a_window_can_be_opened_with_its_old_id() {
            const id = area.popOut("uv").Window.window.windowId;
            area.manager.movePanel("uv", area, { kind: "edge", side: "right", fraction: 0.5 });
            tryVerify(() => area.manager.windows.length === 0);
            const again = area.popOut("uv", { id: id, width: 500, height: 400 }).Window.window;
            compare(again.windowId, id);
            // One that is in use is not given out twice.
            verify(area.popOut("timeline", { id: id }).Window.window.windowId !== id);
        }

        function test_a_layout_without_window_ids_opens() {
            area.popOut("uv");
            const saved = area.saveLayout();
            saved.windows.forEach(w => { delete w.id; delete w.maximized; });
            area.popOut("timeline");
            verify(area.restoreLayout(saved));
            compare(area.manager.windows.length, 1);
            verify(area.panel("uv").isPoppedOut);
            verify(!area.panel("timeline").isPoppedOut);
            // Two with one id are two windows all the same.
            saved.windows[0].id = "twin";
            saved.windows.push({ id: "twin", x: 0, y: 0, width: 400, height: 300, layout: { tabs: ["timeline"] } });
            saved.main = { tabs: ["viewport"] };
            verify(area.restoreLayout(saved));
            compare(area.manager.windows.length, 2);
            verify(area.manager.windows[0].windowId !== area.manager.windows[1].windowId);
        }

        function test_maximized_is_saved() {
            const win = area.popOut("uv", { x: 40, y: 60, width: 500, height: 400 }).Window.window;
            compare(area.saveLayout().windows[0].maximized, false);
            win.showMaximized();
            tryCompare(win, "visibility", Window.Maximized);
            const saved = area.saveLayout();
            verify(saved.windows[0].maximized);
            // With the size it goes back to.
            compare([saved.windows[0].width, saved.windows[0].height], [500, 400]);
            win.showNormal();
            tryCompare(win, "visibility", Window.Windowed);
            verify(area.restoreLayout(saved));
            tryCompare(win, "visibility", Window.Maximized);
            area.resetLayout();
            verify(area.restoreLayout(saved));
            tryCompare(area.manager.windows[0], "visibility", Window.Maximized);
            compare(JSON.stringify(area.saveLayout()), JSON.stringify(saved));
            // A size it is given later is the one that counts.
            area.manager.windows[0].close();
            const other = area.popOut("uv", { width: 500, height: 400 }).Window.window;
            other.width = 620;
            tryCompare(other.normalGeometry, "width", 620);
        }

        function test_save_restore_round_trip() {
            area.popOut("uv");
            area.closePanel("timeline");
            const saved = area.saveLayout();
            compare(saved.windows.length, 1);
            compare(saved.closed.sort(), ["hidden", "timeline"]);

            area.resetLayout();
            compare(area.manager.windows.length, 0);
            verify(area.panel("timeline").isOpen);

            verify(area.restoreLayout(JSON.stringify(saved)));
            compare(area.manager.windows.length, 1);
            verify(area.panel("uv").isPoppedOut);
            verify(!area.panel("timeline").isOpen);
            compare(JSON.stringify(area.saveLayout().main), JSON.stringify(saved.main));
        }

        function test_restore_tolerates_unknown_and_new_panels() {
            const ok = area.restoreLayout({
                version: 1,
                main: { row: [ { tabs: ["ghost", "viewport"] }, { tabs: ["outliner"] } ] },
                windows: [],
                closed: ["uv"]
            });
            verify(ok);
            // inspector, pinned and timeline aren't in the saved layout, so
            // they are new to it and get placed by their hints.
            compare(shape(area.root),
                    "column(row(tabs[viewport*],tabs[outliner*],tabs[inspector*,pinned]),tabs[timeline*])");
            verify(!area.panel("uv").isOpen);
            ignoreWarning(/restoreLayout: invalid JSON/);
            verify(!area.restoreLayout("{ not json"));
            ignoreWarning(/restoreLayout: unsupported layout/);
            verify(!area.restoreLayout({ version: 99 }));
        }

        function test_autosave_restores_on_next_start() {
            const key = "tst-autosave";
            // Apps must name themselves for QSettings (the qml tool does).
            Qt.application.organization = "QuiltTests";
            const first = createTemporaryObject(dockComponent, root, { autoSaveKey: key });
            first.closePanel("timeline");
            first.popOut("uv");
            first.manager.saveNow();

            const second = createTemporaryObject(dockComponent, root, { autoSaveKey: key });
            verify(!second.panel("timeline").isOpen);
            verify(second.panel("uv").isPoppedOut);

            // Leave nothing behind in the settings store.
            first.autoSaveKey = "";
            second.autoSaveKey = "";
            second.manager._store().setValue(key, "");
        }

        // ---- dynamic panels and constraints ---------------------------------

        function test_dynamic_panels() {
            const p = lateComponent.createObject(area, { panelId: "late" });
            verify(area.addPanel(p));
            verify(p.isOpen && p.isCurrent);
            compare(stackOf("late"), stackOf("viewport"));
            ignoreWarning(/duplicate panelId late/);
            verify(!area.addPanel(lateComponent.createObject(area, { panelId: "late" })));   // duplicate id
            area.removePanel("late");
            verify(!p.isOpen);
            compare(area.panel("late"), null);
        }

        function test_minimum_size_follows_constraints() {
            const minW = area.minimumWidth;
            verify(minW >= 150 + 2 * 120);
            area.panel("viewport").minimumWidth = 500;
            compare(area.minimumWidth, minW - 120 + 500);
            compare(stackRect("viewport").width >= 500, true);
        }

        // ---- panels that can't share a tab group ----------------------------

        function test_non_tabbable_panel_gets_its_own_group_and_title_bar() {
            const g = createTemporaryObject(gridComponent, root, { defaultLayout: { row: [ { tabs: ["a", "b"] }, { tabs: ["c", "d"] } ] } });
            g.openPanel("tools");
            compare(stackOf("tools", g).panels, ["tools"]);
            const s = g._stackItems[stackOf("tools", g).id];
            verify(s.solo);
            verify(!g._stackItems[stackOf("a", g).id].solo);

            // Dropping another panel on its middle (or header) splits instead.
            const m = g.manager;
            const r = stackRect("tools", g);
            m.beginDrag(g.panel("a"), g);
            g.dragMoved(r.x + r.width / 2, r.y + 10);
            compare(g._target.kind, "split");
            g.clearDragState();
            m.finishDrag(Qt.IgnoreAction);

            // ...and it never joins another group, even through the API.
            m.movePanel("tools", g, { kind: "tab", stackId: stackOf("c", g).id, index: -1 });
            compare(stackOf("tools", g).panels, ["tools"]);
            compare(stackOf("c", g).panels, ["c", "d"]);
        }

        function test_restore_separates_non_tabbable_panels() {
            const g = createTemporaryObject(gridComponent, root);
            verify(g.restoreLayout({ version: 1, main: { tabs: ["a", "tools", "b"] }, windows: [], closed: ["c", "d"] }));
            compare(shape(g.root), "row(tabs[a*,b],tabs[tools*])");
        }

        // ---- split lines -----------------------------------------------------

        readonly property var gridRows: ({ column: [ { row: [ { tabs: ["a"] }, { tabs: ["b"] } ] },
                                                     { row: [ { tabs: ["c"] }, { tabs: ["d"] } ] } ] })
        readonly property var gridColumns: ({ row: [ { column: [ { tabs: ["a"] }, { tabs: ["c"] } ] },
                                                     { column: [ { tabs: ["b"] }, { tabs: ["d"] } ] } ] })

        // A DockArea of four panels arranged by `layout`, for split-line tests.
        function grid(layout) {
            return createTemporaryObject(gridComponent, root, { defaultLayout: layout });
        }

        // A panel's on-screen width and height.
        function widthOf(g, id) { return stackRect(id, g).width; }
        function heightOf(g, id) { return stackRect(id, g).height; }

        // Press at (x, y), move by (dx, dy) in two steps, release.
        function dragLine(g, x, y, dx, dy, modifiers) {
            mousePress(g, x, y, Qt.LeftButton, modifiers);
            mouseMove(g, x + dx / 2, y + dy / 2, -1, Qt.LeftButton, modifiers);
            mouseMove(g, x + dx, y + dy, -1, Qt.LeftButton, modifiers);
            mouseRelease(g, x + dx, y + dy, Qt.LeftButton, modifiers);
            verify(!g.resizing);
        }

        // 1200 wide, gap 4: the middle vertical line is centred at x = 600.
        function test_aligned_segments_move_as_one_line() {
            const g = grid(gridRows);
            compare([widthOf(g, "a"), widthOf(g, "c")], [598, 598]);
            dragLine(g, 600, 200, 100, 0, Qt.NoModifier);
            compare([widthOf(g, "a"), widthOf(g, "c")], [698, 698]);
            compare([widthOf(g, "b"), widthOf(g, "d")], [498, 498]);
        }

        function test_ctrl_moves_only_the_segment() {
            const g = grid(gridRows);
            dragLine(g, 600, 200, 100, 0, Qt.ControlModifier);
            compare([widthOf(g, "a"), widthOf(g, "c")], [698, 598]);
        }

        function test_ctrl_breaks_a_full_length_handle() {
            const g = grid(gridColumns);
            // Without Ctrl the single handle moves the whole line.
            dragLine(g, 600, 200, 50, 0, Qt.NoModifier);
            compare([widthOf(g, "a"), widthOf(g, "c")], [648, 648]);
            // With Ctrl only the top part moves; the tree is re-shaped.
            dragLine(g, 650, 200, 50, 0, Qt.ControlModifier);
            compare(g.root.type, "column");
            compare([widthOf(g, "a"), widthOf(g, "c")], [698, 648]);
            compare([heightOf(g, "a"), heightOf(g, "c")], [398, 398]);
        }

        function test_horizontal_line_across_columns_moves_as_one() {
            const g = grid(gridColumns);                  // two handles, one per column, at y = 400
            dragLine(g, 300, 400, 0, 80, Qt.NoModifier);
            compare([heightOf(g, "a"), heightOf(g, "b")], [478, 478]);
            dragLine(g, 900, 480, 0, -40, Qt.ControlModifier);
            compare([heightOf(g, "a"), heightOf(g, "b")], [478, 438]);
        }

        function test_close_segments_snap_and_then_link() {
            const g = grid(gridRows);
            dragLine(g, 600, 200, 6, 0, Qt.ControlModifier);      // misalign the top by 6 px
            compare([widthOf(g, "a"), widthOf(g, "c")], [604, 598]);
            dragLine(g, 600, 600, 3, 0, Qt.NoModifier);           // bottom comes within snap distance
            compare([widthOf(g, "a"), widthOf(g, "c")], [604, 604]);
            dragLine(g, 606, 600, -50, 0, Qt.NoModifier);         // now they move together
            compare([widthOf(g, "a"), widthOf(g, "c")], [554, 554]);
        }

        function test_ctrl_drag_does_not_snap() {
            const g = grid(gridRows);
            dragLine(g, 600, 200, 6, 0, Qt.ControlModifier);
            dragLine(g, 600, 600, 3, 0, Qt.ControlModifier);
            compare([widthOf(g, "a"), widthOf(g, "c")], [604, 601]);
        }

        // ---- pulling a panel shut ---------------------------------------------
        //
        // The panels have the default minimum of 120 x 80. The strip comes on top
        // of a height.

        // An area whose split lines can close panels.
        function pullable(layout) {
            const g = grid(layout);
            g.style.pullToClose = true;
            // One that isn't in the layout has joined "a" as a tab.
            if (!JSON.stringify(layout).includes('"d"'))
                g.closePanel("d");
            return g;
        }
        readonly property var three: ({ row: [ { tabs: ["a"] }, { tabs: ["b"] }, { tabs: ["c"] } ] })
        readonly property var threeRows: ({ column: [ { tabs: ["a"] }, { tabs: ["b"] }, { tabs: ["c"] } ] })

        function panelsOf(g) { return Tree.panelIds(g.root); }
        // A panel's extent along the line's direction of travel.
        function extent(g, id, across) { return across ? widthOf(g, id) : heightOf(g, id); }
        function least(g, across) { return across ? 120 : 80 + g.style.tabHeight; }

        // Presses the line after panel `first` and moves it by each distance in turn.
        // Returns the function that lets go.
        function pull(g, first, across, distances, modifiers) {
            const r = stackRect(first, g), mods = modifiers || Qt.NoModifier;
            const x = across ? r.x + r.width + 2 : r.x + r.width / 2, y = across ? r.y + r.height / 2 : r.y + r.height + 2;
            let at = Qt.point(x, y);
            mousePress(g, x, y, Qt.LeftButton, mods);
            distances.forEach(d => {
                at = across ? Qt.point(x + d, y) : Qt.point(x, y + d);
                mouseMove(g, at.x, at.y, -1, Qt.LeftButton, mods);
            });
            return () => mouseRelease(g, at.x, at.y, Qt.LeftButton, mods);
        }

        function test_pulling_a_panel_shut_closes_it_data() {
            return [ { tag: "left", layout: three, across: true, by: -1, closes: "a", grows: "b" },
                     { tag: "right", layout: three, across: true, by: 1, closes: "b", grows: "a" },
                     { tag: "up", layout: threeRows, across: false, by: -1, closes: "a", grows: "b" },
                     { tag: "down", layout: threeRows, across: false, by: 1, closes: "b", grows: "a" } ];
        }
        function test_pulling_a_panel_shut_closes_it(data) {
            const g = pullable(data.layout), room = extent(g, data.closes, data.across) - least(g, data.across);
            const both = extent(g, "a", data.across) + extent(g, "b", data.across), last = extent(g, "c", data.across);
            const letGo = pull(g, "a", data.across, [data.by * (room + 30), data.by * (room + 70)]);
            compare(panelsOf(g), ["a", "b", "c"]);
            tryVerify(() => extent(g, data.closes, data.across) === 0);
            compare(extent(g, data.grows, data.across), both);
            letGo();
            tryVerify(() => !g.resizing);
            compare(panelsOf(g), [data.grows, "c"]);
            verify(!g.panel(data.closes).isOpen);
            // The space went across the line. All that is left to share is the 4 px gap.
            verify(Math.abs(extent(g, data.grows, data.across) - both) <= 4);
            verify(Math.abs(extent(g, "c", data.across) - last) <= 2);
            verify(!g.settling);
        }

        // Without a graphics card, a Shape ignores a clip that has no size.
        function test_a_panel_that_is_shut_draws_nothing_data() {
            return [ { tag: "width", layout: three, across: true }, { tag: "height", layout: threeRows, across: false } ];
        }
        function test_a_panel_that_is_shut_draws_nothing(data) {
            const g = pullable(data.layout), room = extent(g, "b", data.across) - least(g, data.across);
            const icon = createTemporaryQmlObject('import QtQuick; import Quilt.Style; Item { clip: true; anchors.fill: parent;'
                + 'Icon { name: "trash"; size: 40; x: 40; y: 20; color: "red" } }', g.panel("b"));
            const letGo = pull(g, "a", data.across, [room + 30, room + 70]);
            tryVerify(() => extent(g, "b", data.across) === 0);
            const shut = grabImage(g);
            icon.visible = false;
            verify(shut.equals(grabImage(g)));
            letGo();
            tryVerify(() => !g.resizing);
        }

        function test_letting_go_early_springs_back() {
            const g = pullable(three), room = widthOf(g, "a") - 120;
            const letGo = pull(g, "a", true, [-room, -room - 50]);
            verify(widthOf(g, "a") < 120 && widthOf(g, "a") > 96);
            letGo();
            verify(!g.resizing);
            verify(g.settling);
            tryVerify(() => !g.settling);
            compare(widthOf(g, "a"), 120);
            compare(panelsOf(g), ["a", "b", "c"]);
        }

        // Someone who makes a panel small in one quick move goes well past its minimum.
        function test_overshooting_does_not_close_a_panel() {
            const g = pullable(three);
            g.panel("a").minimumWidth = 240;
            const wide = widthOf(g, "a");
            pull(g, "a", true, [-wide + 240 - 110])();
            tryVerify(() => !g.resizing && !g.settling);
            compare(panelsOf(g), ["a", "b", "c"]);
            compare(widthOf(g, "a"), 240);
            pull(g, "a", true, [-130])();
            tryVerify(() => !g.resizing);
            compare(panelsOf(g), ["b", "c"]);
        }

        function test_reduced_motion_does_not_spring() {
            Theme.reduceMotion = true;
            const g = pullable(three), room = widthOf(g, "a") - 120;
            pull(g, "a", true, [-room - 50])();
            verify(!g.settling);
            compare(widthOf(g, "a"), 120);
            const letGo = pull(g, "a", true, [-70]);
            compare(widthOf(g, "a"), 0);
            letGo();
            tryVerify(() => !g.resizing);
            compare(panelsOf(g), ["b", "c"]);
        }

        function test_a_pull_can_go_there_and_back() {
            const g = pullable(three), room = widthOf(g, "a") - 120, wide = widthOf(g, "a");
            const letGo = pull(g, "a", true, [-room - 70, -room - 10, -room - 90, -room, -30]);
            tryVerify(() => widthOf(g, "a") === wide - 30);
            letGo();
            compare(panelsOf(g), ["a", "b", "c"]);
            tryVerify(() => !g.settling);
            compare(widthOf(g, "a"), wide - 30);
        }

        // Everything along the line, whichever way the tree is built. The other
        // side gets the space, each panel its own part.
        function test_a_line_closes_every_panel_along_it_data() {
            const beside = { row: [ { tabs: ["a"] }, { column: [ { tabs: ["b"] }, { tabs: ["c"] } ] }, { tabs: ["d"] } ] };
            const above = { column: [ { row: [ { tabs: ["a"] }, { tabs: ["b"] } ] }, { tabs: ["c"] }, { tabs: ["d"] } ] };
            return [ { tag: "two rows, left", layout: gridRows, across: true, by: -1, closes: ["a", "c"], left: "column(tabs[b*],tabs[d*])" },
                     { tag: "two rows, right", layout: gridRows, across: true, by: 1, closes: ["b", "d"], left: "column(tabs[a*],tabs[c*])" },
                     { tag: "two columns, left", layout: gridColumns, across: true, by: -1, closes: ["a", "c"], left: "column(tabs[b*],tabs[d*])" },
                     { tag: "two rows, up", layout: gridRows, across: false, by: -1, closes: ["a", "b"], left: "row(tabs[c*],tabs[d*])" },
                     { tag: "one beside two", layout: beside, across: true, by: 1, closes: ["b", "c"], left: "row(tabs[a*],tabs[d*])" },
                     { tag: "two above one", layout: above, across: false, by: -1, closes: ["a", "b"], left: "column(tabs[c*],tabs[d*])" } ];
        }
        function test_a_line_closes_every_panel_along_it(data) {
            const g = pullable(data.layout), room = extent(g, data.closes[0], data.across) - least(g, data.across);
            const before = shape(g.root), last = extent(g, "d", data.across);
            let changes = 0, asked = [];
            g.layoutChanged.connect(() => changes += 1);
            g.panelsPulledShut.connect(event => asked.push(event.panelIds.join() + " " + event.side));
            const letGo = pull(g, "a", data.across, [data.by * (room + 30), data.by * (room + 70)]);
            tryVerify(() => data.closes.every(id => extent(g, id, data.across) === 0));
            compare(shape(g.root), before);
            const held = panelsOf(g).filter(id => !data.closes.includes(id)).map(id => stackRect(id, g));
            changes = 0;
            letGo();
            tryVerify(() => !g.resizing);
            compare(shape(g.root), data.left);
            const across = data.across ? (data.by < 0 ? "right" : "left") : (data.by < 0 ? "bottom" : "top");
            compare(asked, [data.closes.join() + " " + across]);
            verify(changes <= 2);                       // the closing, and the end of the drag
            // Nothing moves, but for the gap that is left to share.
            panelsOf(g).map(id => stackRect(id, g)).forEach((now, k) => {
                for (const side of ["x", "y", "width", "height"])
                    verify(Math.abs(now[side] - held[k][side]) <= 4, side + " of " + k + ": " + held[k][side] + " to " + now[side]);
            });
            verify(!g.settling);
        }

        function test_several_panels_spring_back_together() {
            const g = pullable(gridRows), room = widthOf(g, "a") - 120;
            const letGo = pull(g, "a", true, [-room - 50]);
            verify(widthOf(g, "a") < 120 && widthOf(g, "a") > 96);
            compare(widthOf(g, "c"), widthOf(g, "a"));
            compare([g.panel("a").width, g.panel("c").width], [120, 120]);  // the content keeps its minimum
            letGo();
            tryVerify(() => !g.settling);
            compare([widthOf(g, "a"), widthOf(g, "c")], [120, 120]);
            compare(panelsOf(g), ["a", "b", "c", "d"]);
        }

        // The line stops at the largest minimum of the two.
        function test_panels_with_other_minimums_close_together() {
            const g = pullable(gridRows);
            g.panel("a").minimumWidth = 240;
            const letGo = pull(g, "a", true, [-widthOf(g, "a") + 240 - 30, -widthOf(g, "a") + 240 - 130]);
            tryVerify(() => widthOf(g, "a") === 0 && widthOf(g, "c") === 0);
            letGo();
            tryVerify(() => !g.resizing);
            compare(panelsOf(g), ["b", "d"]);
        }

        function test_a_group_of_tabs_closes_whole() {
            const g = pullable({ row: [ { tabs: ["a", "d"] }, { tabs: ["b"] }, { tabs: ["c"] } ] });
            pull(g, "a", true, [-widthOf(g, "a") + 120 - 70])();
            tryVerify(() => !g.resizing);
            compare(panelsOf(g), ["b", "c"]);
        }

        function test_ctrl_pulls_one_panel_of_a_line() {
            const g = pullable(gridColumns);
            const letGo = pull(g, "a", true, [-400, -560], Qt.ControlModifier);
            letGo();
            tryVerify(() => !g.resizing);
            compare(shape(g.root), "column(tabs[b*],row(tabs[c*],tabs[d*]))");
            compare(widthOf(g, "b"), 1200);
        }

        // Where a line can't be divided, a Ctrl-drag would close more than one.
        function test_ctrl_never_closes_several() {
            const g = pullable({ row: [ { tabs: ["a"] }, { column: [ { tabs: ["b"] }, { tabs: ["c"] } ] } ] });
            pull(g, "a", true, [600], Qt.ControlModifier)();
            verify(!g.resizing && !g.settling);
            compare(panelsOf(g), ["a", "b", "c"]);
            compare(widthOf(g, "b"), 120);
        }

        function test_what_cannot_close_stops_at_its_minimum_data() {
            return [ { tag: "off" }, { tag: "not closable" }, { tag: "a tab" }, { tag: "one of two" }, { tag: "one behind" } ];
        }
        function test_what_cannot_close_stops_at_its_minimum(data) {
            const layouts = {
                "a tab": { row: [ { tabs: ["a", "d"] }, { tabs: ["b"] }, { tabs: ["c"] } ] },
                "one of two": gridRows,
                "one behind": { row: [ { column: [ { row: [ { tabs: ["c"] }, { tabs: ["a"] } ] }, { tabs: ["d"] } ] }, { tabs: ["b"] } ] }
            };
            const g = pullable(layouts[data.tag] || three);
            if (data.tag === "off")
                g.style.pullToClose = false;
            const pinned = { "not closable": "a", "a tab": "d", "one of two": "c" }[data.tag];
            if (pinned)
                g.panel(pinned).closable = false;
            const open = panelsOf(g);
            const letGo = pull(g, "a", true, [-300, -560]);
            compare(widthOf(g, "a"), 120);
            letGo();
            verify(!g.resizing && !g.settling);
            compare(widthOf(g, "a"), 120);
            compare(panelsOf(g), open);
        }

        function test_an_app_can_refuse_or_close_it_itself_data() {
            const two = { row: [ { column: [ { tabs: ["a"] }, { tabs: ["d"] } ] }, { tabs: ["b"] }, { tabs: ["c"] } ] };
            return [ { tag: "refuse", layout: three, ids: ["a"], closes: false }, { tag: "close", layout: three, ids: ["a"], closes: true },
                     { tag: "refuse two", layout: two, ids: ["a", "d"], closes: false }, { tag: "close two", layout: two, ids: ["a", "d"], closes: true } ];
        }
        function test_an_app_can_refuse_or_close_it_itself(data) {
            const g = pullable(data.layout), open = panelsOf(g), before = JSON.stringify(g.saveLayout()), wide = widthOf(g, "a");
            let asked = null, during = "";
            g.panelsPulledShut.connect(event => {
                asked = event;
                during = JSON.stringify(g.saveLayout());
                event.accepted = false;
                if (data.closes)
                    g.closePanels(event.panelIds, event.side);
            });
            pull(g, "a", true, [-400])();
            tryVerify(() => !g.resizing);
            compare(asked.panelIds, data.ids);
            compare(asked.side, "right");
            compare(during, before);                    // the sizes are those from before the drag
            tryVerify(() => !g.settling);
            compare(panelsOf(g), data.closes ? ["b", "c"] : open);
            if (!data.closes) {
                compare(widthOf(g, "a"), wide);
                compare(JSON.stringify(g.saveLayout()), before);
            }
        }

        function test_content_keeps_its_minimum_and_stays_put() {
            const g = pullable(three), a = g.panel("a"), b = g.panel("b");
            let letGo = pull(g, "a", true, [-widthOf(g, "a") + 120 - 40]);
            compare(a.width, 120);
            compare(a.mapToItem(g, 0, 0).x, 0);
            letGo();
            tryVerify(() => !g.settling);
            // The other side of a line: its far edge is the one that stays.
            const right = stackRect("b", g).x + widthOf(g, "b");
            letGo = pull(g, "a", true, [widthOf(g, "b") - 120 + 40]);
            verify(widthOf(g, "b") < 120);
            compare(b.width, 120);
            compare(b.mapToItem(g, b.width, 0).x, right);
            letGo();
            tryVerify(() => !g.settling);
            compare(b.width, 120);
            // And it doesn't hang over once it has been closed and opened again.
            pull(g, "a", true, [400])();
            tryVerify(() => !b.isOpen);
            b.open();
            tryVerify(() => b.isOpen && b.width === b.parent.width);
            compare(b.x, 0);
        }

        function test_a_pull_is_never_saved_as_a_size() {
            const g = pullable(three), least = g.minimumWidth;
            const letGo = pull(g, "a", true, [-277, -300, -390]);
            compare(g.minimumWidth, least);
            const saved = g.saveLayout().main.row.map(one => one.size);
            fuzzyCompare(saved[0], 120 / 1192, 0.002);
            letGo();
        }

        function test_an_interrupted_pull_closes_nothing_data() {
            return [ { tag: "hidden" }, { tag: "taken" } ];
        }
        function test_an_interrupted_pull_closes_nothing(data) {
            const g = pullable(three), wide = widthOf(g, "a");
            let asked = 0;
            g.panelsPulledShut.connect(() => asked += 1);
            if (data.tag === "taken")
                thief.enabled = true;       // takes the pointer 300 px on
            const letGo = pull(g, "a", true, [-200, -390]);
            if (data.tag === "taken")
                verify(thief.active);
            else
                g.visible = false;
            letGo();
            wait(20);
            thief.enabled = false;
            g.visible = true;
            tryVerify(() => !g.resizing && !g.settling);
            compare(asked, 0);
            compare(panelsOf(g), ["a", "b", "c"]);
            compare(widthOf(g, "a"), wide);
        }

        function test_a_line_that_would_snap_can_still_be_pulled() {
            // The lower line is 6 px from where the upper one stops, well within snapping.
            const g = pullable({ column: [ { row: [ { tabs: ["a"], size: 0.5 }, { tabs: ["b"] } ] },
                                           { row: [ { tabs: ["c"], size: 126 / 1196 }, { tabs: ["d"] } ] } ] });
            const letGo = pull(g, "a", true, [-widthOf(g, "a") + 124, -widthOf(g, "a") + 120 - 70]);
            tryVerify(() => widthOf(g, "a") === 0);
            letGo();
            tryVerify(() => !g.resizing);
            compare(panelsOf(g), ["b", "c", "d"]);
        }

        function test_a_line_can_be_taken_again_while_it_springs_back() {
            const g = pullable(three);
            pull(g, "a", true, [-widthOf(g, "a") + 120 - 55])();
            verify(g.settling);
            const letGo = pull(g, "a", true, [100]);
            verify(!g.settling);
            verify(Math.abs(widthOf(g, "a") - 220) <= 24);
            letGo();
            verify(!g.settling);
        }
    }
}
