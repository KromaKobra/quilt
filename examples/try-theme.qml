// The gallery under a theme of your own. Edit the ThemeSpec below and run
// it again from the repository root:
//
//     qml6 -I . examples/try-theme.qml
//
// docs/try-themes-and-layouts.md explains what you can change.
//
// How it works: a ThemeSpec named `paper` describes the theme; at start-up
// it is made the current theme (Theme.spec = paper) and the gallery example
// is opened under it. Change any value below and run the file again.
import QtQuick
import Quilt.Controls

// The root is a plain QtObject (not a window): the gallery opens its own.
QtObject {
    // `property ThemeSpec paper: ThemeSpec {...}` declares a property holding a
    // new ThemeSpec. Only what differs from Quilt's own look is set.
    property ThemeSpec paper: ThemeSpec {
        name: "Paper"
        modes: ThemeSpec.LightOnly   // no dark version: Theme.dark is forced off
        // Surfaces, from the back (canvas) to the front (raised popups).
        canvas: "#efe9dd"
        surface: "#faf7f0"
        raised: "#ffffff"
        control: "#f1ece2"
        controlHover: "#e8e1d3"
        controlFill: "#ddd4c2"
        border: "#d6cdbb"
        accent: "#c2410c"   // the colour of focus, selection and "on"
        // Square-ish corners.
        radius: 2
        controlRadius: 0
        innerRadius: 0
        // Slower, gentler motion.
        duration: 200
        easing: Easing.OutQuad

        // Fields become a single rule underneath: no box. A painter draws
        // everything the host would have: here, a ranged number's level.
        // `skins.field` is the *painter* slot for fields (see
        // docs/try-themes-and-layouts.md, "Redrawing a part: painters"). Quilt
        // creates this Component inside every field, behind its text.
        skins.field: Component {
            Item {
                id: underline
                // The painter's parent is the field's Face; reading its states (hovered,
                // focused, level, ...) tells the painter what to draw.
                readonly property Face host: parent as Face
                Rectangle {
                    // A ranged number's level (the slider fill), as a pale accent tint.
                    visible: !!underline.host && underline.host.leveled
                    width: underline.host ? Math.round(underline.width * underline.host.level) : 0
                    height: underline.height
                    color: Theme.alpha(Theme.accent, underline.host && underline.host.levelActive ? 0.25 : 0.12)
                }
                // The underline: 2 px and accent-coloured when focused.
                Rectangle {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: underline.host && (underline.host.hovered || underline.host.focused) ? 2 : 1
                    color: underline.host && underline.host.focused ? Theme.accent : Theme.textTertiary
                    visible: !!underline.host && !underline.host.flat
                }
            }
        }
    }

    // Apply the theme, then load gallery.qml from this folder and create it.
    // `createObject(null)`: a window needs no parent.
    Component.onCompleted: {
        Theme.spec = paper;
        Qt.createComponent("gallery.qml").createObject(null);
    }
}
