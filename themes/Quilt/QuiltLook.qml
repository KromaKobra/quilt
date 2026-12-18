pragma ComponentBehavior: Bound

import QtQuick
import Quilt.Style

// The Quilt theme's look: flat fills, hairlines, one accent. The part
// styles of QuiltSpec. A template for writing a Look: every part is styled
// here.
//
// Quilt creates one of these per mode; `palette` is that mode's colours.
// See docs/reference/style.md for the list of parts.
Look {
    id: look

    // Popups float: a fill, a hairline edge, and (where the palette has one)
    // a soft shadow below.
    Material {
        id: popupMaterial
        fill: look.palette.raised
        border: look.palette.border
        borderWidth: 1
        raiseA { y: 2; blur: 8; color: look.palette.shadow }
    }

    // What every control shares: dim when disabled.
    PartStyle {
        id: control
        disabled.ink: look.palette.textTertiary
    }

    // --- Window and docking chrome -------------------------------------------

    canvas: PartStyle { rest.fill: look.palette.canvas }
    // Square, so panels sit flush. Popups keep the theme's `metrics.radius`.
    panel: PartStyle {
        radius: 0
        rest { fill: look.palette.surface; border: look.palette.panelOutline; borderWidth: look.metrics.outlineWidth }
    }
    // The line where two panels of the same colour touch, to keep them apart:
    // lighter than they are in the dark palette, darker in the light one.
    // Set it "transparent" for no line.
    panelDivider: PartStyle { rest.fill: look.palette.border }
    tabStrip: PartStyle {
        radius: 0
        rest.fill: look.palette.well
    }
    tab: PartStyle {
        radius: 0
        rest { fill: "transparent"; ink: look.palette.textSecondary }
        hovered.ink: look.palette.text
        checked { fill: look.palette.surface; ink: look.palette.text }
        painter: Component {
            Rectangle {
                id: selection
                readonly property var host: parent
                visible: !!host && host.checked
                // Match the panel's optional background over the default surface.
                color: host && host.panelBackground !== undefined ? host.panelBackground : "transparent"
                Rectangle {
                    width: parent.width
                    height: 1
                    color: selection.host && selection.host.focused ? look.palette.accent : look.palette.textTertiary
                }
            }
        }
    }
    titleBar: PartStyle { rest.fill: look.palette.canvas }
    splitHandle: PartStyle { rest.fill: look.palette.accent }
    dropIndicator: PartStyle {
        radius: 0       // the shape of the panel it previews
        rest { fill: look.alpha(look.palette.accent, 0.16); border: look.palette.accent; borderWidth: 1.5 }
    }

    // --- Popups --------------------------------------------------------------

    popup: PartStyle { rest.material: popupMaterial }
    toolTip: PartStyle { radius: look.metrics.controlRadius; rest.material: popupMaterial }
    item: PartStyle {
        base: control
        rest { fill: "transparent"; ink: look.palette.fillInk }
        hovered.fill: look.palette.controlFill
        marked { border: look.palette.textTertiary; borderWidth: 1 }
        checked { fill: look.palette.accent; ink: look.palette.accentInk; borderWidth: 0 }
    }

    // --- Fields and buttons --------------------------------------------------

    field: PartStyle {
        base: control
        rest { fill: look.palette.control; border: look.palette.controlBorder; borderWidth: 1 }
        flat { fill: "transparent"; borderWidth: 0 }
        hovered.fill: look.palette.controlHover
    }
    fieldLevel: PartStyle {
        rest.fill: look.palette.controlFill
        hovered.fill: look.mix(look.palette.controlFill, look.palette.text, 0.1)
        pressed.fill: look.mix(look.palette.controlFill, look.palette.accent, 0.45)
    }
    button: PartStyle {
        base: control
        rest { fill: look.palette.control; border: look.palette.controlBorder; borderWidth: 1 }
        flat.fill: "transparent"
        hovered.fill: look.palette.controlHover
        checked.fill: look.palette.controlFill
        pressed.fill: look.palette.controlFill
    }
    primaryButton: PartStyle {
        base: control
        rest { fill: look.palette.accent; ink: look.palette.accentInk }
        hovered.fill: look.mix(look.palette.accent, look.palette.text, 0.12)
        pressed.fill: look.mix(look.palette.accent, look.palette.accentInk, 0.18)
    }
    toolButton: PartStyle {
        base: control
        rest.fill: "transparent"
        hovered.fill: look.palette.controlHover
        checked.fill: look.palette.controlFill
        pressed.fill: look.palette.controlFill
        danger { fill: look.palette.danger; ink: look.palette.dangerInk }
    }
    stepButton: PartStyle {
        rest.fill: "transparent"
        hovered { fill: look.palette.controlFill; opacity: 0.6 }
        pressed { fill: look.palette.controlFill; opacity: 1 }
    }
    segmentTrack: PartStyle {
        rest { fill: look.palette.control; border: look.palette.controlBorder; borderWidth: 1 }
    }
    segment: PartStyle {
        base: control
        rest { fill: "transparent"; ink: look.palette.textSecondary }
        hovered.ink: look.palette.text
        checked { fill: look.palette.controlFill; ink: look.palette.fillInk }
        driven.fill: look.mix(look.palette.controlFill, look.palette.driven, 0.35)
        focused { border: look.palette.focus; borderWidth: 1 }
    }

    // --- Toggles ---------------------------------------------------------------

    checkBox: PartStyle {
        rest { fill: "transparent"; border: look.palette.textTertiary; borderWidth: 1.5 }
        hovered.border: look.palette.textSecondary
        pressed.fill: look.palette.controlHover
        checked { fill: look.palette.accent; borderWidth: 0 }
        checkedPressed.fill: look.palette.accent
        driven.fill: look.palette.driven
    }
    checkMark: PartStyle { rest.ink: look.palette.accentInk }
    switchTrack: PartStyle {
        rest.fill: look.palette.controlFill
        hovered.fill: look.mix(look.palette.controlFill, look.palette.text, 0.1)
        checked.fill: look.palette.accent
        driven.fill: look.palette.driven
    }
    switchThumb: PartStyle {
        rest.fill: look.palette.textSecondary
        checked.fill: look.palette.accentInk
    }

    // --- Ranges ------------------------------------------------------------------

    sliderTrack: PartStyle { rest.fill: look.palette.controlFill }
    sliderFill: PartStyle {
        rest.fill: look.palette.accent
        driven.fill: look.palette.driven
    }
    sliderThumb: PartStyle {
        rest { fill: look.palette.text; border: look.palette.focus; borderWidth: 0 }
        focused.borderWidth: 2
        pressed.borderWidth: 2
    }
    scrollThumb: PartStyle {
        rest.fill: look.palette.controlFill
        hovered.fill: look.palette.textTertiary
        pressed.fill: look.palette.textSecondary
    }
    // A knob is drawn as arcs (DialPart.qml): the groove and face are bare,
    // and the value part's colours are the arcs' (fill: the scale; ink: the value).
    dialGroove: PartStyle { rest.fill: "transparent" }
    dialFace: PartStyle { rest.fill: "transparent" }
    dialValue: PartStyle {
        rest { fill: look.palette.controlFill; ink: look.palette.accent }
        hovered.fill: look.mix(look.palette.controlFill, look.palette.text, 0.12)
        pressed.fill: look.mix(look.palette.controlFill, look.palette.text, 0.12)
        driven.ink: look.palette.driven
    }

    // --- The rest ----------------------------------------------------------------

    spinner: PartStyle { rest.ink: look.palette.textSecondary }
    focusRing: PartStyle {
        rest { fill: "transparent"; border: look.palette.focus; borderWidth: look.metrics.focusWidth }
        invalid.border: look.palette.error
    }
    rule: PartStyle {
        rest.fill: look.palette.border
        pressed.fill: look.palette.accent         // a divider being dragged
    }
    section: PartStyle {
        radius: 0
        rest.fill: "transparent"
        hovered.fill: look.palette.rowHover
        focused.fill: look.palette.rowHover
    }
}
