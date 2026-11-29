import QtQuick
import Quilt.Style

// Soft's materials and part styles. Five materials do nearly everything:
//
//   card     a panel or popup: extruded far, lit from the top left
//   raised   a button, a thumb, a selected segment: extruded a little; it
//            springs into its inset pair when pressed
//   well     a field, a groove, a box: pressed into the surface
//   knob     a thumb or dial face: the lightest, most raised part
//   glow     the accent, lit: what is "on" (a fill, the primary action)
//
// All of them read the palette, so the same file draws light and dark.
Look {
    id: look

    // --- Materials -----------------------------------------------------------

    Material {
        id: card
        fill: look.palette.raised
        fill2: look.palette.surface
        gradientAngle: 135
        raiseA { x: -9; y: -9; blur: 24; color: look.palette.highlight }
        raiseB { x: 10; y: 10; blur: 26; color: look.palette.lowlight }
    }
    Material {
        id: popupCard
        fill: look.palette.raised
        fill2: look.palette.surface
        gradientAngle: 160
        raiseA { x: -6; y: -6; blur: 18; color: look.palette.highlight }
        raiseB { x: 8; y: 12; blur: 30; color: look.palette.lowlight }
    }
    Material {
        id: raised
        fill: look.palette.raised
        fill2: look.palette.surface
        gradientAngle: 145
        raiseA { x: -4; y: -4; blur: 10; color: look.palette.highlight }
        raiseB { x: 4; y: 5; blur: 12; color: look.palette.lowlight }
        insetA { x: 3; y: 3; blur: 6; color: look.palette.lowlight }
        insetB { x: -3; y: -3; blur: 6; color: look.palette.highlight }
    }
    Material {
        id: well
        fill: look.palette.well
        insetA { x: 3; y: 3; blur: 7; color: look.palette.lowlight }
        insetB { x: -3; y: -3; blur: 7; color: look.palette.highlight }
    }
    Material {
        id: knob
        fill: look.dark ? look.palette.raised : "#fbfcfe"
        fill2: look.palette.surface
        gradientAngle: 145
        raiseA { x: -3; y: -3; blur: 8; color: look.palette.highlight }
        raiseB { x: 4; y: 5; blur: 11; color: look.palette.lowlight }
        insetA { x: 2; y: 2; blur: 5; color: look.palette.lowlight }
        insetB { x: -2; y: -2; blur: 5; color: look.palette.highlight }
    }
    Material {
        id: glow
        fill: look.palette.accent2
        fill2: look.palette.accent
        gradientAngle: 90
        raiseA { y: 3; blur: 14; color: look.alpha(look.palette.accent, 0.42) }
        insetA { x: 2; y: 2; blur: 5; color: look.alpha("#000000", 0.18) }
    }
    // The accent at the bottom of a groove: a lit fill, pressed in with it.
    Material {
        id: litWell
        fill: look.palette.accent2
        fill2: look.palette.accent
        gradientAngle: 90
        insetA { x: 2; y: 2; blur: 5; color: look.alpha("#000000", 0.16) }
        insetB { x: -1; y: -1; blur: 3; color: look.alpha("#ffffff", 0.25) }
    }
    Material {
        id: dangerGlow
        fill: look.palette.danger
        raiseA { y: 2; blur: 10; color: look.alpha(look.palette.danger, 0.4) }
    }
    // Focus is a soft light around a part, not a ring.
    Material {
        id: focusGlow
        fill: "transparent"
        raiseA { blur: 12; spread: 1; color: look.alpha(look.palette.accent, 0.55) }
    }
    Material {
        id: errorGlow
        fill: "transparent"
        border: look.alpha(look.palette.error, 0.7)
        borderWidth: 1.5
        raiseA { blur: 12; spread: 1; color: look.alpha(look.palette.error, 0.5) }
    }

    // What every control shares: it dims when disabled.
    PartStyle {
        id: control
        disabled { ink: look.palette.textTertiary; opacity: 0.55 }
    }
    // A pressed-in part: a field, a groove, a box.
    PartStyle {
        id: sunk
        base: control
        rest { material: well; elevation: -1; ink: look.palette.text }
        hovered.elevation: -1.15
    }
    // An extruded part that gives when pressed.
    PartStyle {
        id: pushed
        base: control
        radius: 999
        rest { material: raised; elevation: 1; ink: look.palette.text }
        hovered.elevation: 1.2              // lifts a little towards the pointer
        pressed { elevation: -0.7; scale: 0.97 }
    }

    // --- Window and docking chrome -------------------------------------------

    canvas: PartStyle { rest.fill: look.palette.canvas }
    panel: PartStyle { rest.material: card }
    tabStrip: PartStyle { rest.fill: "transparent" }
    // The current tab: a small raised pill behind its title.
    tab: PartStyle {
        radius: 999
        inset: 7
        rest { fill: "transparent"; ink: look.palette.textSecondary }
        hovered.ink: look.palette.text
        checked { material: raised; ink: look.palette.text }
        focused.ink: look.palette.accent
    }
    titleBar: PartStyle { rest.fill: look.palette.canvas }
    splitHandle: PartStyle { rest.material: glow }
    dropIndicator: PartStyle {
        rest { material: well; elevation: -1; border: look.alpha(look.palette.accent, 0.6); borderWidth: 1.5 }
    }
    overlay: null

    // --- Popups --------------------------------------------------------------

    popup: PartStyle { radius: 18; rest.material: popupCard }
    toolTip: PartStyle { radius: 12; rest.material: popupCard }
    item: PartStyle {
        base: control
        radius: 10
        rest { fill: "transparent"; ink: look.palette.text }
        hovered { material: well; elevation: -0.7 }
        marked { border: look.alpha(look.palette.accent, 0.6); borderWidth: 1.5 }
        checked { material: glow; ink: look.palette.accentInk; borderWidth: 0 }
    }

    // --- Fields and buttons --------------------------------------------------

    field: PartStyle {
        base: sunk
        flat { material: null; fill: "transparent" }
    }
    fieldLevel: PartStyle {
        rest { material: litWell; elevation: -1; opacity: look.dark ? 0.6 : 0.85 }
        hovered.opacity: 0.95
        pressed.opacity: 1
        driven { fill: look.palette.driven; fill2: look.palette.driven }
    }
    button: PartStyle {
        base: pushed
        flat { material: null; fill: "transparent" }
        checked { elevation: -0.85; ink: look.palette.accent }
        checkedPressed.elevation: -1
    }
    primaryButton: PartStyle {
        base: pushed
        rest { material: glow; ink: look.palette.accentInk }
        hovered.elevation: 1.3
        pressed { elevation: 0.3; scale: 0.97 }
    }
    toolButton: PartStyle {
        base: control
        radius: 999
        rest { fill: "transparent"; ink: look.palette.textSecondary }
        hovered { material: raised; ink: look.palette.text }
        pressed { material: raised; elevation: -0.7; scale: 0.94 }
        checked { material: raised; elevation: -0.85; ink: look.palette.accent }
        danger { material: dangerGlow; ink: "#ffffff" }
    }
    stepButton: PartStyle {
        base: pushed
        rest.ink: look.palette.textSecondary
        hovered.ink: look.palette.text
        pressed { elevation: -0.7; scale: 0.9 }
    }
    segmentTrack: PartStyle { base: sunk; radius: 999 }
    segment: PartStyle {
        base: control
        radius: 999
        rest { fill: "transparent"; ink: look.palette.textSecondary }
        hovered.ink: look.palette.text
        checked { material: raised; elevation: 1; ink: look.palette.text }
        driven.ink: look.palette.driven
        focused { border: look.alpha(look.palette.accent, 0.6); borderWidth: 1.5 }
        pressed { elevation: -0.5; scale: 0.96 }
    }

    // --- Toggles ---------------------------------------------------------------

    checkBox: PartStyle {
        base: sunk
        radius: 6
        pressed.elevation: -1.3
    }
    checkMark: PartStyle {
        rest.ink: look.palette.accent
        driven.ink: look.palette.driven
    }
    switchTrack: PartStyle {
        base: sunk
        radius: 999
        checked { material: litWell; elevation: -1 }
        driven { fill: look.palette.driven; fill2: look.palette.driven }
    }
    switchThumb: PartStyle {
        radius: 999
        rest.material: knob
        pressed { scale: 0.9; elevation: 0.5 }
    }

    // --- Ranges ------------------------------------------------------------------

    sliderTrack: PartStyle { base: sunk; radius: 999 }
    sliderFill: PartStyle {
        radius: 999
        rest.material: glow
        driven { fill: look.palette.driven; fill2: look.palette.driven }
    }
    sliderThumb: PartStyle {
        radius: 999
        rest.material: knob
        hovered.scale: 1.06
        pressed { scale: 0.92; elevation: 0.5 }
        // An accent dot at the thumb's centre.
        painter: Component {
            Item {
                id: thumb
                readonly property Part host: parent as Part
                Rectangle {
                    anchors.centerIn: parent
                    width: Math.round(parent.width * 0.3)
                    height: width
                    radius: width / 2
                    scale: thumb.host ? thumb.host.squish : 1
                    color: !thumb.host ? "transparent"
                         : thumb.host.driven ? thumb.host.theme.palette.driven : thumb.host.theme.palette.accent
                }
            }
        }
    }
    progressFill: PartStyle { radius: 999; rest.material: litWell }
    scrollThumb: PartStyle {
        radius: 999
        rest.fill: look.alpha(look.palette.textTertiary, 0.35)
        hovered.fill: look.alpha(look.palette.textTertiary, 0.55)
        pressed.fill: look.alpha(look.palette.textTertiary, 0.75)
    }
    dialGroove: PartStyle { base: sunk; radius: 999 }
    dialFace: PartStyle {
        radius: 999
        rest { material: knob; ink: look.palette.accent }
        hovered.scale: 1.03
        pressed { scale: 0.95; elevation: 0.5 }
        driven.ink: look.palette.driven
    }
    dialValue: PartStyle {
        rest { fill: "transparent"; ink: look.palette.accent }
        driven.ink: look.palette.driven
    }

    // --- The rest ----------------------------------------------------------------

    spinner: PartStyle { rest.ink: look.palette.accent }
    focusRing: PartStyle {
        rest.material: focusGlow
        invalid.material: errorGlow
    }
    rule: PartStyle {
        rest.fill: look.alpha(look.palette.lowlight, 0.45)
        pressed.fill: look.palette.accent
    }
    section: PartStyle {
        radius: 10
        rest.fill: "transparent"
        hovered.fill: look.alpha(look.palette.lowlight, 0.16)
        focused.fill: look.alpha(look.palette.lowlight, 0.16)
    }
}
