// The gallery under a theme of your own. Edit the ThemeSpec below, rebuild
// nothing, and run it again from the repository root:
//
//     qml6 -I build/quilt/qml examples/try-theme.qml
//
// docs/theming.md explains every part of a theme; docs/try-themes-and-layouts.md
// what to try.
//
// How it works: a ThemeSpec named `paper` describes the theme; at start-up
// it is made the current theme (Theme.spec = paper) and the gallery example
// is opened under it. Change any value below and run the file again.
import QtQuick
import Quilt.Controls
// QuiltLook, which Paper's look starts from.
import Quilt.Themes.Quilt

// The root is a plain QtObject (not a window): the gallery opens its own.
QtObject {
    // `property ThemeSpec paper: ThemeSpec {...}` declares a property holding a
    // new ThemeSpec.
    property ThemeSpec paper: ThemeSpec {
        name: "Paper"

        // One palette per mode. Only a light one here, so Paper is light-only
        // (Theme.dark asks for dark; Paper draws light all the same).
        light: Colors {
            canvas: "#efe9dd"
            surface: "#faf7f0"
            raised: "#ffffff"
            control: "#f1ece2"
            controlHover: "#e8e1d3"
            controlFill: "#ddd4c2"
            border: "#d6cdbb"
            shadow: "#20302010"
            well: "#f4efe4"
            text: "#2b2620"
            textSecondary: "#5f574c"
            textTertiary: "#837a6d"
            accent: "#c2410c"   // the colour of focus, selection and "on"
            accentInk: "#ffffff"
            driven: "#6b46c1"
            error: "#b42318"
            warning: "#8a5a00"
        }

        // Square-ish corners, slower and gentler motion.
        metrics { radius: 2; controlRadius: 0; innerRadius: 0 }
        motion { duration: 200; easing: Easing.OutQuad }

        // The look: the Quilt theme's (QuiltLook), with fields drawn as a single
        // rule underneath, no box. `field` is a PartStyle: how a field looks
        // in each state. A painter draws what a material can't: here the
        // underline, 2 px and in the accent while focused.
        look: Component {
            QuiltLook {
                id: look
                field: PartStyle {
                    rest { fill: "transparent"; ink: look.palette.text }
                    disabled.ink: look.palette.textTertiary
                    painter: Component {
                        Item {
                            id: underline
                            // The painter's parent is the field's Part; its states
                            // (hovered, focused, flat, ...) say what to draw.
                            readonly property Part host: parent as Part
                            Rectangle {
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                height: !!underline.host && (underline.host.hovered || underline.host.focused) ? 2 : 1
                                color: !!underline.host && underline.host.focused ? underline.host.theme.palette.accent
                                                                                 : underline.host ? underline.host.theme.palette.textTertiary : "transparent"
                                visible: !!underline.host && !underline.host.flat
                            }
                        }
                    }
                }
                // A ranged number's level: a pale accent tint.
                fieldLevel: PartStyle {
                    rest.fill: look.alpha(look.palette.accent, 0.12)
                    pressed.fill: look.alpha(look.palette.accent, 0.25)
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
