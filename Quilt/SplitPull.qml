import QtQuick
import Quilt.Style
import "LayoutTree.js" as Tree

// A split line being pulled past a panel's minimum, to close the panel
// (DockStyle.pullToClose): what the panel is squeezed to, the spring when it
// snaps shut or open, and the tint that grows beside the line. If there are
// several panels along the line, they do all of it together.
//
// The rules (how far, and what then) are in LayoutTree.js, "Pulling a split
// line past a panel's minimum". DockArea runs the drag: it calls start() when
// a line is grabbed, follow() on every move, and settle() when it is let go.
// In between, DockArea.geometry draws `squeeze`. The layout tree is never
// changed from here, so a squeezed size can't be saved by accident.
Item {
    id: pull

    // `required`: DockArea sets this when it declares the SplitPull.
    required property var area

    // What is being pulled, as LayoutTree.computeLayout takes it, one for each
    // handle of the line: { id: a node, into: the one that gets its space,
    // size: in px }, with the same size for all.
    property var squeeze: []
    // Let go now, and it closes.
    property bool shut: false
    // Let go already, and springing back to its place.
    readonly property bool settling: spring.running && !_held

    // About the groups being pulled, for DockStack, which keeps the content at
    // the size it has at the minimum, and holds it to the edge that stays.
    readonly property var stackIds: _end ? _end.stackIds : []
    readonly property bool horizontal: !!_end && _end.horizontal
    readonly property bool afterLine: !!_end && _end.after
    readonly property real minimum: _end ? _end.minimum : 0
    // The panels in them, and the side that their space goes to.
    readonly property var panelIds: _end ? _end.panelIds : []
    readonly property string side: _end ? _end.side : ""

    property var _ends: null    // what each direction can close: { a, b } or null
    property var _end: null     // the one being pulled
    property var _pull: null    // its state (LayoutTree.startPull)
    property real _progress: 0
    property bool _held: false
    property real _target: 0    // where the pointer has it...
    property real _offset: 0    // ...and how far the spring still is from there
    property real _velocity: 0

    // A line was grabbed. `states` are DockArea's resize states for it, and
    // `alone` says that it is to close no more than one group.
    function start(states, horizontal, alone) {
        stop();
        if (!area.style.pullToClose)
            return;
        const found = Tree.pullable(states, id => {
            const p = area.panel(id);
            return !!p && p.closable;
        }, alone);
        // `size` is what they have before the drag, and `sign` which way it grows.
        const end = (pulled, after) => {
            if (!pulled)
                return null;
            const stacks = [].concat(...pulled.map(one => one.stacks));
            return { nodes: pulled.map(one => ({ id: one.node.id, into: one.into.id })),
                     stackIds: stacks.map(stack => stack.id),
                     panelIds: [].concat(...stacks.map(stack => stack.panels)),
                     after: after, horizontal: horizontal,
                     side: horizontal ? (after ? "left" : "right") : (after ? "top" : "bottom"),
                     size: after ? states[0].b : states[0].a, sign: after ? -1 : 1,
                     total: Math.min(...states.map(s => s.a + s.b)), minimum: 0 };
        };
        _ends = { a: end(found.a, false), b: end(found.b, true) };
        _held = true;
    }

    // Whether the pointer at `raw` (px from where it was pressed) is past the
    // minimum of a panel that can close. `range` is how far the line can go.
    function isPast(raw, range) {
        return !!_ends && (shut || (!!_ends.a && raw < range[0]) || (!!_ends.b && raw > range[1]));
    }

    // The pointer moved to `raw`, and the line itself to `used`.
    function follow(raw, range, used) {
        if (!_ends)
            return;
        const past = end => end.after ? raw - range[1] : range[0] - raw;
        if (_end && !shut && !spring.running && past(_end) <= 0)
            _clear();
        if (!_end) {
            const next = _ends.a && past(_ends.a) > 0 ? _ends.a : _ends.b && past(_ends.b) > 0 ? _ends.b : null;
            if (!next)
                return;
            next.minimum = next.size + next.sign * (next.after ? range[1] : range[0]);
            _end = next;
            _pull = Tree.startPull();
        }
        const was = _size();
        Tree.followPull(_pull, past(_end), _end.minimum);
        // Back inside its limits, it has the size the line gives it.
        _target = _pull.shut || past(_end) > 0 ? _pull.size : _end.size + _end.sign * used;
        _progress = _pull.progress;
        if (shut !== _pull.shut) {
            shut = _pull.shut;
            _spring(was);
        } else {
            _show();
        }
    }

    // The line was let go. A panel that is still open goes to `size`, or to the
    // size it has in the layout if that isn't given.
    function settle(size) {
        _held = false;
        _ends = null;
        if (!_end)
            return;
        const was = _size();
        _target = size === undefined ? Math.max(_target, _end.minimum) : size;
        _progress = 0;
        shut = false;
        _spring(was);
    }

    // Forgets the pull, wherever it was.
    function stop() {
        _held = false;
        _ends = null;
        _clear();
    }

    function _clear() {
        spring.running = false;
        _offset = 0;
        _velocity = 0;
        _progress = 0;
        shut = false;
        squeeze = [];
        _end = null;
        _pull = null;
    }

    // The size on screen.
    function _size() { return squeeze.length ? squeeze[0].size : _end.minimum; }

    function _show() {
        const size = Math.max(0, Math.min(_end.total, _target + _offset));
        squeeze = _end.nodes.map(node => ({ id: node.id, into: node.into, size: size }));
    }

    // Moves on from the size on screen. Only the distance to the target is
    // animated: the target still follows the pointer without lagging.
    function _spring(from) {
        _offset = Theme.reduceMotion ? 0 : from - _target;
        if (Math.abs(_offset) >= 0.25) {
            _show();
            spring.running = true;
        } else {
            _rest();
        }
    }

    function _rest() {
        spring.running = false;
        _offset = 0;
        _velocity = 0;
        if (_held)
            _show();
        else
            _clear();
    }

    // A critically damped spring, quicker while the pointer holds the line.
    FrameAnimation {
        id: spring
        running: false
        onTriggered: {
            const dt = Math.min(frameTime, 0.05), response = pull._held ? 40 : 24;
            const c = pull._velocity + response * pull._offset, decay = Math.exp(-response * dt);
            pull._offset = (pull._offset + c * dt) * decay;
            pull._velocity = (pull._velocity - response * c * dt) * decay;
            if (Math.abs(pull._offset) < 0.25 && Math.abs(pull._velocity) < 2)
                pull._rest();
            else
                pull._show();
        }
    }

    // The tint, inside each panel along the line, stronger the closer they are
    // to snapping shut.
    Repeater {
        model: pull.stackIds
        Rectangle {
            required property string modelData
            readonly property var rect: pull.area.geometry.rects[modelData]
            readonly property real depth: 16 * pull._progress
            visible: !!rect && pull._progress > 0
            x: !rect ? 0 : pull.horizontal && !pull.afterLine ? rect.x + rect.width - width : rect.x
            y: !rect ? 0 : !pull.horizontal && !pull.afterLine ? rect.y + rect.height - height : rect.y
            width: !rect ? 0 : pull.horizontal ? depth : rect.width
            height: !rect ? 0 : pull.horizontal ? rect.height : depth
            color: pull.area.theme.palette.selection
            opacity: pull._progress
        }
    }
}
