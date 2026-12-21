import QtQuick
import QtQuick.Shapes

// The filled shapes of an Icon whose glyph has any (a theme's glyph in SVG
// markup), filled as SVG fills them (nonzero winding). Icon adds one only to
// such glyphs: most are only stroked, and every Icon would otherwise pay for
// a second path.
ShapePath {
    id: fill
    required property Icon icon

    strokeWidth: -1
    strokeColor: "transparent"
    fillColor: fill.icon.color
    fillRule: ShapePath.WindingFill
    PathSvg { path: fill.icon._glyph.fill }
}
