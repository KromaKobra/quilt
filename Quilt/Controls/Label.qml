import QtQuick
import QtQuick.Templates as T
import Quilt.Style

// Text in the theme's font and colour. `dim` gives the secondary colour
// that labels use.
//
// `textStyle` names one of the theme's text styles (see TextStyle), and the
// label takes its font and colour from it:
//
//     Label { text: album.title; textStyle: "heading" }
//
// Every theme has body, secondary, caption and title; a theme may add its
// own. A name the theme doesn't have leaves the label as it is without one.
// Disabled, the label is drawn in textTertiary either way.
T.Label {
    id: label

    property bool dim: false   // true: the secondary (dimmer) text colour, as row labels use
    property string textStyle  // a text style's name: "caption", "title", one of the theme's own

    // The theme this label draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance
    // The text style found for `textStyle`; null: none. (`look.textStyles` is
    // a table by name: reading it follows styles the theme adds or renames.)
    readonly property TextStyle _style: label.textStyle !== "" ? label.theme.look.textStyles[label.textStyle] ?? null : null

    color: !enabled ? label.theme.palette.textTertiary
         : _style ? _style.color
         : dim ? label.theme.palette.textSecondary : label.theme.palette.text
    linkColor: label.theme.palette.accent   // the colour of links in rich text
    font.family: _style ? _style.family : label.theme.type.fontFamily
    font.pixelSize: _style ? _style.size : label.theme.type.fontSize
    font.weight: _style ? _style.weight : Font.Normal
    font.italic: _style ? _style.italic : false
    font.letterSpacing: _style ? _style.letterSpacing : 0
    font.capitalization: _style ? _style.capitalization : Font.MixedCase
    renderType: label.theme.type.textRenderType
}
