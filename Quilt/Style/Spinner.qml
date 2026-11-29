import QtQuick
import QtQuick.Shapes
import Quilt.Style

// A busy indicator's turning arc, in the theme's spinner ink (Part.Spinner)
// unless `color` is set. A theme can draw its own with a painter.
Part {
    id: spinner

    property bool running: false
    property color strokeColor: ink     // the arc's colour

    kind: Part.Spinner

    Shape {
        anchors.centerIn: parent
        width: 16
        height: 16
        scale: Math.min(spinner.width, spinner.height) / 16
        visible: !spinner.style || !spinner.style.painter
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: spinner.strokeColor
            strokeWidth: 1.8
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: 8; centerY: 8; radiusX: 6; radiusY: 6; startAngle: 0; sweepAngle: 270 }
        }
        RotationAnimator on rotation {
            running: spinner.running && spinner.visible
            from: 0
            to: 360
            duration: 800
            loops: Animation.Infinite
        }
    }
}
