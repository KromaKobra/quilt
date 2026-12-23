.pragma library

// LayoutTree.js: the docking layout engine. A shared JavaScript library
// (`.pragma library`: one copy for the whole app) imported by DockArea.qml,
// DockManager.qml, DockStack.qml and SplitHandles.qml as `Tree`.
//
// WHAT IT MODELS. A window's panel arrangement is a tree:
//
//       row                          ┌──────────┬───────────────┐
//       ├── tabs [outliner]          │ outliner │   viewport    │
//       └── column                   │          ├───────────────┤
//           ├── tabs [viewport]      │          │   timeline    │
//           └── tabs [timeline]      └──────────┴───────────────┘
//
//   - a *stack* ("tabs" node) is one tab group: a list of panel ids, one of
//     which is `current` (the visible tab). Stacks are the leaves.
//   - a *split* ("row" or "column" node) lays its children side by side
//     (row) or one above the other (column). Children can be stacks or splits.
//   - each node's `size` is its *weight*: its share of its parent, 0..1.
//
// Everything here works on plain JS objects and plain numbers. No Qt types,
// no items, no signals. That is what makes the engine testable without a
// window (tests/tst_layout_tree.qml) and easy to save as JSON. The QML side
// (DockArea) calls these functions and turns their results into items.
//
// JS NOTE: this file uses the older `var` and `function () {}` style
// throughout. `var x` declares a variable; `function (n) { ... }` is an
// anonymous function, the same as the arrow `(n) => { ... }` in other files.
// `list.forEach(f)` calls f for every element; `list.map(f)` builds a new
// list from f's results; `list.filter(f)` keeps the elements where f is true;
// `list.indexOf(x)` is x's position, or -1 if absent; `list.splice(i, n, ...)`
// removes n elements at i and inserts the rest there.
//
// Quilt layout tree: plain data and pure functions, with no Qt types, so every
// rule can be unit-tested headless.
//
// Internal node shapes. `size` is the node's weight inside its parent split;
// the weights of siblings always sum to 1.
//
//   split: { id, type: "row" | "column", children: [node, ...], size }
//   stack: { id, type: "tabs", panels: [panelId, ...], current: panelId, size }
//
// Compact JSON form, accepted by parse() and produced by serialize():
//
//   { row: [child, ...] }   { column: [child, ...] }   { tabs: ["a", "b"], current: "b" }
//
// Any child may carry `size`, its fraction of the parent.
//
// Invariants kept by normalize(): no empty stacks, no split with fewer than
// two children, no split directly inside a split of the same type.
//
// Sides are the strings "left", "right", "top" and "bottom".

// ---------------------------------------------------------------------------
//  Node construction
//
// A counter for unique node ids. Ids ("stack12", "split7") are only needed
// while the app runs (to find nodes, and as keys for items), so they are not
// saved and restart from 1 on each run.
var _counter = 0;

// Returns a fresh id such as "stack13".
function newId(prefix) {
    _counter += 1;
    return prefix + _counter;
}

// Creates a stack node holding `panels` (a list of panel ids, copied).
// `current` must be one of them; otherwise the first panel is current.
// `size` may be undefined: normalize() fills in missing sizes later.
function makeStack(panels, current, size) {
    var list = panels ? panels.slice() : [];
    return {
        id: newId("stack"),
        type: "tabs",
        panels: list,
        current: list.indexOf(current) >= 0 ? current : (list.length ? list[0] : ""),
        size: size
    };
}

// Creates a split node: `type` is "row" or "column", `children` its nodes.
function makeSplit(type, children, size) {
    return { id: newId("split"), type: type, children: children, size: size };
}

// Type tests. `!!node` turns null/undefined into false first, so these are
// safe to call on anything.
function isSplit(node) {
    return !!node && (node.type === "row" || node.type === "column");
}

function isStack(node) {
    return !!node && node.type === "tabs";
}

// ---------------------------------------------------------------------------
//  Traversal and queries

// Calls fn(node, parent) for `node` and every node below it, parents before
// children (a depth-first walk). The root's parent is null.
function walk(node, fn, parent) {
    if (!node)
        return;
    fn(node, parent || null);
    if (isSplit(node))
        for (var i = 0; i < node.children.length; ++i)
            walk(node.children[i], fn, node);
}

// The first node (in walk order) for which predicate(node) is true, or null.
function find(root, predicate) {
    var hit = null;
    walk(root, function (n) { if (!hit && predicate(n)) hit = n; });
    return hit;
}

// Lookups by id. findStack returns null if the id names a split.
function findNode(root, id) {
    return find(root, function (n) { return n.id === id; });
}

function findStack(root, id) {
    var n = findNode(root, id);
    return isStack(n) ? n : null;
}

// The stack that holds the panel with this id, or null if it isn't in the tree.
function findStackOf(root, panelId) {
    return find(root, function (n) { return isStack(n) && n.panels.indexOf(panelId) >= 0; });
}

// The split that directly contains `node`, or null for the root.
function findParent(root, node) {
    var hit = null;
    walk(root, function (n, p) { if (n === node) hit = p; });
    return hit;
}

// Every stack in the tree, in walk order (roughly left-to-right, top-to-bottom).
function stacks(root) {
    var out = [];
    walk(root, function (n) { if (isStack(n)) out.push(n); });
    return out;
}

function stackIds(root) {
    return stacks(root).map(function (s) { return s.id; });
}

// Every panel id in the tree.
function panelIds(root) {
    var out = [];
    stacks(root).forEach(function (s) { out = out.concat(s.panels); });
    return out;
}

// The keys of every *handle* (the gap between two neighbouring children of a
// split, which the user can drag to resize them). A key is "splitId:i": the
// gap after child i of that split. A split with 3 children has handles :0, :1.
function handleKeys(root) {
    var out = [];
    walk(root, function (n) {
        if (isSplit(n))
            for (var i = 0; i + 1 < n.children.length; ++i)
                out.push(n.id + ":" + i);
    });
    return out;
}

// ---------------------------------------------------------------------------
//  Normalisation, parsing and serialisation

// A usable weight: a positive, finite number.
function _validSize(s) {
    return typeof s === "number" && s > 0 && isFinite(s);
}

// Gives unsized children a share of what is left and rescales everything so
// the weights sum to 1. E.g. sizes [0.2, undefined, undefined] become
// [0.2, 0.4, 0.4]; sizes [1, 1] become [0.5, 0.5].
function _fixSizes(children) {
    var known = 0, nKnown = 0;
    children.forEach(function (c) {
        if (_validSize(c.size)) { known += c.size; nKnown += 1; }
    });
    // How many children have no valid size, and what each should get: the
    // weight still unclaimed (1 - known), shared equally; or, when the known
    // sizes already reach 1, the average of the known sizes.
    var nUnknown = children.length - nKnown;
    if (nUnknown > 0) {
        var share = known < 1 ? (1 - known) / nUnknown : (nKnown ? known / nKnown : 1);
        children.forEach(function (c) { if (!_validSize(c.size)) c.size = share; });
    }
    // Rescale so the weights sum to exactly 1.
    var total = 0;
    children.forEach(function (c) { total += c.size; });
    children.forEach(function (c) { c.size = c.size / total; });
}

// Puts a tree into canonical form after any change, and returns the new root
// (or null for an empty tree). The rules (the "invariants"):
//   1. No empty stacks: they are removed.
//   2. No split with one child: the child replaces the split, taking its size.
//   3. No split directly inside a split of the same type: row(a, row(b, c))
//      becomes row(a, b, c), with b's and c's weights multiplied by the inner
//      row's weight so every panel keeps its on-screen size.
// Every operation below ends with normalize(), so the rest of the code can
// rely on these rules always holding.
function normalize(node) {
    if (!node)
        return null;
    if (isStack(node)) {
        if (node.panels.length === 0)   // rule 1
            return null;
        // A current tab that is no longer in the stack falls back to the first one.
        if (node.panels.indexOf(node.current) < 0)
            node.current = node.panels[0];
        return node;
    }
    // A split: normalise every child first (bottom-up), keeping the non-empty ones.
    var kept = [];
    node.children.forEach(function (c) {
        var n = normalize(c);
        if (n)
            kept.push(n);
    });
    if (kept.length === 0)
        return null;
    // Rule 2: a split with one child is replaced by that child.
    if (kept.length === 1) {
        kept[0].size = node.size;
        return kept[0];
    }
    _fixSizes(kept);
    // Rule 3: lift the children of a same-type child split into this one.
    var flat = [];
    kept.forEach(function (c) {
        if (c.type === node.type) {
            c.children.forEach(function (g) { g.size = g.size * c.size; flat.push(g); });
        } else {
            flat.push(c);
        }
    });
    node.children = flat;
    _fixSizes(flat);
    return node;
}

// Builds a tree from the compact JSON form (see the top of this file).
// `accept(panelId)` decides whether a panel may be placed; it is called once
// per occurrence, so it can also reject duplicates. Unknown or rejected
// panels are simply left out, and normalize() tidies what remains.
function parse(json, accept) {
    // `a || b`: use the given accept function, or one that accepts everything.
    var ok = accept || function () { return true; };
    return normalize(_parseNode(json, ok));
}

// Layouts handed over from QML or C++ may arrive as array-like sequences
// rather than real JS arrays.
function _list(x) {
    if (Array.isArray(x))
        return x;
    if (x && typeof x === "object" && typeof x.length === "number")
        return Array.prototype.slice.call(x);
    return null;
}

// Recursive helper of parse(): one JSON node in, one tree node out (or null
// for anything unrecognised).
function _parseNode(j, accept) {
    if (!j || typeof j !== "object")
        return null;
    var size = _validSize(j.size) ? j.size : undefined;
    // A "tabs" entry becomes a stack, keeping only accepted string ids.
    var tabs = _list(j.tabs);
    if (tabs) {
        var ids = tabs.filter(function (id) { return typeof id === "string" && accept(id); });
        return makeStack(ids, j.current, size);
    }
    // Otherwise it must be { row: [...] } or { column: [...] }.
    var type = _list(j.row) ? "row" : (_list(j.column) ? "column" : "");
    if (!type)
        return null;
    return makeSplit(type, _list(j[type]).map(function (c) { return _parseNode(c, accept); }), size);
}

// The opposite of parse(): tree node -> compact JSON. The root's size is
// left out (it is always the whole area); children's sizes are rounded to 4
// decimals so saved layouts stay readable.
function serialize(node, withSize) {
    if (!node)
        return null;
    var out;
    if (isStack(node)) {
        out = { tabs: node.panels.slice(), current: node.current };
    } else {
        out = {};
        out[node.type] = node.children.map(function (c) { return serialize(c, true); });
    }
    if (withSize)
        out.size = Math.round(node.size * 10000) / 10000;
    return out;
}

// ---------------------------------------------------------------------------
//  Mutations. Each returns the (possibly new) root and leaves it normalised.
//  The root can change: e.g. splitting the root stack wraps it in a new split.

// A side's direction: left/right splits make a row, top/bottom a column.
function _axis(side) {
    return (side === "left" || side === "right") ? "row" : "column";
}

// Whether the new panel goes before (left/top) or after (right/bottom).
function _before(side) {
    return side === "left" || side === "top";
}

// Keeps a size fraction sensible: between 5% and 90%, or `fallback` when
// missing or out of (0, 1).
function _clampFraction(f, fallback) {
    if (!(f > 0 && f < 1))
        return fallback;
    return Math.min(0.9, Math.max(0.05, f));
}

// Swaps `oldNode` for `newNode` in its parent. Returns the root, which is
// `newNode` itself when `oldNode` was the root.
function _replace(root, oldNode, newNode) {
    var parent = findParent(root, oldNode);
    if (!parent)
        return newNode;
    parent.children[parent.children.indexOf(oldNode)] = newNode;
    return root;
}

// Adds a panel to a stack at `index` (-1 or undefined appends). Reorders when
// the panel is already in that stack. `activate` (default true) makes it the
// current tab.
function insertTab(root, stackId, panelId, index, activate) {
    var s = findStack(root, stackId);
    if (!s)
        return root;
    var from = s.panels.indexOf(panelId);
    var at = (index === undefined || index < 0) ? s.panels.length : index;
    // Moving within the same stack: take it out first. Removing it shifts every
    // later position down by one, so a target after it moves down too.
    if (from >= 0) {
        s.panels.splice(from, 1);
        if (at > from)
            at -= 1;
    }
    at = Math.min(at, s.panels.length);
    s.panels.splice(at, 0, panelId);
    if (activate !== false)
        s.current = panelId;
    return root;
}

// Removes a panel. An emptied stack disappears and its space goes to the
// neighbour before it (or after it, for a first child). With `side` ("left",
// "right", "top" or "bottom") it goes to the neighbour there, if there is one.
// If the panel was the current tab, the tab next to it becomes current.
function removePanel(root, panelId, side) {
    var s = findStackOf(root, panelId);
    if (!s)
        return root;
    var i = s.panels.indexOf(panelId);
    s.panels.splice(i, 1);
    if (s.panels.length > 0) {
        if (s.current === panelId)
            s.current = s.panels[Math.min(i, s.panels.length - 1)];
        return root;
    }
    // The stack is now empty: remove it from its parent and give its weight
    // to a neighbour. A root stack that empties leaves an empty tree (null).
    var parent = findParent(root, s);
    if (!parent)
        return null;
    var k = parent.children.indexOf(s);
    parent.children.splice(k, 1);
    // With the stack gone, the neighbour after it is the child at k.
    var after = side === (parent.type === "row" ? "right" : "bottom") && k < parent.children.length;
    parent.children[after ? k : Math.max(0, k - 1)].size += s.size;
    return normalize(root);
}

// Splits stack `stackId` and puts the panel on `side` of it, taking
// `fraction` (default half) of the stack's space. Example, side "right":
//
//     tabs[A]   becomes   row(tabs[A], tabs[new])
//
// If the stack's parent already runs the right way (a row, for left/right),
// the new stack is simply inserted next to it instead of nesting a new split.
function splitAt(root, stackId, panelId, side, fraction) {
    var s = findStack(root, stackId);
    if (!s)
        return root;
    var f = _clampFraction(fraction, 0.5);
    var type = _axis(side), before = _before(side);
    var fresh = makeStack([panelId], panelId);
    var parent = findParent(root, s);
    if (parent && parent.type === type) {
        fresh.size = s.size * f;
        s.size = s.size * (1 - f);
        var k = parent.children.indexOf(s);
        parent.children.splice(before ? k : k + 1, 0, fresh);
        return normalize(root);
    }
    // Otherwise wrap the stack and the new one in a new split that takes the
    // stack's place (and its weight).
    var split = makeSplit(type, before ? [fresh, s] : [s, fresh], s.size);
    root = _replace(root, s, split);
    fresh.size = f;
    s.size = 1 - f;
    return normalize(root);
}

// Docks a panel along a whole edge of the layout, taking `fraction`
// (default a quarter) of the area. Unlike splitAt(), which splits one tab
// group, this puts the panel beside *everything*: the root itself is split.
function dockAtEdge(root, panelId, side, fraction) {
    var fresh = makeStack([panelId], panelId, 1);
    if (!root)
        return fresh;
    var f = _clampFraction(fraction, 0.25);
    var type = _axis(side), before = _before(side);
    if (root.type === type) {
        // Take the space from the largest child (normally the centre) so
        // panels already docked along this axis keep their size; fall back
        // to shrinking everyone when it has no room to spare.
        var largest = root.children[0];
        root.children.forEach(function (c) { if (c.size > largest.size) largest = c; });
        if (largest.size - f >= 0.1)
            largest.size -= f;
        else
            root.children.forEach(function (c) { c.size *= (1 - f); });
        fresh.size = f;
        if (before)
            root.children.unshift(fresh);
        else
            root.children.push(fresh);
        return normalize(root);
    }
    // The root runs the other way: wrap the whole tree in a new split.
    fresh.size = f;
    root.size = 1 - f;
    return normalize(makeSplit(type, before ? [fresh, root] : [root, fresh], 1));
}

// The stack with the most area, used as the "centre" of a layout. An
// optional `accept(stack)` filter skips stacks. Areas are measured by laying
// the tree out in an imaginary 1000 x 1000 square.
function largestStack(root, accept) {
    if (!root)
        return null;
    var l = computeLayout(root, 1000, 1000, {});
    var best = null, bestArea = -1;
    stacks(root).forEach(function (s) {
        if (accept && !accept(s))
            return;
        var r = l.rects[s.id];
        var a = r.width * r.height;
        if (a > bestArea) { bestArea = a; best = s; }
    });
    return best;
}

// Tab groups: `canShare(panelId)` says whether a panel may share a stack
// with others (DockPanel.tabbable). Omitted means every panel may.
// canJoin() is THE rule for whether `panelId` may be added to `stack`: the
// panel itself and every panel already there must be allowed to share.
function canJoin(stack, panelId, canShare) {
    if (!stack || !canShare)
        return !!stack;
    if (!canShare(panelId))
        return false;
    return stack.panels.every(function (id) { return id === panelId || canShare(id); });
}

// Places a panel using its declarative hint (DockPanel.area / areaSize):
// Places a panel using its declarative hint:
//   { side: "center" | "left" | ..., fraction, group: [panelIds], activate,
//     canShare(panelId) }
// It joins the first stack that holds a panel of `group` (panels sharing the
// same hint); otherwise centre panels join the largest stack and edge panels
// dock along their edge. A panel that can't share a stack gets its own: a
// centre one splits the largest stack instead of joining it.
function placeByHint(root, panelId, hint) {
    var h = hint || {};
    // `joinable` is a small function that tests a stack with canJoin().
    var joinable = function (s) { return canJoin(s, panelId, h.canShare); };
    var target = null;
    // 1. Join a stack that holds another panel with the same `area` hint.
    var group = h.group || [];
    for (var i = 0; i < group.length && !target; ++i) {
        var s = group[i] !== panelId ? findStackOf(root, group[i]) : null;
        if (joinable(s))
            target = s;
    }
    // 2. A centre panel joins the largest stack it may join.
    var centre = h.side === "center" || !h.side;
    if (!target && centre)
        target = largestStack(root, joinable);
    if (target)
        return insertTab(root, target.id, panelId, -1, h.activate !== false);
    // 3. Otherwise make room: an empty tree becomes just this panel; a centre
    // panel that can't join anything splits the largest stack; an edge panel
    // docks along its edge.
    if (!root)
        return makeStack([panelId], panelId, 1);
    if (centre)
        return splitAt(root, largestStack(root).id, panelId, "right");
    return dockAtEdge(root, panelId, h.side, h.fraction);
}

// Moves panels that can't share a stack out of any stack they share, each
// into its own stack beside it. Used on layouts loaded from JSON, which may
// have been saved before a panel became `tabbable: false`.
function separateSolo(root, canShare) {
    if (!canShare)
        return root;
    stacks(root).forEach(function (s) {
        s.panels.filter(function (id) { return !canShare(id); }).forEach(function (id) {
            if (s.panels.length < 2)
                return;
            root = removePanel(root, id);
            root = splitAt(root, s.id, id, "right");
        });
    });
    return root;
}

// What a drag carries: one panel id, or a list of ids from one stack that are
// dragged together (a tab group, held by its header). Always returns a list.
function _dragged(panels) {
    return typeof panels === "string" ? [panels] : panels;
}

// True when dropping `panels` (an id, or a list of ids from one stack) on
// `target` would leave the layout unchanged, e.g. dropping a panel onto its
// own lone tab group. Such drops are shown as "no target" while dragging, and
// ignored when dropped.
function isNoop(root, panels, target) {
    var ids = _dragged(panels);
    var src = findStackOf(root, ids[0]);
    if (!src || !target)
        return false;
    // Nothing stays behind in the stack they come from.
    var alone = src.panels.length === ids.length;
    // Dropped as a tab into its own stack: nothing changes if it is the only
    // tab, if no index was given (dropped on the content, not the tab bar),
    // or if the index is right before or after its own place (it would land
    // where it already is). Several tabs are not reordered within their stack.
    if (target.kind === "tab" && target.stackId === src.id) {
        if (alone || ids.length > 1 || target.index === undefined || target.index < 0)
            return true;
        var i = src.panels.indexOf(ids[0]);
        return target.index === i || target.index === i + 1;
    }
    if (target.kind === "split" && target.stackId === src.id)
        return alone;
    if (target.kind === "edge")
        return alone && root === src;
    return false;
}

// Moves panels already in (or new to) this tree onto a drop target. `panels`
// is an id, or a list of ids dragged together: they stay one tab group, in
// order, with `current` (default: the first) showing. Targets are what
// hitTest() returns:
//   { kind: "tab",   stackId, index }            join a tab group at index
//   { kind: "split", stackId, side, fraction }   split a group, panel on side
//   { kind: "edge",  side, fraction }            dock along a whole edge
//   { kind: "empty" }                            the area has no panels yet
// A "tab" target that would break canShare becomes a split to its right.
function applyDrop(root, panels, target, canShare, current) {
    var ids = _dragged(panels);
    if (!target || isNoop(root, ids, target))
        return root;
    root = _dropOne(root, ids[0], target, canShare);
    // The others follow the first into the stack it landed in. (The stack is
    // looked up each time: emptying their old one can re-shape the tree.)
    for (var i = 1; i < ids.length; ++i) {
        root = removePanel(root, ids[i]);
        var s = findStackOf(root, ids[0]);
        root = insertTab(root, s.id, ids[i], s.panels.indexOf(ids[0]) + i, false);
    }
    if (current)
        findStackOf(root, ids[0]).current = current;
    return root;
}

// applyDrop() for one panel.
function _dropOne(root, panelId, target, canShare) {
    var src = findStackOf(root, panelId);
    // Reordering within one stack is just an insert at the new index.
    if (target.kind === "tab" && src && src.id === target.stackId)
        return insertTab(root, target.stackId, panelId, target.index, true);
    if (target.kind === "tab" && !canJoin(findStack(root, target.stackId), panelId, canShare || function () { return true; }))
        target = { kind: "split", stackId: target.stackId, side: "right" };
    // Take the panel out of wherever it is, then put it at the target. Removing
    // it can delete its old stack (and even the target's id, if that was the
    // same stack), so check the target still exists.
    root = removePanel(root, panelId);
    var hasTarget = !!findStack(root, target.stackId);
    if (target.kind === "tab" && hasTarget)
        return insertTab(root, target.stackId, panelId, target.index, true);
    if (target.kind === "split" && hasTarget)
        return splitAt(root, target.stackId, panelId, target.side, target.fraction);
    if (target.kind === "edge")
        return dockAtEdge(root, panelId, target.side, target.fraction);
    // "empty", or a target that no longer exists: never lose the panel.
    return placeByHint(root, panelId, { side: "center", canShare: canShare });
}

// ---------------------------------------------------------------------------
//  Geometry: turning weights into pixel rectangles

// Splits `total` pixels between children proportionally to `weights` while
// honouring each child's [min, max]. When the minimums cannot fit, sizes
// shrink proportionally to the minimums. When every child sits at its
// maximum, the leftover is shared out anyway (maximums are soft in that case).
//
// How ("water-filling"): share the space by weight; any child that falls
// below its minimum (or above its maximum) is pinned there and taken out;
// share what remains among the rest; repeat until nothing is out of range.
// Example: 300 px, weights [0.5, 0.5], min [200, 0] -> [200, 100].
// Returns the list of sizes in pixels.
function distribute(weights, mins, maxs, total) {
    var n = weights.length, sizes = [], fixed = [], i;
    var minSum = 0;
    for (i = 0; i < n; ++i) { minSum += mins[i]; fixed.push(false); sizes.push(0); }
    if (n === 0)
        return sizes;
    // Not even the minimums fit: shrink everyone in proportion to their minimum.
    if (minSum >= total) {
        for (i = 0; i < n; ++i)
            sizes[i] = minSum > 0 ? total * mins[i] / minSum : total / n;
        return sizes;
    }
    // At most n + 1 passes: each pass pins at least one child or finishes.
    var remaining = total;
    for (var pass = 0; pass <= n; ++pass) {
        var wsum = 0, free = 0;
        for (i = 0; i < n; ++i)
            if (!fixed[i]) { wsum += Math.max(0, weights[i]); free += 1; }
        if (free === 0)
            break;
        // Share what isn't pinned by weight among the unpinned children.
        for (i = 0; i < n; ++i)
            if (!fixed[i])
                sizes[i] = wsum > 0 ? remaining * Math.max(0, weights[i]) / wsum : remaining / free;
        // Pin anyone below their minimum; if any were, start the pass over.
        var clamped = false;
        for (i = 0; i < n; ++i)
            if (!fixed[i] && sizes[i] < mins[i]) {
                sizes[i] = mins[i]; fixed[i] = true; remaining -= mins[i]; clamped = true;
            }
        if (clamped)
            continue;
        // Then pin anyone above their maximum.
        for (i = 0; i < n; ++i)
            if (!fixed[i] && sizes[i] > maxs[i]) {
                sizes[i] = maxs[i]; fixed[i] = true; remaining -= maxs[i]; clamped = true;
            }
        if (!clamped)   // everyone in range: done
            return sizes;
    }
    // Everyone ended up pinned at a maximum: hand the leftover out anyway, so
    // the whole space is used and no unpainted hole is left.
    var used = 0, ws = 0;
    for (i = 0; i < n; ++i) { used += sizes[i]; ws += Math.max(0, weights[i]); }
    var extra = total - used;
    if (Math.abs(extra) > 0.001)
        for (i = 0; i < n; ++i)
            sizes[i] += extra * (ws > 0 ? Math.max(0, weights[i]) / ws : 1 / n);
    return sizes;
}

// Min/max extent of a subtree along one axis (`horizontal`: widths, else
// heights), returned as { min, max }. A stack takes the strictest limits of
// its panels plus the tab bar height (vertically). A split sums its children
// along its own axis (plus the gaps between them) and intersects them across
// it. Example: row(A min 100, B min 200) with a 6 px gap has min width 306;
// its min height is the larger of A's and B's.
//   opts: { constraints(panelId) -> { minimumWidth, minimumHeight,
//           maximumWidth, maximumHeight } | null, tabHeight, gap }
//   cache: optional object to remember results by node id during one layout.
function limits(node, horizontal, opts, cache) {
    var key = node.id + (horizontal ? ":h" : ":v");
    if (cache && cache[key])
        return cache[key];
    var o = opts || {};
    var lo = 0, hi = Infinity;
    if (isStack(node)) {
        node.panels.forEach(function (pid) {
            var c = o.constraints ? o.constraints(pid) : null;
            if (!c)
                return;
            lo = Math.max(lo, horizontal ? c.minimumWidth : c.minimumHeight);
            hi = Math.min(hi, horizontal ? c.maximumWidth : c.maximumHeight);
        });
        if (!horizontal && !(o.hideSingleTabs && node.panels.length === 1)) {
            lo += o.tabHeight || 0;
            hi += o.tabHeight || 0;
        }
    } else {
        // `along`: does this split lay children out in the direction we measure?
        var along = (node.type === "row") === horizontal;
        if (along) {
            lo = (o.gap || 0) * (node.children.length - 1);
            hi = lo;
        }
        node.children.forEach(function (c) {
            var l = limits(c, horizontal, o, cache);
            if (along) {
                lo += l.min;
                hi += l.max;
            } else {
                lo = Math.max(lo, l.min);
                hi = Math.min(hi, l.max);
            }
        });
    }
    // max is never below min, even when the panels' limits conflict.
    var r = { min: lo, max: Math.max(hi, lo) };
    if (cache)
        cache[key] = r;
    return r;
}

// The smallest size the whole tree can be laid out in; windows bind their
// minimum size to this (DockArea.minimumWidth/Height).
function minimumSize(root, opts) {
    if (!root)
        return { width: 0, height: 0 };
    var m = 2 * ((opts && opts.margin) || 0);
    return { width: limits(root, true, opts, {}).min + m, height: limits(root, false, opts, {}).min + m };
}

// Lays the tree out in a width x height rectangle. This is the one function
// that turns the tree into positions on screen.
//   opts: { gap, margin, tabHeight, constraints, maximized: stackId,
//           squeeze: [{ id, into, size }] }
// `margin` keeps the panels that far in from the rectangle's edges.
// `squeeze` draws each node `id` at `size` px along its split, whatever its
// minimum, and gives the difference to its neighbour `into`. It is for the
// moment panels are being pulled shut, and is no part of the tree.
// Returns { rects: { nodeId: rect }, handles: { "splitId:i": handle },
//           stackIds: [...] } where a handle is the gap between children i
// and i + 1: { x, y, width, height, horizontal, splitId, index }.
// A rect is { x, y, width, height } in pixels, relative to the area.
function computeLayout(root, width, height, opts) {
    var o = opts || {};
    var out = { rects: {}, handles: {}, stackIds: [] };
    if (!root)
        return out;
    var e = o.margin || 0;
    var w = Math.max(0, width - 2 * e), h = Math.max(0, height - 2 * e);
    // A maximized stack takes the whole area; nothing else is laid out.
    if (o.maximized) {
        var m = findStack(root, o.maximized);
        if (m) {
            out.rects[m.id] = { x: e, y: e, width: w, height: h };
            out.stackIds.push(m.id);
            return out;
        }
    }
    _layoutNode(root, e, e, w, h, o, out, {});
    return out;
}

// Recursive helper of computeLayout(): records this node's rectangle, then,
// for a split, divides the rectangle among its children.
function _layoutNode(node, x, y, w, h, opts, out, cache) {
    out.rects[node.id] = { x: x, y: y, width: w, height: h };
    if (isStack(node)) {
        out.stackIds.push(node.id);
        return;
    }
    var horizontal = node.type === "row";
    var gap = opts.gap || 0, n = node.children.length;
    // Each child's weight and its min/max along the split's direction.
    var weights = [], mins = [], maxs = [];
    node.children.forEach(function (c) {
        var l = limits(c, horizontal, opts, cache);
        weights.push(c.size);
        mins.push(l.min);
        maxs.push(l.max);
    });
    // The space to share is the rectangle minus the gaps between children.
    var sizes = distribute(weights, mins, maxs, Math.max(0, (horizontal ? w : h) - gap * (n - 1)));
    (opts.squeeze || []).forEach(function (one) {
        var small = -1, large = -1;
        node.children.forEach(function (c, k) {
            if (c.id === one.id) small = k;
            if (c.id === one.into) large = k;
        });
        if (small >= 0 && large >= 0) {
            sizes[large] += sizes[small] - one.size;
            sizes[small] = one.size;
        }
    });
    // Walk along the split, keeping the running total in `acc` as an unrounded
    // number and rounding each edge separately. Rounding positions (not sizes)
    // means edges land on whole pixels and rounding errors never accumulate.
    var origin = horizontal ? x : y, acc = 0;
    for (var i = 0; i < n; ++i) {
        var start = Math.round(origin + acc);
        acc += sizes[i];
        var end = Math.round(origin + acc);
        if (horizontal)
            _layoutNode(node.children[i], start, y, end - start, h, opts, out, cache);
        else
            _layoutNode(node.children[i], x, start, w, end - start, opts, out, cache);
        // Between this child and the next: record the gap as a handle.
        if (i + 1 < n) {
            var g = Math.round(origin + acc + gap) - end;
            out.handles[node.id + ":" + i] = horizontal
                ? { x: end, y: y, width: g, height: h, horizontal: true, splitId: node.id, index: i }
                : { x: x, y: end, width: w, height: g, horizontal: false, splitId: node.id, index: i };
            acc += gap;
        }
    }
}

// ---------------------------------------------------------------------------
//  Resizing with split handles
//
// A drag on one handle changes two weights: those of the children on either
// side of it. beginResize() records their pixel sizes and limits when the
// drag starts; applyResize() is then called on every pointer move with the
// total distance moved so far.
// Snapshot taken when a split handle is grabbed; feed it to applyResize.
function beginResize(root, layout, splitId, index, opts) {
    var split = findNode(root, splitId);
    if (!isSplit(split) || index + 1 >= split.children.length)
        return null;
    var horizontal = split.type === "row";
    var a = split.children[index], b = split.children[index + 1];
    var ra = layout.rects[a.id], rb = layout.rects[b.id];
    if (!ra || !rb)
        return null;
    var la = limits(a, horizontal, opts, {}), lb = limits(b, horizontal, opts, {});
    return {
        split: split, index: index,
        a: horizontal ? ra.width : ra.height,
        b: horizontal ? rb.width : rb.height,
        wa: a.size, wb: b.size,
        minA: la.min, maxA: la.max, minB: lb.min, maxB: lb.max
    };
}

// Moves the boundary by `delta` pixels from where it was grabbed, changing
// only the two adjacent children and respecting both of their limits.
// The two children's combined weight (and so every other child) is unchanged.
function applyResize(state, delta) {
    if (!state)
        return;
    var total = state.a + state.b;
    if (total <= 0)
        return;
    // The range child A's new size may take: no smaller than its own minimum
    // or than what B can give up, no larger than its maximum or than B allows.
    var lower = Math.max(state.minA, total - state.maxB);
    var upper = Math.min(state.maxA, total - state.minB);
    var a = lower <= upper ? Math.min(upper, Math.max(lower, state.a + delta)) : state.a;
    // Convert the new pixel size back into weights, sharing the pair's weight.
    var w = state.wa + state.wb;
    state.split.children[state.index].size = w * a / total;
    state.split.children[state.index + 1].size = w - w * a / total;
}

// Puts back the sizes from before a drag, exactly.
function restoreResize(state) {
    state.split.children[state.index].size = state.wa;
    state.split.children[state.index + 1].size = state.wb;
}

// ---------------------------------------------------------------------------
//  Pulling a split line past a panel's minimum
//
// With DockStyle.pullToClose, a line that has pushed a panel down to its
// minimum can be pulled on. The panel gives way less and less, snaps shut, and
// closes if it is let go there. Going back opens it again, and all of that can
// be repeated before the release. Several panels along the line do it as one.
//
// It takes a pull to the middle of the panel. Someone who makes a panel small in
// one quick move goes well past its minimum, and that should not close it.
//
// `past` is always how far the pointer is beyond the minimum, in pixels: never
// how far the panel has given way. The state is a plain object:
//   shut, size, progress   what to show: `size` is the panel's, `progress`
//                          runs from 0 to 1 on the way to snapping shut
//   deepest                the furthest the pointer got while it was shut
//   ahead, rest            it opened with the pointer still past the minimum.
//                          It then resists from `rest`, the least the pointer
//                          has been past it since

var PULL_SHUT = 0.5;    // it snaps shut this far across the panel at its minimum,
var PULL_LEAST = 60;    // and never sooner than this many px past the minimum...
var PULL_AGAIN = 40;    // ...or this far from where it opened, if that is further
var PULL_BACK = 64;     // it opens again this far back from the furthest point,
var PULL_NEAR = 20;     // and always this far before the place where it shuts
var PULL_GIVE = 0.4;    // the most it gives way, as a part of the way there

// How far past `minimum` a panel snaps shut.
function pullDistance(minimum) {
    return Math.max(PULL_LEAST, PULL_SHUT * minimum);
}

// How far something held back moves for a pointer that moved `distance`, when it
// lets go after `whole`. It keeps moving on the way there, so it never seems stuck.
function _resisted(distance, whole) {
    var most = PULL_GIVE * whole;
    return most * (1 - Math.exp(-0.65 * Math.max(0, distance) / most));
}

function startPull() {
    return { shut: false, size: 0, progress: 0, deepest: 0, ahead: false, rest: 0 };
}

// Brings a pull up to date with the pointer. `minimum` is the panel's.
function followPull(state, past, minimum) {
    var whole = pullDistance(minimum);
    if (past <= 0)
        state.ahead = false;
    if (state.shut && past <= Math.max(whole - PULL_NEAR, state.deepest - PULL_BACK)) {
        state.shut = false;
        state.ahead = past > 0;
        state.rest = past;
    } else if (!state.shut && past >= (state.ahead ? Math.max(whole, state.rest + PULL_AGAIN) : whole)) {
        state.shut = true;
        state.deepest = past;
    }
    state.progress = 0;
    if (state.shut) {
        state.deepest = Math.max(state.deepest, past);
        state.size = _resisted(state.deepest - past, whole);
        return;
    }
    if (state.ahead)
        state.rest = Math.min(state.rest, past);
    var from = state.ahead ? state.rest : 0;
    var limit = state.ahead ? Math.max(whole, state.rest + PULL_AGAIN) : whole;
    state.size = minimum - _resisted(past - from, whole);
    state.progress = Math.max(0, Math.min(1, (past - from) / (limit - from)));
}

// What each direction of a drag could close, as { a, b }: the side before the
// line and the one after it. Each is null, or has an entry for every handle of
// the line: { node, into, stacks }, the node to squeeze, the one that gets its
// space, and the groups in it.
//
// What snaps shut closes, all of it, so a side is null unless
//   - every group in it touches the line: none is hidden behind another;
//   - every panel in it can close, the tabs that aren't in view too;
//   - it is one block, as deep along the whole line: a line that has pushed
//     one row to its minimum may leave plenty of room in the next;
//   - its minimum is what stops the line, and not its neighbour's maximum.
//   states: the drag's resize states   canClose(panelId) -> bool
//   alone: close no more than one group (a Ctrl-drag, which is for one)
function pullable(states, canClose, alone) {
    function end(after) {
        var depth = function (s) { return after ? s.b : s.a; };
        var least = Math.max.apply(null, states.map(function (s) { return after ? s.minB : s.minA; }));
        var out = [], groups = 0;
        for (var i = 0; i < states.length; ++i) {
            var s = states[i];
            var node = s.split.children[s.index + (after ? 1 : 0)];
            // A child that isn't a group is a split the other way: its children
            // lie along the line, and one that is a split again has a group behind.
            var along = isStack(node) ? [node] : node.children;
            var pushed = s.a + s.b - (after ? s.maxA : s.maxB) <= least;
            // (Edges are on whole pixels, so equal depths can differ a little.)
            if (!pushed || Math.abs(depth(s) - depth(states[0])) > 2
                    || !along.every(function (n) { return isStack(n) && n.panels.every(function (id) { return canClose(id); }); }))
                return null;
            groups += along.length;
            out.push({ node: node, into: s.split.children[s.index + (after ? 0 : 1)], stacks: along });
        }
        return alone && groups > 1 ? null : out;
    }
    return { a: end(false), b: end(true) };
}

// ---------------------------------------------------------------------------
//  Lines of split handles
//
// In a 2x2 grid the middle vertical line is drawn by two handles, one per
// row (or by one handle, if the tree is two columns instead). Users see one
// line, so handles that continue each other in a straight line (same
// direction, same position, end to end across a crossing gap) move as one.
// Ctrl-dragging moves only the segment under the cursor; isolateSegment()
// re-shapes the tree when that segment is part of a single longer handle.
//
// Vocabulary: a handle's *position* (_pos) is the coordinate across it (x
// for a vertical line); its *span* (_span) is where it runs from and to
// along its length. A handle that divides a row is a vertical line and has
// `horizontal: true` because it is dragged horizontally.

function _pos(h) {
    return h.horizontal ? h.x + h.width / 2 : h.y + h.height / 2;
}

function _span(h) {
    return h.horizontal ? [h.y, h.y + h.height] : [h.x, h.x + h.width];
}

// End to end: same direction, not overlapping, at most `reach` apart.
function _continues(a, b, reach) {
    if (a.horizontal !== b.horizontal)
        return false;
    var sa = _span(a), sb = _span(b);
    var gap = Math.max(sa[0], sb[0]) - Math.min(sa[1], sb[1]);
    return gap >= -1 && gap <= reach;
}

// The handle whose grab area contains (x, y), or "". Near a crossing the
// closest handle wins. `grab` is the minimum grab width in pixels, so thin
// (or zero-width) gaps are still easy to hit.
function handleAt(layout, x, y, grab) {
    var best = "", bestDist = Infinity;
    Object.keys(layout.handles).forEach(function (k) {
        var h = layout.handles[k];
        var s = _span(h);
        var across = h.horizontal ? y : x;
        if (across < s[0] || across > s[1])
            return;
        var d = Math.abs((h.horizontal ? x : y) - _pos(h));
        if (d <= Math.max(grab || 0, h.horizontal ? h.width : h.height) / 2 && d < bestDist) {
            bestDist = d;
            best = k;
        }
    });
    return best;
}

// Keys of every handle on the same straight line as `key` (including it).
//   opts: { gap, tolerance }  tolerance: max misalignment in px (default 1)
// A breadth-first search: start from `key`, add every handle that continues
// it, then every handle that continues those, and so on.
function linkedHandles(layout, key, opts) {
    var o = opts || {};
    var tol = o.tolerance === undefined ? 1 : o.tolerance;
    var reach = (o.gap || 0) + 1;
    if (!layout.handles[key])
        return [];
    var all = Object.keys(layout.handles);
    var seen = {};
    seen[key] = true;
    var queue = [key], out = [];
    while (queue.length) {
        var k = queue.shift();
        var h = layout.handles[k];
        out.push(k);
        all.forEach(function (other) {
            var g = layout.handles[other];
            if (!seen[other] && _continues(h, g, reach) && Math.abs(_pos(h) - _pos(g)) <= tol) {
                seen[other] = true;
                queue.push(other);
            }
        });
    }
    return out;
}

// Handles a line (the handles `keys`) could snap to and join: they continue
// one of its handles end to end but sit at another position. While a line
// is dragged near one of these, it jumps into alignment (SplitHandles.qml).
// Returns [{ key, pos }].
function snapCandidates(layout, keys, opts) {
    var reach = ((opts && opts.gap) || 0) + 1;
    var inLine = {};
    keys.forEach(function (k) { inLine[k] = true; });
    var out = [];
    Object.keys(layout.handles).forEach(function (other) {
        var g = layout.handles[other];
        if (inLine[other])
            return;
        for (var i = 0; i < keys.length; ++i) {
            if (_continues(layout.handles[keys[i]], g, reach)) {
                out.push({ key: other, pos: _pos(g) });
                return;
            }
        }
    });
    return out;
}

// How far (in px, as [min, max] deltas) a set of resize states can all move
// together: the intersection of every handle's own allowed range.
function lineRange(states) {
    var lo = -Infinity, hi = Infinity;
    states.forEach(function (s) {
        var total = s.a + s.b;
        var lower = Math.max(s.minA, total - s.maxB);
        var upper = Math.min(s.maxA, total - s.minB);
        if (lower > upper) {
            lower = s.a;
            upper = s.a;
        }
        lo = Math.max(lo, lower - s.a);
        hi = Math.min(hi, upper - s.a);
    });
    return lo <= hi ? [lo, hi] : [0, 0];
}

// Moves every handle of a line by the same delta, stopping where the first
// of them must stop. Returns the delta used.
function applyLineResize(states, delta) {
    var r = lineRange(states);
    var d = Math.min(r[1], Math.max(r[0], delta));
    states.forEach(function (s) { applyResize(s, d); });
    return d;
}

// Positions along handle `key` where both of its neighbours are cut at the
// same place, e.g. the middle of a 2x2 grid built as two columns. These are
// where the handle can be broken into separate segments.
// Returns [{ left, right, pos }]: the cut after child `left` of the first
// neighbour lines up with the cut after child `right` of the second.
// Example: row(column(A, C), column(B, D)) has one long vertical handle; the
// two columns are both cut at the same height (between A/C and B/D), so
// there is one shared cut, there.
function sharedCuts(root, layout, key, tolerance) {
    var h = layout.handles[key];
    var split = h ? findNode(root, h.splitId) : null;
    if (!isSplit(split))
        return [];
    var perp = split.type === "row" ? "column" : "row";
    var a = split.children[h.index], b = split.children[h.index + 1];
    if (!a || !b || a.type !== perp || b.type !== perp)
        return [];
    var tol = tolerance === undefined ? 1 : tolerance;
    var out = [];
    for (var i = 0; i + 1 < a.children.length; ++i) {
        var ca = layout.handles[a.id + ":" + i];
        for (var j = 0; ca && j + 1 < b.children.length; ++j) {
            var cb = layout.handles[b.id + ":" + j];
            if (cb && Math.abs(_pos(ca) - _pos(cb)) <= tol)
                out.push({ left: i, right: j, pos: _pos(ca) });
        }
    }
    return out;
}

// The part of handle `key` between the shared cuts around `along` (a
// position along the handle): what a Ctrl-drag there would move, and what
// the hover highlight shows while Ctrl is held.
function segmentAt(root, layout, key, along, tolerance) {
    var h = layout.handles[key];
    if (!h)
        return null;
    var s = _span(h);
    var lo = s[0], hi = s[1];
    sharedCuts(root, layout, key, tolerance).forEach(function (c) {
        if (c.pos <= along)
            lo = Math.max(lo, c.pos);
        else
            hi = Math.min(hi, c.pos);
    });
    return h.horizontal ? { x: h.x, y: lo, width: h.width, height: hi - lo, horizontal: true }
                        : { x: lo, y: h.y, width: hi - lo, height: h.height, horizontal: false };
}

// Cuts a list of children into consecutive groups ("bands") after each index
// in `cuts`: _bands([A, B, C, D], [1]) -> [[A, B], [C, D]].
function _bands(children, cuts) {
    var out = [], start = 0;
    cuts.forEach(function (i) {
        out.push(children.slice(start, i + 1));
        start = i + 1;
    });
    out.push(children.slice(start));
    return out;
}

// One band as a node: a lone node keeps its place; several are wrapped in a
// split of `type`, with their weights rescaled to sum to 1.
function _bandNode(type, nodes, size) {
    if (nodes.length === 1) {
        nodes[0].size = size;
        return nodes[0];
    }
    var total = 0;
    nodes.forEach(function (n) { total += n.size; });
    nodes.forEach(function (n) { n.size = n.size / total; });
    return makeSplit(type, nodes, size);
}

// Breaks handle `key` at its shared cuts so each segment becomes a handle of
// its own, keeping the geometry: row(column(A, C), column(B, D)) becomes
// column(row(A, B), row(C, D)). Returns the new root, or null (tree
// untouched) when the handle has no shared cuts.
//
// Only the splits change; every stack object (and so every panel) stays the
// same, so nothing on screen is recreated, it is only re-arranged.
function isolateSegment(root, layout, key, tolerance) {
    var cuts = sharedCuts(root, layout, key, tolerance);
    if (!cuts.length)
        return null;
    var h = layout.handles[key];
    var split = findNode(root, h.splitId);
    var type = split.type, perp = type === "row" ? "column" : "row";
    var a = split.children[h.index], b = split.children[h.index + 1];
    var wa = a.size, wb = b.size;
    var bandsA = _bands(a.children, cuts.map(function (c) { return c.left; }));
    var bandsB = _bands(b.children, cuts.map(function (c) { return c.right; }));
    // For each band: a split of the original type holding A's part and B's part,
    // sized by the average weight of its members.
    var rows = bandsA.map(function (band, i) {
        var size = 0;
        band.concat(bandsB[i]).forEach(function (n) { size += n.size / 2; });
        return makeSplit(type, [_bandNode(perp, band, wa / (wa + wb)),
                                _bandNode(perp, bandsB[i], wb / (wa + wb))], size);
    });
    // Replace the two neighbours with one split of bands, in the perpendicular
    // direction, taking their combined weight.
    split.children.splice(h.index, 2, makeSplit(perp, rows, wa + wb));
    return normalize(root);
}

// ---------------------------------------------------------------------------
//  Dividers: the lines between panels that touch (gap 0)

// The lines stack `id` draws along its left and top edges, as rectangles 1 px
// thick relative to the stack. (Every shared edge is the left or top edge of
// the stack on one side of it, so together the stacks cover them all.)
//
// A line is only needed where both sides are the same colour; where they
// differ, the change of colour is the edge. A stack has two colours, its tab
// strip's and that of the content below, so an edge is checked piece by piece.
//   colorsOf(stackId) -> { strip, content }, each colour as a string
function dividers(layout, id, tabHeight, colorsOf) {
    var r = layout.rects[id], out = [];
    if (!r)
        return out;
    var mine = colorsOf(id);
    layout.stackIds.forEach(function (other) {
        var n = layout.rects[other];
        if (n.x + n.width === r.x) {
            // To the left: go down the shared part of the edge, in pieces that
            // end where either stack's tab strip does.
            var theirs = colorsOf(other);
            var top = Math.max(r.y, n.y), bottom = Math.min(r.y + r.height, n.y + n.height);
            var ends = [r.y + tabHeight, n.y + tabHeight, bottom]
                .filter(function (y) { return y > top && y <= bottom; })
                .sort(function (a, b) { return a - b; });
            var line = null;    // the line being drawn, while the colours match
            ends.forEach(function (end) {
                var a = top < r.y + tabHeight ? mine.strip : mine.content;
                var b = top < n.y + tabHeight ? theirs.strip : theirs.content;
                if (a !== b)
                    line = null;
                else if (line)
                    line.height = end - r.y - line.y;
                else if (end > top)
                    out.push(line = { x: 0, y: top - r.y, width: 1, height: end - top });
                top = end;
            });
        } else if (n.y + n.height === r.y) {
            // Above: its content meets this stack's tab strip.
            var left = Math.max(r.x, n.x), right = Math.min(r.x + r.width, n.x + n.width);
            if (right > left && colorsOf(other).content === mine.strip)
                out.push({ x: left - r.x, y: 0, width: right - left, height: 1 });
        }
    });
    return out;
}

// ---------------------------------------------------------------------------
//  Drop hit-testing: what would happen if the dragged panel were dropped here?

// Whether point (x, y) is inside rectangle r.
function _inside(r, x, y) {
    return !!r && x >= r.x && y >= r.y && x < r.x + r.width && y < r.y + r.height;
}

// The four "dock at the full edge" indicator squares of an area: each `size`
// pixels square, `inset` pixels in from the middle of one edge.
// The four "dock at the full edge" indicator squares of an area.
function edgeIndicators(width, height, size, inset) {
    return {
        left: { x: inset, y: (height - size) / 2, width: size, height: size },
        right: { x: width - inset - size, y: (height - size) / 2, width: size, height: size },
        top: { x: (width - size) / 2, y: inset, width: size, height: size },
        bottom: { x: (width - size) / 2, y: height - inset - size, width: size, height: size }
    };
}

// The `fraction` of rectangle r along one side: the preview shown for a split.
function sideRect(r, side, fraction) {
    switch (side) {
    case "left": return { x: r.x, y: r.y, width: r.width * fraction, height: r.height };
    case "right": return { x: r.x + r.width * (1 - fraction), y: r.y, width: r.width * fraction, height: r.height };
    case "top": return { x: r.x, y: r.y, width: r.width, height: r.height * fraction };
    default: return { x: r.x, y: r.y + r.height * (1 - fraction), width: r.width, height: r.height * fraction };
    }
}

// Resolves what a drop at (x, y) would do. Returns a target (see applyDrop)
// with a `rect` to preview, or null over a gap.
//   opts: { tabHeight, indicatorSize, indicatorInset, edgeFraction,
//           tabIndexAt(stackId, localX) -> insertion index,
//           canTab(stackId) -> false when the panel may not join that stack }
// Over a stack it may not join, the whole stack splits at the nearest edge.
//
// Checked in order: (1) the edge indicators, (2) a stack's tab bar: insert
// there, (3) the outer quarter of a stack's content: split on that side,
// (4) the rest of a stack: add as a tab. Anything else (a gap) gives null.
function hitTest(root, layout, width, height, x, y, opts) {
    var o = opts || {};
    var whole = { x: 0, y: 0, width: width, height: height };
    if (!root)
        return { kind: "empty", rect: whole };
    var fraction = _clampFraction(o.edgeFraction, 0.25);
    var ind = edgeIndicators(width, height, o.indicatorSize || 36, o.indicatorInset || 8);
    var sides = ["left", "right", "top", "bottom"];
    for (var i = 0; i < sides.length; ++i)
        if (_inside(ind[sides[i]], x, y))
            return { kind: "edge", side: sides[i], fraction: fraction, rect: sideRect(whole, sides[i], fraction) };
    for (var k = 0; k < layout.stackIds.length; ++k) {
        var id = layout.stackIds[k], r = layout.rects[id];
        if (!_inside(r, x, y))
            continue;
        // Position inside the stack, and as a fraction of its content area (0..1).
        var lx = x - r.x, ly = y - r.y;
        var tabH = o.hideSingleTabs && findStack(root, id).panels.length === 1 ? 0 : (o.tabHeight || 0);
        var canTab = o.canTab ? o.canTab(id) : true;
        if (canTab && ly < tabH)
            return { kind: "tab", stackId: id, inTabBar: true, rect: r,
                     index: o.tabIndexAt ? o.tabIndexAt(id, lx) : -1 };
        var top = canTab ? tabH : 0;
        var ch = r.height - top;
        var fx = r.width > 0 ? lx / r.width : 0.5;
        var fy = ch > 0 ? (ly - top) / ch : 0.5;
        // How close the point is to each side (0 = on that side's edge); the
        // smallest wins.
        var d = { left: fx, right: 1 - fx, top: fy, bottom: 1 - fy };
        var best = "left";
        for (var s = 1; s < sides.length; ++s)
            if (d[sides[s]] < d[best])
                best = sides[s];
        if (d[best] < 0.25 || !canTab)
            return { kind: "split", stackId: id, side: best, rect: sideRect(r, best, 0.5) };
        return { kind: "tab", stackId: id, index: -1, inTabBar: false, rect: r };
    }
    return null;
}
