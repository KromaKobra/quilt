pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import QtTest
import Quilt.Controls
import Quilt.Themes
import Quilt.Themes.Quilt

// The supporting pieces: buttons, menus, tooltips, the title bar, scroll
// and progress indicators, and the theme itself.
//
// HOW THIS FILE WORKS (Qt Quick Test; see CONTRIBUTING.md)
//   - The root item is the test's window content.
//     Its properties stand in for an application's data, and `log`
//     records what the controls' transaction signals reported.
//   - Each `Component { id: ... }` is a template for the thing under test;
//     every test creates a fresh one with make() / createTemporaryObject().
//   - The `TestCase` runs every function whose name starts with test_, one
//     after another, once the window is shown (`when: windowShown`). Inside
//     them, mousePress/mouseMove/keyClick simulate a user, and compare(),
//     verify(), tryCompare() and tryVerify() check the results (the try*
//     forms wait for something that happens a little later).
Item {
    id: root
    width: 480
    height: 360

    // Quilt has no theme of its own; these tests run under the Quilt theme.
    QuiltSpec { id: quilt }
    Component.onCompleted: Theme.spec = quilt

    property bool grid: false
    property int clicks: 0
    property var log: []

    Component { id: button; Button { text: "Apply"; onClicked: root.clicks += 1 } }
    Component { id: iconButton; IconButton { iconName: "reset"; tip: "Reset view"; onClicked: root.clicks += 1 } }

    Component {
        id: menu
        Menu {
            property alias gridAction: gridAction
            property alias refusedAction: refusedAction
            Action { text: "Open…"; shortcut: "Ctrl+O"; onTriggered: root.log.push("open") }
            Action { text: "Disabled"; enabled: false; onTriggered: root.log.push("disabled") }
            MenuSeparator { }
            Action { id: gridAction; text: "Grid"; checkable: true; checked: root.grid; onTriggered: root.grid = !root.grid }
            Action { id: refusedAction; text: "Locked"; checkable: true; checked: root.grid }
            Menu {
                title: "More"
                Action { text: "Deeper"; onTriggered: root.log.push("deeper") }
            }
        }
    }

    Component {
        id: windowComponent
        ApplicationWindow {
            id: win
            width: 640
            height: 400
            title: "Document — App"
            property alias bar: bar
            property alias content: content
            menuBar: TitleBar {
                id: bar
                Menu {
                    title: "&File"
                    Action { text: "New"; onTriggered: root.log.push("new") }
                    Action { text: "Close"; onTriggered: root.log.push("close") }
                }
                Menu {
                    title: "&Edit"
                    Action { text: "Undo"; onTriggered: root.log.push("undo") }
                }
                trailing: Button { text: "Share"; flat: true; onClicked: root.log.push("share") }
            }
            Rectangle { id: content; anchors.fill: parent; color: Theme.palette.surface }
        }
    }

    Component {
        id: scroller
        Flickable {
            width: 200
            height: 100
            contentHeight: 1000
            clip: true
            property alias bar: bar
            ScrollBar.vertical: ScrollBar { id: bar }
            Rectangle { width: 200; height: 1000; color: Theme.palette.control }
        }
    }

    Binding { id: brand; target: Theme; property: "overrides"; value: ({ accent: "#ff8a3d" }); when: false }

    Component { id: modalPopup; T.Popup { modal: true; width: 100; height: 60 } }
    Component { id: modalMenu; Menu { modal: true; Action { text: "Only" } } }
    Component { id: progress; ProgressBar { width: 200 } }
    Component { id: busy; BusyIndicator { } }

    // The tests. `name` prefixes every result line (Name::test_function).
    TestCase {
        name: "Chrome"
        when: windowShown

        // Runs before every test function: reset the stand-in app data, the log
        // and any palette overrides a failed test left behind.
        function init() {
            root.grid = false;
            root.clicks = 0;
            root.log = [];
            Theme.overrides = ({});
        }

        // Creates a fresh copy of a Component for one test. createTemporaryObject()
        // makes it a child of `root` and destroys it when the test ends, so no test
        // sees another's leftovers.
        function make(component, properties) {
            const item = createTemporaryObject(component, root, properties || {});
            verify(item);
            return item;
        }

        // Searches the item tree under `item` for the first item where
        // predicate(item) is true (depth-first), or returns null.
        function find(item, predicate) {
            if (predicate(item))
                return item;
            for (let i = 0; i < item.children.length; ++i) {
                const found = find(item.children[i], predicate);
                if (found)
                    return found;
            }
            return null;
        }

        // ---- buttons

        function test_button() {
            const b = make(button);
            compare(b.height, Theme.metrics.controlHeight);
            mouseClick(b);
            compare(root.clicks, 1);
            b.forceActiveFocus(Qt.TabFocusReason);
            keyClick(Qt.Key_Space);
            compare(root.clicks, 2);
            b.enabled = false;
            mouseClick(b);
            compare(root.clicks, 2);
        }

        function test_checkable_button_follows_its_binding() {
            const b = make(button, { checkable: true, checked: Qt.binding(() => root.grid) });
            mouseClick(b);                      // nobody changed root.grid: the click is refused
            tryCompare(b, "checked", false);
            root.grid = true;
            compare(b.checked, true);

            const free = make(button, { y: 40, checkable: true });
            mouseClick(free);
            wait(20);
            compare(free.checked, true);        // without a binding it keeps its own state
        }

        function test_icon_button_and_its_tooltip() {
            const b = make(iconButton);
            compare(b.width, Theme.metrics.controlHeight);
            const delay = Theme.toolTipDelay;
            Theme.toolTipDelay = 30;
            const tip = find(b, i => i.shown !== undefined && i.text === "Reset view");
            verify(tip);
            verify(!tip.item);                  // nothing exists until it is wanted

            mouseMove(b, 5, 5);
            mouseMove(b, 6, 6);
            tryVerify(() => tip.item !== null && tip.item.opened, 2000);
            compare(tip.item.text, "Reset view");

            mouseClick(b, 6, 6);                // a press puts it away…
            compare(root.clicks, 1);
            tryVerify(() => tip.item === null, 2000);
            mouseMove(b, 8, 8);
            wait(150);
            verify(!tip.item);                  // …for as long as the pointer stays

            mouseMove(root, 300, 300);
            mouseMove(b, 5, 5);                 // leaving and coming back shows it again
            mouseMove(b, 6, 6);
            tryVerify(() => tip.item !== null && tip.item.opened, 2000);
            mouseMove(root, 300, 300);
            tryVerify(() => tip.item === null, 2000);
            Theme.toolTipDelay = delay;
        }

        // ---- menus

        function test_menu_actions() {
            const m = make(menu);
            m.popup(root, 20, 20);
            tryVerify(() => m.opened);
            const open = m.itemAt(0);
            compare(open.text, "Open…");
            compare(open.shortcutText, "Ctrl+O");
            mouseClick(open);
            tryVerify(() => !m.visible);
            compare(root.log, ["open"]);

            m.popup(root, 20, 20);
            tryVerify(() => m.opened);
            mouseClick(m.itemAt(1));            // disabled: nothing happens, the menu stays
            compare(root.log, ["open"]);
            verify(m.visible);
            keyClick(Qt.Key_Escape);
            tryVerify(() => !m.visible);
        }

        function test_menu_keyboard() {
            const m = make(menu);
            m.popup(root, 20, 20);
            tryVerify(() => m.opened);
            keyClick(Qt.Key_Down);
            keyClick(Qt.Key_Return);
            tryVerify(() => !m.visible);
            compare(root.log, ["open"]);
        }

        function test_checkable_action_follows_the_application() {
            const m = make(menu);
            m.popup(root, 20, 20);
            tryVerify(() => m.opened);
            const item = m.itemAt(3);
            verify(item.checkable);
            verify(!item.checked);
            mouseClick(item);
            tryVerify(() => !m.visible);
            compare(root.grid, true);
            compare(m.gridAction.checked, true);
            root.grid = false;                  // changed from elsewhere: the menu still follows
            compare(m.gridAction.checked, false);
        }

        function test_checkable_action_that_is_refused_snaps_back() {
            const m = make(menu);
            m.popup(root, 20, 20);
            tryVerify(() => m.opened);
            mouseClick(m.itemAt(4));            // "Locked" has no handler: nothing changes root.grid
            tryVerify(() => !m.visible);
            tryCompare(m.refusedAction, "checked", false);
            root.grid = true;
            compare(m.refusedAction.checked, true);
        }

        function test_submenu() {
            const m = make(menu);
            m.popup(root, 20, 20);
            tryVerify(() => m.opened);
            const more = m.itemAt(5);
            verify(more.subMenu);
            mouseClick(more);
            tryVerify(() => more.subMenu.opened);
            mouseClick(more.subMenu.itemAt(0));
            tryVerify(() => !m.visible);
            compare(root.log, ["deeper"]);
        }

        function test_menu_is_as_wide_as_its_widest_row() {
            const m = make(menu);
            m.popup(root, 20, 20);
            tryVerify(() => m.opened);
            for (let i = 0; i < m.count; ++i) {
                const item = m.itemAt(i);
                verify(item.width >= item.implicitWidth - 0.5, "row " + i);
            }
            keyClick(Qt.Key_Escape);
            tryVerify(() => !m.visible);
        }

        // ---- the title bar

        // Opens a test window holding a TitleBar, and waits until it is shown.
        function openWindow(properties) {
            const win = createTemporaryObject(windowComponent, root, properties || {});
            verify(win);
            win.show();
            verify(waitForRendering(win.contentItem));
            return win;
        }

        // Finds an item of the title bar by its text.
        function barItem(win, text) {
            return find(win.bar, i => i.text === text && String(i).indexOf("MenuBarItem") === 0);
        }

        function test_title_bar_shows_the_title_and_opens_menus() {
            const win = openWindow({ frameless: true });
            const title = find(win.bar, i => i.text === "Document — App");
            verify(title);
            verify(title.visible);
            compare(win.bar.title, win.title);
            compare(win.bar.height, Theme.metrics.titleBarHeight);
            compare(win.content.mapToItem(null, 0, 0).y, Theme.metrics.titleBarHeight);

            const file = barItem(win, "&File");
            verify(file);
            mouseClick(file);
            const fileMenu = file.menu;
            tryVerify(() => fileMenu.opened);
            mouseClick(fileMenu.itemAt(0));
            tryVerify(() => !fileMenu.visible);
            compare(root.log, ["new"]);
        }

        function test_title_bar_slots() {
            const win = openWindow();
            const share = find(win.bar, i => i.text === "Share");
            verify(share);
            mouseClick(share);
            compare(root.log, ["share"]);
        }

        // The icon is as far from the window's edge as from the bar's top and
        // bottom, in bars of any height, and the menus start after it.
        function test_title_bar_icon_is_centred_in_its_corner_data() {
            return [{ tag: "32", height: 32 }, { tag: "36", height: 36 }, { tag: "46", height: 46 }];
        }
        function test_title_bar_icon_is_centred_in_its_corner(data) {
            const win = openWindow({ frameless: true });
            win.bar.buttonsOnLeft = false;
            const file = barItem(win, "&File");
            compare(file.mapToItem(win.bar, 0, 0).x, 6);    // no icon: no gap for one

            win.bar.height = data.height;
            win.bar.icon = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==";
            const icon = find(win.bar, i => i.objectName === "titleBarIcon");
            verify(icon.visible);
            const corner = (data.height - icon.height) / 2;
            tryVerify(() => icon.mapToItem(win.bar, 0, 0).y === corner);
            compare(icon.mapToItem(win.bar, 0, 0).x, corner);
            tryVerify(() => file.mapToItem(win.bar, 0, 0).x === data.height);   // once the row is laid out
        }

        // Behind a modal popup the window is dimmed with the theme's scrim, a
        // modal menu included; a theme (or an override) decides its colour.
        function test_modal_popups_dim_the_window_with_the_scrim() {
            const win = openWindow();
            const dimmedWith = colour => find(win.bar.Window.contentItem, i => i.color !== undefined
                                                                         && Qt.colorEqual(i.color, colour) && i.visible);
            const popup = createTemporaryObject(modalPopup, win.contentItem);
            popup.open();
            tryVerify(() => dimmedWith(win.theme.palette.scrim) !== null);
            Theme.overrides = ({ scrim: "#80ff0000" });
            tryVerify(() => dimmedWith("#80ff0000") !== null);
            popup.close();

            const m = createTemporaryObject(modalMenu, win.contentItem);
            m.open();
            tryVerify(() => dimmedWith("#80ff0000") !== null);
            m.close();
            Theme.overrides = ({});
        }

        function test_title_bar_is_a_plain_menu_bar_with_the_system_frame() {
            const win = openWindow();
            verify(!win.bar.frameless);
            verify(!win.bar.windowButtons);
            compare(win.bar.title, "");         // the system's title bar shows it already
            win.bar.title = "Custom";
            verify(find(win.bar, i => i.text === "Custom").visible);
            verify(!find(win.bar, i => i.objectName === "windowButtons").visible);
        }

        function test_frameless_window_buttons() {
            const win = openWindow({ frameless: true });
            verify(win.bar.frameless);
            const buttons = find(win.bar, i => i.objectName === "windowButtons");
            verify(buttons.visible);
            compare(buttons.x + buttons.width, win.bar.width);      // they reach the window's corner
            compare(buttons.height, win.bar.height);
            const maximize = buttons.children[1], close = buttons.children[2];

            mouseClick(maximize);
            tryCompare(win, "visibility", Window.Maximized);
            verify(win.bar.maximized);
            mouseClick(maximize);
            tryCompare(win, "visibility", Window.Windowed);

            // (Double-clicking the bar does the same. QtTest's simulated
            // clicks never count as a double tap, so that is on the manual list.)
            win.bar.toggleMaximized();
            tryCompare(win, "visibility", Window.Maximized);
            win.bar.toggleMaximized();
            tryCompare(win, "visibility", Window.Windowed);

            mouseClick(close);
            tryCompare(win, "visible", false);
        }

        function test_frameless_window_has_resize_edges() {
            const win = openWindow({ frameless: true });
            const frame = find(win.bar.parent, i => i.objectName === "resizeFrame");     // over the whole window
            verify(frame);
            verify(frame.visible);
            compare(frame.width, win.width);
            let grips = 0;
            for (let i = 0; i < frame.children.length; ++i)
                if (frame.children[i].edges !== undefined)
                    grips += 1;
            compare(grips, 8);                  // four edges and four corners
            win.showMaximized();
            tryVerify(() => !frame.visible);    // nothing to resize when maximized
        }

        function test_frameless_window_has_rounded_corners() {
            const win = openWindow({ frameless: true });
            const corners = find(win.bar.Window.contentItem, i => i.objectName === "windowCorners");
            verify(corners);
            verify(corners.visible);
            compare(corners.radius, quilt.metrics.windowRadius);
            verify(corners.radius > 0);
            win.showMaximized();
            tryVerify(() => !corners.visible);
            win.showNormal();
            tryVerify(() => corners.visible);
            // An opaque window can't show what is behind its corners.
            win.color = "black";
            compare(corners.radius, 0);
        }

        function test_window_with_the_system_frame_is_not_rounded() {
            const win = openWindow();
            const corners = find(win.bar.Window.contentItem, i => i.objectName === "windowCorners");
            verify(!corners.visible);
        }

        // Qt hands a window's palette on to every item in it, which is too much
        // work for each step of a colour that is being dragged.
        function test_qts_palette_waits_until_a_changing_accent_has_settled() {
            const win = createTemporaryObject(windowComponent, root);
            const before = Qt.color(String(quilt.dark.accent));     // a copy: a colour read from an object follows it
            compare(win.palette.highlight, Theme.palette.accent);
            for (const accent of ["#aa5500", "#00aa55", "#5500aa"]) {
                quilt.dark.accent = accent;
                compare(win.palette.highlight, before);
                compare(win.palette.link, before);
                wait(30);
            }
            tryCompare(win.palette, "highlight", Qt.color("#5500aa"));
            tryCompare(win.palette, "link", Qt.color("#5500aa"));
            quilt.dark.accent = before;
            Theme.dark = false;                 // another theme or mode is one change: no wait
            compare(win.palette.highlight, quilt.light.accent);
            Theme.dark = true;
            compare(win.palette.highlight, before);
        }

        function test_application_window_carries_the_theme() {
            const win = openWindow();
            compare(win.color, Theme.palette.canvas);
            compare(win.palette.highlight, Theme.palette.accent);
            compare(win.palette.text, Theme.palette.text);
        }

        // ---- scroll bar, progress, busy

        function test_scroll_bar_is_an_overlay_that_hides_at_rest() {
            const f = make(scroller);
            const bar = f.bar;
            compare(f.contentItem.width, 200);  // it takes no room from the content
            verify(bar.size < 1);
            verify(bar.contentItem.opacity < 0.01 || !bar.active);
            f.contentY = 300;
            verify(bar.position > 0);
            verify(bar.contentItem.height >= 23.5);     // the thumb is never tiny
            mouseMove(f, 196, 50);
            tryVerify(() => bar.contentItem.opacity > 0.99, 2000);
            mousePress(bar, 5, 40);
            mouseMove(bar, 5, 60, -1, Qt.LeftButton);
            mouseMove(bar, 5, 80, -1, Qt.LeftButton);
            mouseRelease(bar, 5, 80);
            verify(f.contentY > 300);
        }

        function test_progress_bar() {
            const p = make(progress, { value: 0.5 });
            compare(p.height, 4);
            fuzzyCompare(p.position, 0.5, 1e-9);
            p.indeterminate = true;
            verify(p.indeterminate);
        }

        function test_busy_indicator_waits_then_stays() {
            const b = make(busy, { running: false, delay: 100 });
            verify(!b.showing);
            b.running = true;
            wait(30);
            verify(!b.showing);                 // a short wait shows nothing
            b.running = false;
            wait(150);
            verify(!b.showing);

            b.running = true;
            tryVerify(() => b.showing, 1000);
            b.running = false;
            verify(b.showing);                  // it never just flickers
            tryVerify(() => !b.showing, 1000);
        }

        // ---- theme

        function test_theme_switches_and_can_be_overridden() {
            const dark = String(Theme.palette.surface);     // (a colour read from a property stays live)
            Theme.dark = false;
            verify(String(Theme.palette.surface) !== dark);
            verify(Theme.palette.text.hslLightness < 0.3);
            Theme.dark = true;
            compare(String(Theme.palette.surface), dark);

            // A Binding overrides a palette role for as long as it is on, and
            // hands it back to the theme afterwards.
            const b = make(button, { primary: true });
            const accent = String(Theme.palette.accent);
            brand.when = true;
            compare(b.background.fill, Qt.color("#ff8a3d"));
            brand.when = false;
            compare(String(Theme.palette.accent), accent);
            Theme.dark = false;
            verify(String(Theme.palette.accent) !== accent);    // still following the theme
            Theme.dark = true;
        }

        function test_theme_tokens_meet_their_contrast_targets() {
            function luminance(c) {
                const f = x => x <= 0.03928 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4);
                return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
            }
            function contrast(a, b) {
                const la = luminance(a), lb = luminance(b);
                return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05);
            }
            // Every theme in themes/, in each mode it has. A theme may lower a
            // target on purpose (ThemeSpec.contrastTargets), never skip one.
            const defaults = { text: 7, textSecondary: 4.5, textTertiary: 3, accent: 3, driven: 3, error: 3, success: 3, accentInk: 4.5 };
            for (const spec of Catalog.themes) {
                Theme.spec = spec;
                for (const dark of [true, false]) {
                    Theme.dark = dark;
                    if (Theme.instance.dark !== dark)
                        continue;                   // a one-mode theme
                    const p = Theme.palette;
                    const target = role => spec.contrastTargets[role] ?? defaults[role];
                    const tag = spec.name + (dark ? " dark " : " light ");
                    for (const ground of [p.surface, p.control]) {
                        for (const role of ["text", "textSecondary", "textTertiary", "accent", "driven", "error", "success"])
                            verify(contrast(p[role], ground) >= target(role),
                                   tag + role + ": " + contrast(p[role], ground).toFixed(2));
                    }
                    verify(contrast(p.accentInk, p.accent) >= target("accentInk"), tag + "accentInk");
                }
            }
            Theme.spec = quilt;
            Theme.dark = true;
        }

        function test_step_factor() {
            compare(Theme.stepFactor(Qt.NoModifier), 1);
            compare(Theme.stepFactor(Qt.ShiftModifier), 10);
            compare(Theme.stepFactor(Qt.ControlModifier), 0.1);
        }
    }
}
