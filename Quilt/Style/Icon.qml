import QtQuick
import Quilt.Style
import QtQuick.Shapes
// Icons.js holds the table of glyph paths (see that file).
import "Icons.js" as Icons

// A small line glyph drawn on a 12-unit grid.
//
//     Icon { name: "chevron-down"; theme: control.theme }
//     Icon { path: "M 2 6 H 10"; color: Theme.palette.accent }     // your own
//
// Names: close, minimize, maximize, restore, popout, menu, more, grip,
// chevron-down/-up/-left/-right, arrow-down/-up/-left/-right, check, dash,
// plus, minus, undo, redo, reset, copy, trash, link, unlink, search, filter,
// settings, eye, eye-off, lock, unlock, info, help, warning, play, pause,
// stop, calendar, folder, file, grid, layers. `names` lists them. A theme
// may redraw any of them (Typography.icons) and sets the stroke and its caps.
// `theme` says which: Quilt's controls pass their own, so icons follow a
// ThemeScope; left alone, it is the application's theme.
//
// Drawn with Qt Quick Shapes from SVG path data. SVG path commands: M x y
// moves the pen, L/H/V draw lines, A draws an arc, C a curve, Z closes.
Item {
    id: icon

    property string name                    // one of the names above
    property string path                    // SVG path data on a 12 x 12 grid; replaces `name`
    property ThemeInstance theme: Theme.instance
    property color color: icon.theme.palette.textSecondary   // stroke colour
    property real size: icon.theme.metrics.glyphSize     // width and height in pixels
    property real strokeWidth: icon.theme.type.iconStrokeWidth   // line thickness, in grid units

    // Every glyph name, for code that wants to show or check them.
    readonly property var names: Icons.names()

    implicitWidth: size
    implicitHeight: size

    // Paths are written for a 12 x 12 box, so the shape is drawn at 12 x 12 and
    // scaled up or down to `size`; vector drawing stays sharp at any scale.
    Shape {
        anchors.centerIn: parent
        width: 12
        height: 12
        scale: icon.size / 12
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: icon.color
            // Glyphs made of dots (Icons.dotted) get a slightly thicker stroke.
            strokeWidth: icon.path === "" && Icons.dotted[icon.name] ? icon.strokeWidth + 0.4 : icon.strokeWidth
            fillColor: "transparent"
            capStyle: icon.theme.type.iconCap
            joinStyle: icon.theme.type.iconJoin
            // Your own `path` wins; otherwise look the name up, letting the theme's
            // own icons (Typography.icons) replace Quilt's.
            PathSvg { path: icon.path !== "" ? icon.path : Icons.path(icon.name, icon.theme.type.icons) }
        }
    }
}
