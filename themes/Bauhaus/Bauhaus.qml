import QtQuick
import QtQuick.Shapes
import Quilt.Style

// Bauhaus: a print-shop poster. Cream paper and four inks (red, yellow,
// blue, black); every part is a circle, a half-circle, a square or a
// triangle on a strict 8 px grid. The controls are the shapes: a switch's
// thumb is a disc, a slider's a diamond, a tick a red dot. Shapes turn by
// quarter turns and assemble when they first appear.
//
//     import Quilt.Themes.Bauhaus
//     Component.onCompleted: Theme.spec = bauhaus
//     Bauhaus { id: bauhaus }
//
// The palettes are here; the materials, part styles and painters in
// BauhausLook.qml.
ThemeSpec {
    name: "Bauhaus"
    description: "Cream paper and four inks; built only from circles, half-circles, squares and triangles on a strict grid. Shapes turn by quarter turns and assemble on entry."
    question: "Can flat colour and pure geometry, with no shadow and no corner, carry structure and state?"
    credits: "Jost by The Jost Project Authors (SIL Open Font License 1.1)."
    fonts: [Qt.resolvedUrl("fonts/Jost.ttf")]

    // One red works in both modes: it reads on paper and on black, and cream
    // reads on it. Yellow and blue are fills (BauhausLook.qml); yellow is
    // never text. Blue is also `driven`. A green, the one colour outside the
    // four inks, says only that something worked (`success`).
    light: Colors {
        canvas: "#dfd3bb"           // the tan board the sheets are pinned to
        surface: "#f3ebdd"          // paper
        raised: "#faf5ec"
        control: "#ece2cf"
        controlHover: "#e6dac4"
        controlFill: "#d9ccb4"
        border: "#1c1b1f"
        well: "#e8dcc7"
        // Flat: no shadows anywhere.
        shadow: "transparent"
        highlight: "transparent"
        lowlight: "transparent"

        text: "#1c1b1f"
        textSecondary: "#4f4a42"
        textTertiary: "#7a7266"

        accent: "#cb3a25"
        accent2: "#cb3a25"
        accentInk: "#fbf6ec"
        driven: "#2449a0"
        error: "#b3261e"
        warning: "#8f6a00"
        success: "#2e6b3a"
        danger: "#cb3a25"
        dangerInk: "#fbf6ec"
        selection: "#33cb3a25"
        textSelection: "#59ecb22b"
    }

    dark: Colors {
        dark: true
        canvas: "#121113"
        surface: "#1d1c1f"          // black card stock
        raised: "#26252a"
        control: "#26252a"
        controlHover: "#2e2d32"
        controlFill: "#3a383e"
        border: "#f1e9da"
        well: "#151417"
        shadow: "transparent"
        highlight: "transparent"
        lowlight: "transparent"

        text: "#f1e9da"
        textSecondary: "#bdb4a4"
        textTertiary: "#8f877a"

        accent: "#cb3a25"
        accent2: "#cb3a25"
        accentInk: "#fbf6ec"
        driven: "#5b84e0"
        error: "#e8604a"
        warning: "#e9b424"
        success: "#6cc07a"
        danger: "#cb3a25"
        dangerInk: "#fbf6ec"
        selection: "#40cb3a25"
        textSelection: "#66e9b424"
    }

    type {
        fontFamily: "Jost"
        fontSize: 13
        fontSizeSmall: 11
        fontSizeTitle: 12
        fontWeight: Font.Medium
        fontWeightStrong: Font.Bold
        titleCapitalization: Font.AllLowercase
        titleLetterSpacing: 0.4
        textRenderType: Text.QtRendering
        iconStrokeWidth: 2
        iconCap: ShapePath.SquareCap
        // Direction as triangles, "more" as squares.
        icons: ({
            "chevron-down": "M 2.5 4 H 9.5 L 6 8.5 Z",
            "chevron-up": "M 2.5 8 H 9.5 L 6 3.5 Z",
            "chevron-right": "M 4 2.5 V 9.5 L 8.5 6 Z",
            "chevron-left": "M 8 2.5 V 9.5 L 3.5 6 Z",
            "more": "M 2 5.5 H 3 V 6.5 H 2 Z M 5.5 5.5 H 6.5 V 6.5 H 5.5 Z M 9 5.5 H 10 V 6.5 H 9 Z"
        })
    }

    // A strict 8 px grid; no corners, no room for shadows.
    metrics {
        controlHeight: 32
        rowHeight: 40
        tabHeight: 40
        titleBarHeight: 40
        gap: 16
        dockMargin: 16
        spacingTiny: 4
        spacingSmall: 8
        spacing: 16
        spacingLarge: 24
        spacingHuge: 40
        panelPadding: 16
        gutter: 16
        controlPadding: 16
        glyphSize: 16
        radius: 0
        controlRadius: 0
        innerRadius: 0
        focusWidth: 3
        focusOffset: 2
        outlineWidth: 0
        paintOverflow: 6
        trackThickness: 8
        thumbSize: 24
        switchWidth: 48
        switchHeight: 24
        checkSize: 16
        knobSize: 56
        dialStroke: 8
    }

    motion {
        durationFast: 90
        duration: 180
        durationLayout: 320
        durationSlow: 360
        easing: Easing.OutQuart
        // Mechanical, not rubber: a crisp click with a hair of overshoot.
        springFrequency: 7
        springDamping: 0.8
        pressTravel: 0
        caretStyle: ThemeSpec.Block
        knobDrag: ThemeSpec.Rotary
        drawIn: true                // shapes assemble when they first appear
    }

    look: Component { BauhausLook { } }
}
