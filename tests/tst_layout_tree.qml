import QtQuick
import QtTest
import "../Quilt/LayoutTree.js" as Tree

// Unit tests for the pure layout model. No windows are needed.
//
// No window here: the root is the TestCase itself, and each test calls
// LayoutTree's functions directly on plain JS trees. Every function whose
// name starts with test_ is run; compare() and verify() check results.
TestCase {
    name: "LayoutTree"

    // Compact description of a tree, ignoring ids and sizes, e.g.
    // "row(tabs[a,b*],column(tabs[c*],tabs[d*]))" where * marks the current tab.
    function shape(node) {
        if (!node)
            return "null";
        if (node.type === "tabs")
            return "tabs[" + node.panels.map(p => p === node.current ? p + "*" : p).join(",") + "]";
        return node.type + "(" + node.children.map(shape).join(",") + ")";
    }

    // The weights of a split's children, rounded, for comparing.
    function sizes(node) {
        return node.children.map(c => Math.round(c.size * 1000) / 1000);
    }

    // A small sample tree used by several tests.
    function sample() {
        return Tree.parse({
            row: [
                { tabs: ["outliner"], size: 0.2 },
                { column: [ { tabs: ["viewport", "uv"], current: "viewport" }, { tabs: ["timeline"], size: 0.25 } ] },
                { tabs: ["inspector"], size: 0.2 }
            ]
        });
    }

    // ---- parse / serialize -------------------------------------------------

    function test_parse_fills_missing_sizes() {
        const root = sample();
        compare(shape(root), "row(tabs[outliner*],column(tabs[viewport*,uv],tabs[timeline*]),tabs[inspector*])");
        compare(sizes(root), [0.2, 0.6, 0.2]);
        compare(sizes(root.children[1]), [0.75, 0.25]);
    }

    function test_serialize_round_trip() {
        const json = Tree.serialize(sample());
        compare(shape(Tree.parse(json)), shape(sample()));
        compare(JSON.stringify(Tree.serialize(Tree.parse(json))), JSON.stringify(json));
    }

    function test_parse_drops_unknown_and_duplicate_panels() {
        const seen = {};
        const accept = id => { if (id === "ghost" || seen[id]) return false; seen[id] = true; return true; };
        const root = Tree.parse({ row: [ { tabs: ["a", "ghost"] }, { tabs: ["ghost"] }, { tabs: ["a", "b"] } ] }, accept);
        compare(shape(root), "row(tabs[a*],tabs[b*])");
    }

    function test_parse_collapses_and_flattens() {
        const root = Tree.parse({ row: [ { row: [ { tabs: ["a"] }, { tabs: ["b"] } ] }, { column: [ { tabs: ["c"] } ] } ] });
        compare(shape(root), "row(tabs[a*],tabs[b*],tabs[c*])");
        compare(sizes(root), [0.25, 0.25, 0.5]);
    }

    function test_parse_rejects_garbage() {
        compare(Tree.parse(null), null);
        compare(Tree.parse({ foo: 1 }), null);
        compare(Tree.parse({ row: [] }), null);
        compare(Tree.parse({ tabs: [] }), null);
    }

    // ---- insert / remove ---------------------------------------------------

    function test_insert_tab_appends_and_activates() {
        let root = sample();
        const s = Tree.findStackOf(root, "timeline");
        root = Tree.insertTab(root, s.id, "console", -1);
        compare(shape(s), "tabs[timeline,console*]");
        root = Tree.insertTab(root, s.id, "log", 0, false);
        compare(shape(s), "tabs[log,timeline,console*]");
    }

    function test_insert_tab_reorders_within_stack() {
        let root = Tree.parse({ tabs: ["a", "b", "c"] });
        root = Tree.insertTab(root, root.id, "a", 3);
        compare(root.panels, ["b", "c", "a"]);
        root = Tree.insertTab(root, root.id, "a", 0);
        compare(root.panels, ["a", "b", "c"]);
        root = Tree.insertTab(root, root.id, "c", 1);
        compare(root.panels, ["a", "c", "b"]);
    }

    function test_remove_tab_keeps_stack() {
        let root = sample();
        root = Tree.removePanel(root, "viewport");
        compare(shape(root), "row(tabs[outliner*],column(tabs[uv*],tabs[timeline*]),tabs[inspector*])");
    }

    function test_remove_last_tab_collapses_and_gives_space_to_neighbour() {
        let root = sample();
        root = Tree.removePanel(root, "timeline");
        compare(shape(root), "row(tabs[outliner*],tabs[viewport*,uv],tabs[inspector*])");
        compare(sizes(root), [0.2, 0.6, 0.2]);
        root = Tree.removePanel(root, "inspector");
        compare(sizes(root), [0.2, 0.8]);
        root = Tree.removePanel(root, "outliner");
        compare(shape(root), "tabs[viewport*,uv]");
        root = Tree.removePanel(Tree.removePanel(root, "uv"), "viewport");
        compare(root, null);
    }

    function test_remove_unknown_panel_is_harmless() {
        const root = sample();
        compare(Tree.removePanel(root, "nope"), root);
        compare(Tree.removePanel(null, "nope"), null);
    }

    // ---- split / edge ------------------------------------------------------

    function test_split_wraps_stack_in_new_split() {
        let root = sample();
        const vp = Tree.findStackOf(root, "viewport");
        root = Tree.splitAt(root, vp.id, "graph", "right");
        compare(shape(root.children[1]), "column(row(tabs[viewport*,uv],tabs[graph*]),tabs[timeline*])");
        compare(sizes(root.children[1].children[0]), [0.5, 0.5]);
    }

    function test_split_inserts_into_matching_parent() {
        let root = sample();
        const ins = Tree.findStackOf(root, "inspector");
        root = Tree.splitAt(root, ins.id, "props", "left");
        compare(shape(root), "row(tabs[outliner*],column(tabs[viewport*,uv],tabs[timeline*]),tabs[props*],tabs[inspector*])");
        compare(sizes(root), [0.2, 0.6, 0.1, 0.1]);
    }

    function test_split_root_stack() {
        let root = Tree.parse({ tabs: ["a"] });
        root = Tree.splitAt(root, root.id, "b", "top");
        compare(shape(root), "column(tabs[b*],tabs[a*])");
    }

    function test_dock_at_edge() {
        let root = sample();
        root = Tree.dockAtEdge(root, "console", "bottom", 0.3);
        compare(root.type, "column");
        compare(shape(root.children[1]), "tabs[console*]");
        compare(sizes(root), [0.7, 0.3]);
        // Same orientation as the root: joins the existing split, taking
        // its space from the largest child.
        root = Tree.dockAtEdge(root, "toolbar", "top", 0.1);
        compare(root.children.length, 3);
        compare(shape(root.children[0]), "tabs[toolbar*]");
        compare(sizes(root), [0.1, 0.6, 0.3]);
        // No child has room to spare: everyone shrinks.
        let even = Tree.parse({ row: [ { tabs: ["a"] }, { tabs: ["b"] }, { tabs: ["c"] }, { tabs: ["d"] } ] });
        even = Tree.dockAtEdge(even, "e", "left", 0.2);
        compare(sizes(even), [0.2, 0.2, 0.2, 0.2, 0.2]);
        compare(shape(Tree.dockAtEdge(null, "x", "left")), "tabs[x*]");
    }

    // ---- hints -------------------------------------------------------------

    function test_place_by_hint_builds_ide_layout() {
        let root = null;
        root = Tree.placeByHint(root, "viewport", { side: "center" });
        root = Tree.placeByHint(root, "uv", { side: "center", activate: false });
        root = Tree.placeByHint(root, "outliner", { side: "left", fraction: 0.2 });
        root = Tree.placeByHint(root, "inspector", { side: "right", fraction: 0.25 });
        root = Tree.placeByHint(root, "settings", { side: "right", group: ["inspector", "settings"], activate: false });
        root = Tree.placeByHint(root, "timeline", { side: "bottom", fraction: 0.25 });
        compare(shape(root), "column(row(tabs[outliner*],tabs[viewport*,uv],tabs[inspector*,settings]),tabs[timeline*])");
        compare(sizes(root), [0.75, 0.25]);
        compare(sizes(root.children[0]), [0.2, 0.55, 0.25]);
    }

    function test_place_center_joins_largest_stack() {
        let root = Tree.parse({ row: [ { tabs: ["a"], size: 0.3 }, { tabs: ["b"], size: 0.7 } ] });
        root = Tree.placeByHint(root, "c", { side: "center" });
        compare(shape(root), "row(tabs[a*],tabs[b,c*])");
    }

    // ---- drops ---------------------------------------------------------------

    function test_drop_noops() {
        const root = sample();
        const out = Tree.findStackOf(root, "outliner");
        const vp = Tree.findStackOf(root, "viewport");
        verify(Tree.isNoop(root, "outliner", { kind: "tab", stackId: out.id, index: -1 }));
        verify(Tree.isNoop(root, "outliner", { kind: "split", stackId: out.id, side: "left" }));
        verify(Tree.isNoop(root, "viewport", { kind: "tab", stackId: vp.id, index: 0 }));
        verify(Tree.isNoop(root, "viewport", { kind: "tab", stackId: vp.id, index: 1 }));
        verify(!Tree.isNoop(root, "viewport", { kind: "tab", stackId: vp.id, index: 2 }));
        verify(!Tree.isNoop(root, "viewport", { kind: "split", stackId: vp.id, side: "left" }));
        const single = Tree.parse({ tabs: ["a"] });
        verify(Tree.isNoop(single, "a", { kind: "edge", side: "left" }));
    }

    function test_drop_moves_between_stacks() {
        let root = sample();
        const ins = Tree.findStackOf(root, "inspector");
        root = Tree.applyDrop(root, "uv", { kind: "tab", stackId: ins.id, index: 0 });
        compare(shape(root), "row(tabs[outliner*],column(tabs[viewport*],tabs[timeline*]),tabs[uv*,inspector])");
    }

    function test_drop_split_of_own_stack_with_other_tabs() {
        let root = sample();
        const vp = Tree.findStackOf(root, "viewport");
        root = Tree.applyDrop(root, "uv", { kind: "split", stackId: vp.id, side: "bottom" });
        compare(shape(root.children[1]), "column(tabs[viewport*],tabs[uv*],tabs[timeline*])");
    }

    function test_drop_single_panel_next_to_sibling_collapses_source() {
        let root = sample();
        const vp = Tree.findStackOf(root, "viewport");
        root = Tree.applyDrop(root, "outliner", { kind: "split", stackId: vp.id, side: "left" });
        compare(shape(root), "row(column(row(tabs[outliner*],tabs[viewport*,uv]),tabs[timeline*]),tabs[inspector*])");
    }

    function test_drop_to_edge_and_empty() {
        let root = sample();
        root = Tree.applyDrop(root, "timeline", { kind: "edge", side: "bottom", fraction: 0.2 });
        compare(shape(root), "column(row(tabs[outliner*],tabs[viewport*,uv],tabs[inspector*]),tabs[timeline*])");
        compare(shape(Tree.applyDrop(null, "x", { kind: "empty" })), "tabs[x*]");
    }

    // Several tabs dragged together, by their group's header.
    function test_group_drop_keeps_order_and_current() {
        const fresh = () => Tree.parse({ row: [ { tabs: ["a", "b", "c"], current: "b" }, { tabs: ["d", "e"] } ] });
        const drop = (root, ids, target) => shape(Tree.applyDrop(root, ids, target, undefined, "b"));
        let root = fresh();
        compare(drop(root, ["a", "b", "c"], { kind: "split", stackId: Tree.findStackOf(root, "d").id, side: "bottom" }),
                "column(tabs[d*,e],tabs[a,b*,c])");
        root = fresh();
        compare(drop(root, ["a", "b", "c"], { kind: "tab", stackId: Tree.findStackOf(root, "d").id, index: 1 }),
                "tabs[d,a,b*,c,e]");
        root = fresh();
        compare(drop(root, ["a", "b", "c"], { kind: "edge", side: "right", fraction: 0.25 }),
                "row(tabs[d*,e],tabs[a,b*,c])");
        // One tab stays behind: the rest can also split off beside it.
        root = fresh();
        compare(drop(root, ["a", "b"], { kind: "split", stackId: Tree.findStackOf(root, "c").id, side: "top" }),
                "row(column(tabs[a,b*],tabs[c*]),tabs[d*,e])");
    }

    function test_group_drop_noops() {
        const root = Tree.parse({ row: [ { tabs: ["a", "b", "c"] }, { tabs: ["d"] } ] });
        const own = Tree.findStackOf(root, "a").id;
        verify(Tree.isNoop(root, ["a", "b", "c"], { kind: "split", stackId: own, side: "left" }));
        verify(!Tree.isNoop(root, ["a", "b"], { kind: "split", stackId: own, side: "left" }));
        verify(Tree.isNoop(root, ["a", "b"], { kind: "tab", stackId: own, index: 3 }));
        verify(!Tree.isNoop(root, ["a", "b"], { kind: "edge", side: "left" }));
        const single = Tree.parse({ tabs: ["a", "b"] });
        verify(Tree.isNoop(single, ["a", "b"], { kind: "edge", side: "left" }));
    }

    function test_drop_onto_missing_stack_never_loses_panel() {
        let root = sample();
        root = Tree.applyDrop(root, "uv", { kind: "tab", stackId: "stack-gone", index: -1 });
        verify(Tree.findStackOf(root, "uv") !== null);
    }

    // ---- dividers ------------------------------------------------------------

    function test_dividers_part_only_panels_of_the_same_colour() {
        // a | b   each 300 high over c, which spans both; tab strips of 30.
        const root = Tree.parse({ column: [ { row: [ { tabs: ["a"] }, { tabs: ["b"] } ] }, { tabs: ["c"] } ] });
        const l = Tree.computeLayout(root, 800, 600, { gap: 0 });
        const id = p => Tree.findStackOf(root, p).id;
        const lines = (p, content) => Tree.dividers(l, id(p), 30, s => {
            const name = Tree.findStack(root, s).panels[0];
            return { strip: "grey", content: content[name] || "grey" };
        });
        // All one colour: a line along every shared edge, none at the window's.
        compare(lines("a", {}), []);
        compare(lines("b", {}), [{ x: 0, y: 0, width: 1, height: 300 }]);
        compare(lines("c", {}), [{ x: 0, y: 0, width: 400, height: 1 }, { x: 400, y: 0, width: 400, height: 1 }]);
        // `a` has its own colour: a line only beside its tab strip.
        compare(lines("b", { a: "black" }), [{ x: 0, y: 0, width: 1, height: 30 }]);
        compare(lines("c", { a: "black" }), [{ x: 400, y: 0, width: 400, height: 1 }]);
        // Two of the same other colour need the line again.
        compare(lines("b", { a: "black", b: "black" }), [{ x: 0, y: 0, width: 1, height: 300 }]);
        // Panels with a gap between them don't touch.
        const apart = Tree.computeLayout(root, 804, 604, { gap: 4 });
        compare(Tree.dividers(apart, id("b"), 30, () => ({ strip: "grey", content: "grey" })), []);
    }

    function test_dividers_where_tab_strips_are_not_level() {
        // b is beside both a and c, so c's tab strip meets b's content.
        const root = Tree.parse({ row: [ { column: [ { tabs: ["a"] }, { tabs: ["c"] } ] }, { tabs: ["b"] } ] });
        const l = Tree.computeLayout(root, 800, 600, { gap: 0 });
        const b = Tree.findStackOf(root, "b").id;
        const colors = s => ({ strip: "grey", content: s === b ? "black" : "grey" });
        compare(Tree.dividers(l, b, 30, colors), [{ x: 0, y: 0, width: 1, height: 30 }]);
    }

    // ---- geometry ------------------------------------------------------------

    function test_distribute_proportional() {
        compare(Tree.distribute([0.25, 0.75], [0, 0], [Infinity, Infinity], 400), [100, 300]);
    }

    function test_distribute_respects_min_and_max() {
        const s = Tree.distribute([0.1, 0.45, 0.45], [150, 0, 0], [Infinity, Infinity, 100], 1000);
        compare(s[0], 150);
        compare(s[2], 100);
        compare(s[1], 750);
    }

    function test_distribute_overflow_scales_minimums() {
        compare(Tree.distribute([0.5, 0.5], [300, 100], [Infinity, Infinity], 200), [150, 50]);
    }

    function test_distribute_all_at_max_shares_leftover() {
        const s = Tree.distribute([0.5, 0.5], [0, 0], [100, 100], 400);
        compare(s[0] + s[1], 400);
    }

    function test_compute_layout_rects_and_handles() {
        const root = Tree.parse({ row: [ { tabs: ["a"], size: 0.25 }, { tabs: ["b"] } ] });
        const l = Tree.computeLayout(root, 404, 300, { gap: 4 });
        const a = l.rects[root.children[0].id], b = l.rects[root.children[1].id];
        compare([a.x, a.width, b.x, b.width], [0, 100, 104, 300]);
        const h = l.handles[root.id + ":0"];
        compare([h.x, h.width, h.height, h.horizontal], [100, 4, 300, true]);
        compare(l.stackIds.length, 2);
    }

    function test_compute_layout_honours_minimums() {
        const mins = { a: 200, b: 0 };
        const opts = { gap: 0, tabHeight: 30, constraints: id => ({ minimumWidth: mins[id], minimumHeight: 50,
                                                                     maximumWidth: Infinity, maximumHeight: Infinity }) };
        const root = Tree.parse({ row: [ { tabs: ["a"], size: 0.1 }, { tabs: ["b"] } ] });
        const l = Tree.computeLayout(root, 1000, 500, opts);
        compare(l.rects[root.children[0].id].width, 200);
        compare(Tree.minimumSize(root, opts).width, 200);
        compare(Tree.minimumSize(root, opts).height, 80);
    }

    function test_compute_layout_maximized() {
        const root = sample();
        const vp = Tree.findStackOf(root, "viewport");
        const l = Tree.computeLayout(root, 800, 600, { maximized: vp.id });
        compare(l.stackIds, [vp.id]);
        compare(l.rects[vp.id].width, 800);
        compare(Object.keys(l.handles).length, 0);
    }

    function test_resize_moves_only_the_adjacent_pair() {
        const root = Tree.parse({ row: [ { tabs: ["a"] }, { tabs: ["b"] }, { tabs: ["c"] } ] });
        const opts = { gap: 0 };
        const l = Tree.computeLayout(root, 900, 100, opts);
        const st = Tree.beginResize(root, l, root.id, 0, opts);
        Tree.applyResize(st, 100);
        const l2 = Tree.computeLayout(root, 900, 100, opts);
        compare(l2.rects[root.children[0].id].width, 400);
        compare(l2.rects[root.children[1].id].width, 200);
        compare(l2.rects[root.children[2].id].width, 300);
    }

    function test_resize_clamps_to_limits() {
        const opts = { gap: 0, constraints: id => ({ minimumWidth: id === "b" ? 250 : 50, minimumHeight: 0,
                                                     maximumWidth: id === "a" ? 400 : Infinity, maximumHeight: Infinity }) };
        const root = Tree.parse({ row: [ { tabs: ["a"] }, { tabs: ["b"] } ] });
        const l = Tree.computeLayout(root, 600, 100, opts);
        const st = Tree.beginResize(root, l, root.id, 0, opts);
        Tree.applyResize(st, 1000);
        let l2 = Tree.computeLayout(root, 600, 100, opts);
        compare(l2.rects[root.children[0].id].width, 350);     // stopped by b's minimum
        Tree.applyResize(st, -1000);
        l2 = Tree.computeLayout(root, 600, 100, opts);
        compare(l2.rects[root.children[0].id].width, 50);      // stopped by a's minimum
    }

    // ---- pulling a split line past a panel's minimum ---------------------------

    // Follows a pointer to each of these distances past a minimum of 220 px.
    function pulled(...distances) { return pulledAt(220, ...distances); }
    function pulledAt(minimum, ...distances) {
        const state = Tree.startPull();
        distances.forEach(past => Tree.followPull(state, past, minimum));
        return state;
    }

    // How far such a panel gives way for a pointer that far on.
    function give(distance) { return 44 * (1 - Math.exp(-0.65 * distance / 44)); }

    function test_pull_gives_way_less_and_less() {
        compare(pulled(0).size, 220);
        fuzzyCompare(pulled(10).size, 220 - give(10), 0.001);
        fuzzyCompare(pulled(109).size, 220 - give(109), 0.001);
        const first = 220 - pulled(10).size, second = pulled(10).size - pulled(20).size;
        verify(first > second && second > 0);
        // It still moves shortly before it shuts, so that it never seems stuck.
        verify(pulled(80).size - pulled(100).size > 3);
    }

    function test_pull_shuts_halfway_across_the_panel() {
        verify(!pulled(109).shut);
        verify(pulled(110).shut);
        compare(pulled(110).size, 0);
        verify(!pulledAt(400, 199).shut);
        verify(pulledAt(400, 200).shut);
        // A small one takes 60 px all the same, or it would shut too easily.
        for (const minimum of [120, 80, 44]) {
            verify(!pulledAt(minimum, 59).shut);
            verify(pulledAt(minimum, 60).shut);
        }
    }

    function test_pull_opens_on_the_way_back() {
        // 20 px before the middle of the panel...
        verify(pulled(110, 91).shut);
        verify(!pulled(110, 90).shut);
        verify(pulledAt(120, 60, 41).shut);
        verify(!pulledAt(120, 60, 40).shut);
        // ...or 64 px back from the furthest the pointer got.
        verify(pulled(200, 137).shut);
        verify(!pulled(200, 136).shut);
        verify(pulled(120, 200, 137).shut);
    }

    function test_pull_shows_the_way_back_while_shut() {
        fuzzyCompare(pulled(160, 140).size, give(20), 0.001);
        compare(pulled(160, 140, 170).size, 0);
    }

    function test_pull_resists_again_from_where_it_opened() {
        compare(pulled(200, 136).size, 220);
        fuzzyCompare(pulled(200, 136, 146).size, 220 - give(10), 0.001);
        // It takes 40 px more to shut it again, or half the panel if that is further.
        verify(!pulled(200, 136, 175).shut);
        verify(pulled(200, 136, 176).shut);
        verify(!pulled(200, 136, 10, 109).shut);
        verify(pulled(200, 136, 10, 110).shut);
        // Once the pointer has been back to the minimum it starts over.
        fuzzyCompare(pulled(200, 0, 10).size, 220 - give(10), 0.001);
    }

    function test_pull_progress() {
        compare(pulled(0).progress, 0);
        compare(pulled(55).progress, 0.5);
        compare(pulled(110).progress, 0);
        compare(pulled(200, 136).progress, 0);
        compare(pulled(200, 136, 156).progress, 0.5);
    }

    // The panels that each direction of a line would close. `states` are its handles.
    function closes(states, canClose, alone) {
        const found = Tree.pullable(states, canClose || (() => true), alone);
        return [found.a, found.b].map(end => end ? end.map(one => Tree.panelIds(one.node).join("+")).join(" ") : "");
    }
    // The same for the handle between a tree's first two children.
    function ends(json, canClose, alone) {
        const root = Tree.parse(json), l = Tree.computeLayout(root, 900, 900, { gap: 0 });
        return closes([Tree.beginResize(root, l, root.id, 0, { gap: 0 })], canClose, alone);
    }
    // And for every upright handle of a tree, as one line.
    function lineEnds(root, opts, alone) {
        const l = Tree.computeLayout(root, 800, 600, opts);
        return closes(verticalHandles(l).map(k => Tree.beginResize(root, l, l.handles[k].splitId, l.handles[k].index, opts)), null, alone);
    }

    function test_a_pull_closes_what_the_line_touches() {
        compare(ends({ row: [ { tabs: ["a"] }, { tabs: ["b"] } ] }), ["a", "b"]);
        compare(ends({ column: [ { tabs: ["a"] }, { tabs: ["b"] } ] }), ["a", "b"]);
        // All the tabs of a group, and everything along the line.
        compare(ends({ row: [ { tabs: ["a", "tab"] }, { tabs: ["b"] } ] }), ["a+tab", "b"]);
        compare(ends({ row: [ { tabs: ["a"] }, { column: [ { tabs: ["b"] }, { tabs: ["c"] } ] } ] }), ["a", "b+c"]);
        // Not if one of them has another behind it, which the line doesn't touch.
        compare(ends({ row: [ { tabs: ["a"] }, { column: [ { row: [ { tabs: ["b"] }, { tabs: ["behind"] } ] }, { tabs: ["c"] } ] } ] }), ["a", ""]);
        // Not if one of them can't close.
        compare(ends({ row: [ { tabs: ["a"] }, { tabs: ["b"] } ] }, id => id !== "b"), ["a", ""]);
        compare(ends({ row: [ { tabs: ["a", "tab"] }, { column: [ { tabs: ["b"] }, { tabs: ["c"] } ] } ] }, id => id !== "tab" && id !== "c"), ["", ""]);
    }

    function test_a_line_of_several_handles_closes_what_is_along_it() {
        compare(lineEnds(gridRows(), { gap: 0 }), ["a c", "b d"]);
        // The line stops where the largest minimum is, and takes the others along.
        const opts = { gap: 0, constraints: id => ({ minimumWidth: id === "a" ? 200 : 50, minimumHeight: 0,
                                                     maximumWidth: Infinity, maximumHeight: Infinity }) };
        compare(lineEnds(gridRows(), opts), ["a c", "b d"]);
    }

    // Moving the line can bring only the narrow one to its minimum. The wide one
    // has room left, so nobody has asked to close it.
    function test_a_line_closes_only_panels_of_one_size() {
        const root = Tree.parse({ column: [ { row: [ { tabs: ["a"], size: 0.5 }, { tabs: ["b"], size: 0.2 }, { tabs: ["c"], size: 0.3 } ] },
                                            { row: [ { tabs: ["d"], size: 0.5 }, { tabs: ["e"], size: 0.5 } ] } ] });
        const l = Tree.computeLayout(root, 800, 600, { gap: 0 });
        compare(closes(root.children.map(row => Tree.beginResize(root, l, row.id, 0, { gap: 0 }))), ["a d", ""]);
    }

    // A Ctrl-drag, which is for one panel.
    function test_a_pull_can_be_for_one_panel_alone() {
        compare(ends({ row: [ { tabs: ["a", "tab"] }, { column: [ { tabs: ["b"] }, { tabs: ["c"] } ] } ] }, null, true), ["a+tab", ""]);
        compare(lineEnds(gridRows(), { gap: 0 }, true), ["", ""]);
    }

    function test_a_panel_kept_big_by_its_neighbour_is_not_pulled_shut() {
        const opts = { gap: 0, constraints: id => ({ minimumWidth: 50, minimumHeight: 0,
                                                     maximumWidth: id === "b" ? 400 : Infinity, maximumHeight: Infinity }) };
        const root = Tree.parse({ row: [ { tabs: ["a"] }, { tabs: ["b"] } ] });
        const l = Tree.computeLayout(root, 600, 100, opts);
        compare(closes([Tree.beginResize(root, l, root.id, 0, opts)]), ["", "b"]);
    }

    function test_a_squeezed_layout_leaves_the_tree_alone() {
        const root = Tree.parse({ row: [ { tabs: ["a"] }, { tabs: ["b"] }, { tabs: ["c"] } ] });
        const before = JSON.stringify(root), ids = root.children.map(c => c.id);
        const widths = squeeze => {
            const l = Tree.computeLayout(root, 912, 100, { gap: 6, squeeze: squeeze });
            compare(l.handles[root.id + ":0"].x, l.rects[ids[0]].width);
            return ids.map(id => l.rects[id].width);
        };
        compare(widths(null), [300, 300, 300]);
        compare(widths([]), [300, 300, 300]);
        compare(widths([{ id: ids[1], into: ids[0], size: 40 }]), [560, 40, 300]);
        compare(widths([{ id: ids[1], into: ids[2], size: 0 }]), [300, 0, 600]);
        compare(widths([{ id: "gone", into: ids[2], size: 0 }]), [300, 300, 300]);
        compare(JSON.stringify(root), before);
    }

    function test_several_squeezed_at_once() {
        const root = gridRows(), rows = root.children;
        const l = Tree.computeLayout(root, 800, 600, { gap: 0, squeeze: rows.map(row => ({ id: row.children[0].id, into: row.children[1].id, size: 30 })) });
        compare(rows.map(row => row.children.map(c => l.rects[c.id].width)), [[30, 770], [30, 770]]);
    }

    function test_restore_resize_is_exact() {
        const root = Tree.parse({ row: [ { tabs: ["a"], size: 0.123456 }, { tabs: ["b"] } ] });
        const l = Tree.computeLayout(root, 777, 100, { gap: 0 }), before = root.children.map(c => c.size);
        const st = Tree.beginResize(root, l, root.id, 0, { gap: 0 });
        Tree.applyResize(st, 100);
        verify(root.children[0].size !== before[0]);
        Tree.restoreResize(st);
        compare(root.children.map(c => c.size), before);
    }

    function test_the_space_of_a_removed_panel_goes_to_the_side_asked_for() {
        const without = (id, side) => sizes(Tree.removePanel(Tree.parse(
            { row: [ { tabs: ["a"], size: 0.2 }, { tabs: ["b"], size: 0.3 }, { tabs: ["c"], size: 0.5 } ] }), id, side));
        compare(without("b"), [0.5, 0.5]);
        compare(without("b", "left"), [0.5, 0.5]);
        compare(without("b", "right"), [0.2, 0.8]);
        // There is nothing on that side, or it is not a side of this split.
        compare(without("a", "left"), [0.5, 0.5]);
        compare(without("c", "right"), [0.2, 0.8]);
        compare(without("b", "bottom"), [0.5, 0.5]);
        const column = Tree.removePanel(Tree.parse({ column: [ { tabs: ["a"], size: 0.2 }, { tabs: ["b"], size: 0.3 },
                                                               { tabs: ["c"], size: 0.5 } ] }), "b", "bottom");
        compare(sizes(column), [0.2, 0.8]);
    }

    // ---- panels that can't share a tab group ---------------------------------

    function soloTools(id) { return id !== "tools"; }

    function test_solo_panel_never_joins_a_group() {
        let root = Tree.placeByHint(null, "outliner", { side: "left", canShare: soloTools });
        root = Tree.placeByHint(root, "tools", { side: "left", group: ["outliner", "tools"], canShare: soloTools });
        compare(shape(root), "row(tabs[tools*],tabs[outliner*])");
        // ...and nobody joins it: the next Left panel tabs with the outliner.
        root = Tree.placeByHint(root, "layers", { side: "left", group: ["tools", "outliner", "layers"], canShare: soloTools });
        compare(shape(root), "row(tabs[tools*],tabs[outliner,layers*])");
    }

    function test_solo_centre_panel_splits_the_largest_stack() {
        let root = Tree.parse({ tabs: ["viewport"] });
        root = Tree.placeByHint(root, "tools", { side: "center", canShare: soloTools });
        compare(shape(root), "row(tabs[viewport*],tabs[tools*])");
        // Centre panels skip the solo stack when looking for the largest.
        root = Tree.placeByHint(Tree.parse({ row: [ { tabs: ["tools"], size: 0.8 }, { tabs: ["a"] } ] }), "b",
                                { side: "center", canShare: soloTools });
        compare(shape(root), "row(tabs[tools*],tabs[a,b*])");
    }

    function test_tab_drop_on_solo_becomes_split() {
        let root = Tree.parse({ row: [ { tabs: ["tools"] }, { tabs: ["a", "b"] } ] });
        root = Tree.applyDrop(root, "b", { kind: "tab", stackId: Tree.findStackOf(root, "tools").id, index: -1 }, soloTools);
        compare(shape(root), "row(tabs[tools*],tabs[b*],tabs[a*])");
    }

    function test_separate_solo_from_json() {
        const root = Tree.separateSolo(Tree.parse({ tabs: ["a", "tools", "b"] }), soloTools);
        compare(shape(root), "row(tabs[a*,b],tabs[tools*])");
    }

    function test_hit_test_on_solo_stack_always_splits() {
        const root = Tree.parse({ row: [ { tabs: ["tools"] }, { tabs: ["b"] } ] });
        const l = Tree.computeLayout(root, 800, 600, { gap: 0 });
        const opts = { tabHeight: 30, canTab: id => id !== root.children[0].id, tabIndexAt: () => 0 };
        let t = Tree.hitTest(root, l, 800, 600, 200, 300, opts);        // centre of the solo stack
        compare(t.kind, "split");
        t = Tree.hitTest(root, l, 800, 600, 200, 10, opts);             // its header
        compare([t.kind, t.side], ["split", "top"]);
        t = Tree.hitTest(root, l, 800, 600, 600, 300, opts);            // the other stack still tabs
        compare(t.kind, "tab");
    }

    // ---- lines of split handles ------------------------------------------------

    // 2x2 grid as two rows: the middle vertical line is two handles.
    function gridRows() {
        return Tree.parse({ column: [ { row: [ { tabs: ["a"] }, { tabs: ["b"] } ] },
                                      { row: [ { tabs: ["c"] }, { tabs: ["d"] } ] } ] });
    }

    // The same grid as two columns: the middle vertical line is one handle.
    function gridColumns() {
        return Tree.parse({ row: [ { column: [ { tabs: ["a"] }, { tabs: ["c"] } ] },
                                   { column: [ { tabs: ["b"] }, { tabs: ["d"] } ] } ] });
    }

    // The handles of a layout that are vertical lines (a row's dividers).
    function verticalHandles(l) {
        return Object.keys(l.handles).filter(k => l.handles[k].horizontal).sort();
    }

    function test_handle_at() {
        const root = gridRows();
        const l = Tree.computeLayout(root, 804, 604, { gap: 4 });
        const top = root.children[0].id + ":0";
        compare(Tree.handleAt(l, 401, 100, 8), top);
        compare(Tree.handleAt(l, 405, 100, 8), top);                    // within the grab area
        compare(Tree.handleAt(l, 420, 100, 8), "");
        compare(Tree.handleAt(l, 200, 301, 8), root.id + ":0");
    }

    function test_aligned_handles_form_one_line() {
        const root = gridRows();
        const l = Tree.computeLayout(root, 804, 604, { gap: 4 });
        const v = verticalHandles(l);
        compare(v.length, 2);
        compare(Tree.linkedHandles(l, v[0], { gap: 4 }).sort(), v);
        compare(Tree.linkedHandles(l, root.id + ":0", { gap: 4 }), [root.id + ":0"]);
        // Side-by-side handles of one row are parallel, not one line.
        const three = Tree.parse({ row: [ { tabs: ["a"] }, { tabs: ["b"] }, { tabs: ["c"] } ] });
        const l3 = Tree.computeLayout(three, 900, 600, { gap: 0 });
        compare(Tree.linkedHandles(l3, three.id + ":0", { gap: 0 }), [three.id + ":0"]);
    }

    function test_misaligned_handles_are_snap_candidates() {
        const root = gridRows();
        root.children[0].children[0].size = 0.45;
        root.children[0].children[1].size = 0.55;
        const l = Tree.computeLayout(root, 804, 604, { gap: 4 });
        const top = root.children[0].id + ":0", bottom = root.children[1].id + ":0";
        compare(Tree.linkedHandles(l, top, { gap: 4 }), [top]);
        const c = Tree.snapCandidates(l, [top], { gap: 4 });
        compare(c.length, 1);
        compare(c[0].key, bottom);
        compare(c[0].pos, l.handles[bottom].x + 2);
    }

    function test_line_resize_moves_together_and_stops_together() {
        const mins = { a: 100, b: 0, c: 0, d: 300 };
        const opts = { gap: 0, constraints: id => ({ minimumWidth: mins[id], minimumHeight: 0,
                                                     maximumWidth: Infinity, maximumHeight: Infinity }) };
        const root = gridRows();
        const l = Tree.computeLayout(root, 800, 600, opts);
        const states = verticalHandles(l).map(k => Tree.beginResize(root, l, l.handles[k].splitId, l.handles[k].index, opts));
        compare(Tree.lineRange(states), [-300, 100]);                   // a's minimum / d's minimum
        compare(Tree.applyLineResize(states, 250), 100);
        const l2 = Tree.computeLayout(root, 800, 600, opts);
        verify(Math.abs(l2.rects[Tree.findStackOf(root, "a").id].width - 500) <= 1);
        verify(Math.abs(l2.rects[Tree.findStackOf(root, "c").id].width - 500) <= 1);
    }

    function test_isolate_segment_restructures_but_keeps_geometry() {
        const root = gridColumns();
        const l = Tree.computeLayout(root, 804, 604, { gap: 4 });
        const key = root.id + ":0";
        compare(Tree.sharedCuts(root, l, key).length, 1);
        const seg = Tree.segmentAt(root, l, key, 100);
        compare([seg.y, seg.height], [0, 302]);
        const before = {};
        ["a", "b", "c", "d"].forEach(p => before[p] = JSON.stringify(l.rects[Tree.findStackOf(root, p).id]));

        const out = Tree.isolateSegment(root, l, key);
        compare(shape(out), "column(row(tabs[a*],tabs[b*]),row(tabs[c*],tabs[d*]))");
        const l2 = Tree.computeLayout(out, 804, 604, { gap: 4 });
        ["a", "b", "c", "d"].forEach(p => compare(JSON.stringify(l2.rects[Tree.findStackOf(out, p).id]), before[p]));
    }

    function test_isolate_segment_with_partial_cuts() {
        let root = Tree.parse({ row: [ { column: [ { tabs: ["a"], size: 0.5 }, { tabs: ["c"], size: 0.25 }, { tabs: ["e"] } ] },
                                       { column: [ { tabs: ["b"], size: 0.5 }, { tabs: ["d"] } ] } ] });
        const l = Tree.computeLayout(root, 800, 800, { gap: 0 });
        root = Tree.isolateSegment(root, l, root.id + ":0");
        compare(shape(root), "column(row(tabs[a*],tabs[b*]),row(column(tabs[c*],tabs[e*]),tabs[d*]))");
    }

    function test_isolate_segment_without_cuts_returns_null() {
        const root = gridRows();
        const l = Tree.computeLayout(root, 800, 600, { gap: 0 });
        compare(Tree.isolateSegment(root, l, root.children[0].id + ":0"), null);
        compare(shape(root), "column(row(tabs[a*],tabs[b*]),row(tabs[c*],tabs[d*]))");
    }

    // ---- hit testing ---------------------------------------------------------

    function test_hit_test_zones() {
        const root = Tree.parse({ row: [ { tabs: ["a"] }, { tabs: ["b"] } ] });
        const l = Tree.computeLayout(root, 800, 600, { gap: 0 });
        const opts = { tabHeight: 30, indicatorSize: 36, indicatorInset: 8, tabIndexAt: () => 1 };
        const a = root.children[0].id;

        let t = Tree.hitTest(root, l, 800, 600, 200, 330, opts);          // middle of a
        compare([t.kind, t.stackId, t.index], ["tab", a, -1]);
        t = Tree.hitTest(root, l, 800, 600, 380, 330, opts);              // right edge of a
        compare([t.kind, t.stackId, t.side], ["split", a, "right"]);
        compare(t.rect.width, 200);
        t = Tree.hitTest(root, l, 800, 600, 200, 590, opts);              // bottom edge of a
        compare([t.kind, t.side], ["split", "bottom"]);
        t = Tree.hitTest(root, l, 800, 600, 200, 10, opts);               // a's tab bar
        compare([t.kind, t.inTabBar, t.index], ["tab", true, 1]);
        t = Tree.hitTest(root, l, 800, 600, 20, 300, opts);               // left edge indicator
        compare([t.kind, t.side, t.rect.width], ["edge", "left", 200]);
        t = Tree.hitTest(null, null, 800, 600, 5, 5, opts);
        compare(t.kind, "empty");
    }

    function test_hit_test_gap_returns_null() {
        const root = Tree.parse({ row: [ { tabs: ["a"] }, { tabs: ["b"] } ] });
        const l = Tree.computeLayout(root, 804, 600, { gap: 4 });
        compare(Tree.hitTest(root, l, 804, 600, 401, 200, { tabHeight: 30 }), null);
    }
}
