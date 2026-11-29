import QtQuick
// Qt Quick Templates: the behaviour-only base types of Qt's controls.
// `as T` imports them under the prefix T (T.Overlay, T.Control, ...).
import QtQuick.Templates as T

// The theme's `overlay` painter, over everything in a window, popups
// included: scanlines, grain, a vignette. It never takes input. Declare
// one in a window that isn't a Quilt ApplicationWindow (which has its own):
//
//     Window { WindowOverlay { } }
//
// A Loader creates its `sourceComponent` only while `active` is true. So
// without an overlay painter in the theme, nothing at all is created here.
Loader {
    // Re-parent into the window's overlay layer: the layer popups live in, which
    // sits above all normal content.
    parent: T.Overlay.overlay
    anchors.fill: parent
    z: 1e6   // above everything else in that layer
    active: Theme.skins.overlay !== null
    enabled: false   // never receives mouse or keyboard input
    sourceComponent: Surface {
        slot: "overlay"
        color: "transparent"
    }
}
