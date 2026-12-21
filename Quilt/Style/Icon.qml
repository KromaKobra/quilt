import QtQuick
import Quilt.Style
import QtQuick.Shapes
// Icons.js holds the table of glyph paths and converts a theme's own (see that file).
import "Icons.js" as Icons

// A small glyph, drawn in one colour.
//
//     Icon { name: "chevron-down"; theme: control.theme }
//     Icon { path: "M 2 6 H 10"; color: Theme.palette.accent }     // your own
//
// Names: close, minimize, maximize, restore, popout, menu, more, grip,
// chevron-down/-up/-left/-right, arrow-down/-up/-left/-right, check, dash,
// plus, minus, undo, redo, reset, copy, trash, link, unlink, search, filter,
// settings, eye, eye-off, lock, unlock, info, help, warning, play, pause,
// stop, calendar, folder, file, grid, layers, and any the theme adds.
// `names` lists them all.
//
// A theme may redraw any of them and add its own (Typography.icons), as
// path data or SVG markup on its own grid (Typography.iconGrid), and sets
// the stroke and its caps. `theme` says which theme: Quilt's controls pass
// their own, so icons follow a ThemeScope; left alone, it is the
// application's theme.
//
// Quilt's own glyphs are SVG path data on a 12-unit grid, drawn with Qt
// Quick Shapes. SVG path commands: M x y moves the pen, L/H/V draw lines,
// A draws an arc, C a curve, Z closes.
Item {
    id: icon

    property string name                    // one of the names above
    property string path                    // SVG path data on a 12 x 12 grid; replaces `name`
    property ThemeInstance theme: Theme.instance
    property color color: icon.theme.palette.textSecondary   // stroke and fill colour
    property real size: icon.theme.metrics.glyphSize     // width and height in pixels
    property real strokeWidth: icon.theme.type.iconStrokeWidth   // line thickness, in units of a 12-unit grid

    // Every glyph name, Quilt's and the theme's, for code that wants to show or check them.
    readonly property var names: Icons.names(icon.theme.type)

    // What is drawn: { stroke, fill, grid, dots }, the glyph's stroked and
    // filled path data and the grid they are on. Converted once per glyph and
    // shared by every Icon that draws it; follows changes to the theme's icons.
    readonly property var _glyph: icon.path !== "" ? Icons.custom(icon.path)
        : Icons.glyph(icon.name, icon.theme.type)

    implicitWidth: size
    implicitHeight: size

    // The glyph is drawn at its grid's size (12 x 12, or the theme's) and
    // scaled to `size`; vector drawing stays sharp at any scale. The stroke is
    // scaled up from the 12-unit grid, so one width suits every glyph.
    Shape {
        id: shape
        anchors.centerIn: parent
        width: icon._glyph.grid
        height: icon._glyph.grid
        scale: icon.size / icon._glyph.grid
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: icon.color
            // Glyphs made of dots (Icons.dotted) get a slightly thicker stroke.
            strokeWidth: (icon.strokeWidth + (icon._glyph.dots ? 0.4 : 0)) * icon._glyph.grid / 12
            fillColor: "transparent"
            capStyle: icon.theme.type.iconCap
            joinStyle: icon.theme.type.iconJoin
            PathSvg { path: icon._glyph.stroke }
        }
    }

    // A glyph with filled shapes (a theme's, in markup) gets a second path
    // for them, added the first time this Icon draws one and kept after.
    on_GlyphChanged: {
        if (icon._glyph.fill !== "" && shape.data.length === 1)
            shape.data.push(Qt.createComponent("IconFill.qml").createObject(shape, { icon: icon }))
    }
}
