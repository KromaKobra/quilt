import QtQuick
import Quilt.Style

// Soft: a smart-home panel. One matte material; everything is extruded from
// it or pressed into it, lit from the top left; one restrained accent marks
// state. Pressing feels like soft rubber: a press springs the part in and
// it bounces back.
//
//     import Quilt.Themes.Soft
//     Component.onCompleted: Theme.spec = soft
//     Soft { id: soft }
//
// The palettes are here; the materials and part styles in SoftLook.qml.
ThemeSpec {
    name: "Soft"
    description: "One matte off-white material; everything extruded or pressed in with paired light and dark shadows; one restrained accent for state."
    question: "Can depth alone, with no lines and no second colour, carry structure and state?"
    credits: "Nunito by The Nunito Project Authors (SIL Open Font License 1.1)."
    fonts: [Qt.resolvedUrl("fonts/Nunito.ttf")]

    // Neumorphism trades contrast for calm on purpose: the light accent and
    // the white ink on it are softer than Quilt's rules ask (2.5:1 and 3:1).
    // A state never rests on the accent alone: it also has a shape (a lit
    // fill, a raised or pressed part, a tick). Text meets the usual targets.
    contrastTargets: ({ accent: 2.4, accentInk: 3.0 })

    light: Colors {
        // One material: canvas, panels and controls are the same colour.
        canvas: "#e6e9f0"
        surface: "#e6e9f0"
        raised: "#f0f2f7"           // the lit side of a convex part
        control: "#e6e9f0"
        controlHover: "#eceef4"
        controlFill: "#d6dbe5"
        border: "#d0d5df"
        well: "#e1e4eb"             // the floor of a pressed-in part
        shadow: "#40a3b1c6"
        highlight: "#f5ffffff"      // light from the top left
        lowlight: "#99a3b1c6"       // shade to the bottom right

        text: "#2e3446"
        textSecondary: "#5d6478"
        textTertiary: "#7a8193"

        accent: "#ff5f2e"
        accent2: "#ff9a6b"          // the lit end of the accent's gradient
        accentInk: "#ffffff"
        driven: "#7b5cf0"
        error: "#e5484d"
        warning: "#b8730a"
        success: "#23894c"
        danger: "#ff5f57"
        selection: "#29ff5f2e"
        textSelection: "#4dff5f2e"
    }

    dark: Colors {
        dark: true
        canvas: "#2a2d35"
        surface: "#2a2d35"
        raised: "#30333c"
        control: "#2a2d35"
        controlHover: "#2e313a"
        controlFill: "#3a3e49"
        border: "#3a3e48"
        well: "#25282f"
        shadow: "#80000000"
        highlight: "#12ffffff"
        lowlight: "#b30d0f13"

        text: "#e8eaf0"
        textSecondary: "#a9afbd"
        textTertiary: "#878d9d"

        accent: "#ff7a45"
        accent2: "#ffa577"
        accentInk: "#2a160c"
        driven: "#a68cff"
        error: "#ff6b6f"
        warning: "#e0a53a"
        success: "#4fcf8a"
        danger: "#ff5f57"
        selection: "#33ff7a45"
        textSelection: "#59ff7a45"
    }

    type {
        fontFamily: "Nunito"
        fontSize: 13
        fontSizeSmall: 11
        fontSizeTitle: 11
        fontWeight: Font.Medium
        fontWeightStrong: Font.Bold
        titleCapitalization: Font.AllUppercase
        titleLetterSpacing: 1.6
        textRenderType: Text.QtRendering
        iconStrokeWidth: 1.5
    }

    metrics {
        controlHeight: 32
        rowHeight: 42
        tabHeight: 44
        titleBarHeight: 46
        gap: 22                     // room for two panels' shadows
        spacingTiny: 4
        spacingSmall: 8
        spacing: 12
        spacingLarge: 18
        spacingHuge: 28
        dockMargin: 18              // and for a panel's shadow at the window's edge
        panelPadding: 18
        gutter: 18
        controlPadding: 12
        glyphSize: 14
        radius: 24
        controlRadius: 12
        innerRadius: 9
        focusWidth: 2
        focusOffset: 0
        paintOverflow: 26
        trackThickness: 12
        thumbSize: 24
        switchWidth: 50
        switchHeight: 28
        checkSize: 20
        knobSize: 56
        dialStroke: 5
    }

    motion {
        durationFast: 110
        duration: 200
        durationLayout: 260
        durationSlow: 360
        easing: Easing.OutCubic
        // Soft rubber: quick to give, with a little bounce on the way back.
        springFrequency: 4.2
        springDamping: 0.45
    }

    look: Component { SoftLook { } }
}
