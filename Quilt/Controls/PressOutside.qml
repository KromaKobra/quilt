import QtQuick

// While `active`, reports a press anywhere in `target`'s window that is not
// on `target`: the cue for a field being typed into to apply its text.
//
// Clicking something that takes no keyboard focus (a viewport, a canvas)
// leaves focus where it was, so without this a field would keep its typed
// text, and apply it later to whatever it shows by then.
//
// It sits over the whole window and only observes: the press still goes on
// to whatever is under it, after `pressed()` has been handled.
//
// Used by NumberField, TextField, TextArea and DateField while they are
// being typed into.
Item {
    id: watcher

    required property Item target   // the field being typed into
    property bool active: false   // only listens (and exists in the window) while true

    signal pressed()

    // While active, re-parent this item into the window's content item, above
    // everything else (z: 1e9), covering the whole window. While inactive it
    // has no parent, so it isn't in any window at all.
    parent: active && target && target.Window.window ? target.Window.contentItem : null
    anchors.fill: parent
    z: 1e9

    // A PointHandler only *observes* presses (a "passive grab"): unlike a
    // TapHandler or MouseArea it doesn't stop the press from reaching the item
    // underneath. And because this item is on top, it sees the press first.
    PointHandler {
        acceptedButtons: Qt.AllButtons
        onActiveChanged: {
            if (!active || !watcher.target)
                return;
            // Convert the press position into the target's coordinates; report it only
            // if it fell outside the target.
            const p = watcher.target.mapFromItem(watcher, point.position);
            if (!watcher.target.contains(p))
                watcher.pressed();
        }
    }
}
