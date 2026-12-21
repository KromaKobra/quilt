import QtQuick
import Quilt.Style

// Quilt: quiet chrome, in a dark and a light version.
// See docs/reference/style.md for palette roles.
//
//     import Quilt.Themes.Quilt
//     Component.onCompleted: Theme.spec = quilt
//     QuiltSpec { id: quilt }
//
// The palettes are here; the part styles in QuiltLook.qml. A theme that only
// wants other colours can be a ThemeSpec with two palettes and this look:
// `look: Component { QuiltLook { } }`.
ThemeSpec {
    name: "Quilt"
    description: "Quiet chrome: the interface is the quietest thing on screen, and the user's values are the brightest."

    light: Colors {
        canvas: "#e4e6ea"
        surface: "#fafafb"
        raised: "#ffffff"
        control: "#eceef1"
        controlHover: "#e2e5e9"
        controlFill: "#d2d6dc"
        border: "#dadde2"
        shadow: Qt.rgba(0.1, 0.12, 0.16, 0.12)
        well: "#eef0f3"
        text: "#1b1d21"
        textSecondary: "#565c66"
        textTertiary: "#7b818b"
        accent: "#2a66dd"
        accentInk: "#ffffff"
        driven: "#6f4ad3"
        error: "#c92f3a"
        warning: "#946000"
        success: "#1f7a3d"
    }

    dark: Colors {
        dark: true
        canvas: "#0e0f12"
        surface: "#1a1c20"
        raised: "#23262b"
        control: "#272a30"
        controlHover: "#2f3239"
        controlFill: "#3a3e47"
        border: "#2d3037"
        well: "#121316"
        text: "#e4e6ea"
        textSecondary: "#9ca1ab"
        textTertiary: "#787d87"
        accent: "#4c8dff"
        accentInk: "#0e0f12"
        driven: "#a98bf5"
        error: "#f0616d"
        warning: "#e0a53a"
        success: "#3fbf73"
    }

    metrics {
        gap: 0              // panels sit flush, parted by QuiltLook's panelDivider
        windowRadius: 10
    }

    look: Component { QuiltLook { } }
}
