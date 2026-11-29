import QtQuick
import QtQuick.Templates as T
import Quilt.Style

// Text in the theme's font and colour. `dim` gives the secondary colour
// that labels use.
T.Label {
    id: label

    property bool dim: false   // true: the secondary (dimmer) text colour, as row labels use

    // The theme this label draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    color: !enabled ? label.theme.palette.textTertiary : dim ? label.theme.palette.textSecondary : label.theme.palette.text
    linkColor: label.theme.palette.accent   // the colour of links in rich text
    font.family: label.theme.type.fontFamily
    font.pixelSize: label.theme.type.fontSize
    renderType: label.theme.type.textRenderType
}
