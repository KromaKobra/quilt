.pragma library

// Paint.js: helpers shared by every "host" type in Quilt.Style.
//
// BACKGROUND: hosts and painters. Quilt draws each part of the interface
// (a field's background, a checkbox's box, a panel, ...) with a small QML type
// called a *host*: Face, Surface, FocusRing, CheckIndicator, SwitchIndicator,
// Track, Thumb, DialFace, Spinner, TabFace, Rule. Each host draws Quilt's own
// look itself, with plain rectangles. A theme can replace that drawing with a
// *painter*: a Component in one of Theme.skins' slots (see Skins.qml). Every
// host has the same few lines of plumbing:
//
//     readonly property Component painter: Theme.skins.<slot>  // the theme's painter, or null
//     readonly property bool skinned: painter !== null          // true: hide Quilt's own drawing
//     property Item _painted: null                              // the painter item, once created
//     onPainterChanged: Paint.apply(host, painter)               // theme changed: swap painters
//     Component.onCompleted: if (painter) Paint.apply(host, painter)
//
// `.pragma library` (above) makes this file a *shared library*: one copy of
// its functions and variables for the whole app, not one per file that
// imports it. Files import it with `import "Paint.js" as Paint` and call
// `Paint.apply(...)`.
//
// What hosts (Face, Surface, …) create only when they need it, so that
// Quilt's own look costs no more than a plain rectangle per control.

// Creates, replaces and removes the painter a theme gives a host. The
// painter becomes the host's child, under everything the host draws
// itself (z: -1), the host's size, and never takes input (enabled: false).
// A host calls
//
//     onPainterChanged: Paint.apply(host, painter)
//     Component.onCompleted: if (painter) Paint.apply(host, painter)
//
// and keeps the painter in its `_painted`.
//
//   host:    the host item (a Face, a Surface, ...)
//   painter: a Component to create inside it, or null to remove the painter
function apply(host, painter) {
    // Remove the old painter first, if there is one.
    if (host._painted) {
        host._painted.destroy();
        host._painted = null;
    }
    if (!painter)
        return;
    // `createObject(parent, props)` builds an item from the Component, makes it a
    // child of `parent`, and sets the given properties before it appears.
    const item = painter.createObject(host, { z: -1, enabled: false });
    if (!item) {
        console.warn("Quilt: a theme painter failed to load:", painter.errorString());
        return;
    }
    // Make the painter cover the host exactly.
    item.anchors.fill = host;
    host._painted = item;
}

// Components for the focus ring and the flash, loaded once, on first use, and
// shared by every host (this file is a shared library, see the top).
let ringComponent = null;
let flashComponent = null;

// Gives `host` a FocusRing (kept in its `_ring`) the first time `shown()`
// is true; from then on the ring follows shown(). `radius()` is the host's
// corner radius; `extra` sets the ring further out than Theme.focusOffset.
//
// Most controls never get focus, so most never need a ring: creating it on
// demand keeps them cheap. `shown` and `radius` are *functions* rather than
// values so they can be turned into live bindings with Qt.binding(): the ring
// then follows the host's focus and radius by itself.
function ring(host, shown, radius, extra) {
    // Already has a ring, or doesn't need one yet: nothing to do.
    if (host._ring || !shown())
        return;
    // `Qt.createComponent(url)` loads a QML file as a Component (a template).
    // The url is relative to this file, so FocusRing.qml in the same folder.
    if (!ringComponent)
        ringComponent = Qt.createComponent("FocusRing.qml");
    host._ring = ringComponent.createObject(host, {
        z: 2,
        extra: extra,
        // Qt.binding(f) makes the property a binding: it is re-evaluated whenever
        // anything `f` reads changes, exactly like `shown: host.focused` in QML.
        shown: Qt.binding(shown),
        invalid: Qt.binding(() => host.invalid === true),
        baseRadius: Qt.binding(radius)
    });
}

// Same idea as ring(): the Flash item is created on the first flash only.
// Flashes `host` in the accent: Quilt corrected what the user entered.
function flash(host, radius) {
    if (!host._flash) {
        if (!flashComponent)
            flashComponent = Qt.createComponent("Flash.qml");
        host._flash = flashComponent.createObject(host, { z: 1, radius: Qt.binding(radius) });
    }
    // Plays the flash animation (see Flash.qml).
    host._flash.run();
}
