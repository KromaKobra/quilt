pragma ComponentBehavior: Bound
import QtQuick
import Quilt.Style

// Every split handle of a DockArea: hover feedback, cursors and dragging.
//
// One persistent item covers the whole area. Its containmentMask only
// accepts points over a handle, so everything else reaches the panels
// underneath. A drag here survives the tree being re-shaped at its start
// (Ctrl-drag isolating a segment), which per-handle items would not.
//
// Dragging moves the whole line the handle belongs to; with Ctrl held at the
// press only the segment under the cursor moves. While Ctrl is up the line
// snaps onto handles it is about to continue.
//
// How it works: a HoverHandler follows the pointer and asks the area which
// handle (if any) is under it, to set the cursor and the highlight. A
// DragHandler starts and follows the drag, calling area.beginResize(),
// area.resize() and area.endResize() (in DockArea.qml), which do the work. A
// line that is pulled past a panel's minimum is SplitPull.qml's.
Item {
    id: handles

    // `required`: DockArea sets this when it declares the SplitHandles.
    required property var area

    property string hoverKey: ""   // the handle under the pointer ("splitId:i"), or "" if none
    property point hoverPos   // where the pointer is, in the area's coordinates
    property bool hoverIndependent: false   // Ctrl is held: highlight only one segment

    // The hovered handle's rectangle and direction, or undefined.
    readonly property var hovered: hoverKey ? area.geometry.handles[hoverKey] : undefined
    readonly property bool dragHorizontal: area._resizeState ? area._resizeState.horizontal : true
    // Left-right arrows over a vertical line (a row's handle), up-down arrows
    // over a horizontal one; during a drag, whatever the drag started as.
    readonly property int cursor: (area.resizing ? dragHorizontal : (!hovered || hovered.horizontal))
                                  ? Qt.SplitHCursor : Qt.SplitVCursor

    // What to highlight: the line being dragged (plus the handle it snapped
    // to), or what a drag would move from the hovered spot.
    readonly property var lines: {
        const g = area.geometry;
        const r = area._resizeState;
        if (area.resizing && r) {
            const keys = r.snapKey ? r.keys.concat([r.snapKey]) : r.keys;
            return keys.map(k => g.handles[k]).filter(h => !!h);
        }
        return area.handleHighlight(hoverKey, hoverIndependent, hoverPos.x, hoverPos.y);
    }

    // Re-reads the pointer position and Ctrl key, and which handle is under it.
    function updateHover() {
        const p = hover.point.position;
        hoverPos = p;
        hoverIndependent = (hover.point.modifiers & Qt.ControlModifier) !== 0;
        hoverKey = hover.hovered ? area.handleAt(p.x, p.y) : "";
    }

    // containmentMask decides which points count as "inside" this item for
    // pointer events. Any object with a `contains(point)` function works. Only
    // points over a handle count, so this full-size item, which sits above the
    // panels, lets every other click through to them.
    containmentMask: QtObject {
        function contains(point: point): bool {
            return handles.area.handleAt(point.x, point.y) !== "";
        }
    }

    // Draws the highlighted lines (Part.SplitHandle): a 2 px bar along each
    // one, fainter while hovering, stronger while dragging (pressed).
    Repeater {
        model: handles.lines
        delegate: Part {
            id: line
            required property var modelData
            readonly property bool vertical: modelData.horizontal   // a row's handle is a vertical bar
            x: vertical ? modelData.x + modelData.width / 2 - 1 : modelData.x
            y: line.vertical ? line.modelData.y : line.modelData.y + line.modelData.height / 2 - 1
            width: line.vertical ? 2 : line.modelData.width
            height: line.vertical ? line.modelData.height : 2
            kind: Part.SplitHandle
            theme: handles.area.theme
            hovered: true
            pressed: handles.area.resizing
            opacity: handles.area.resizing ? 0.9 : 0.45
        }
    }

    // Hover: cursor shape and highlight.
    HoverHandler {
        id: hover
        cursorShape: handles.cursor
        onPointChanged: handles.updateHover()
        onHoveredChanged: handles.updateHover()
    }

    // Drag: resize. `target: null` so the handler moves nothing itself; it only
    // reports the pointer (`centroid`) and whether a drag is active.
    DragHandler {
        id: drag
        target: null
        dragThreshold: 2   // pixels before a press becomes a drag
        cursorShape: handles.cursor
        onActiveChanged: {
            if (active) {
                const p = centroid.pressPosition;
                // Ctrl held at the press: move one segment only (independent).
                if (handles.area.beginResize(p.x, p.y, (centroid.modifiers & Qt.ControlModifier) !== 0))
                    handles.follow();           // the move that crossed the threshold counts too
            } else {
                handles.area.endResize();
            }
        }
        // Every pointer move during the drag.
        onCentroidChanged: if (active) handles.follow()
        // Something else took the pointer. It comes after onActiveChanged.
        onCanceled: handles.area.cancelResize()
    }

    // This item never moves, so the pointer's offset from the press point is
    // the drag distance (activeTranslation skips the activating move). Snapping
    // is on unless Ctrl is held.
    function follow() {
        const c = drag.centroid;
        area.resize(Qt.point(c.position.x - c.pressPosition.x, c.position.y - c.pressPosition.y),
                    (c.modifiers & Qt.ControlModifier) === 0);
    }
}
