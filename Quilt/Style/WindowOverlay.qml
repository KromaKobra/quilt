pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import Quilt.Style

// A layer over everything in a window, for a theme whose Look styles
// `overlay` (scanlines, grain). Never takes input. ApplicationWindow and
// DockWindow put one in each window; a window of your own can too:
//
//     Window { WindowOverlay { } }
Loader {
    id: overlay

    // The theme this overlay draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    parent: T.Overlay.overlay
    anchors.fill: parent
    z: 1e6   // above everything else in that layer
    active: !!overlay.theme && overlay.theme.look.overlay !== null
    enabled: false   // never receives mouse or keyboard input
    sourceComponent: Part {
        kind: Part.Overlay
        theme: overlay.theme
    }
}
