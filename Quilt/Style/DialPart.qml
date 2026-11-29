import QtQuick
import QtQuick.Shapes
import Quilt.Style

// The face of a knob: a groove (Part.DialGroove) holding a disc
// (Part.DialFace), an arc from `origin` to `position` around a 270° scale
// with the gap at the bottom, and a pointer at the value. The arcs take
// their colours from Part.DialValue: `fill` for the scale, `ink` for the
// value. The pointer is the face's ink.
Part {
    id: dial

    property real position: 0           // 0..1 along the scale
    property real origin: 0             // 0..1 where the arc starts: 0.5 for a pan knob
    property bool mixed: false          // no arc, no pointer

    // Degrees, clockwise from 3 o'clock, as PathAngleArc counts them.
    readonly property real angle: 135 + 270 * position
    readonly property real originAngle: 135 + 270 * origin
    readonly property real stroke: theme ? theme.metrics.dialStroke : 3
    // The arcs' radius: in the middle of the groove.
    readonly property real r: Math.min(width, height) / 2 - stroke / 2 - 1

    kind: Part.DialGroove
    focusRing: true
    ringOffset: 1

    // The disc, inside the arcs.
    Part {
        id: face
        kind: Part.DialFace
        theme: dial.theme
        anchors.centerIn: parent
        width: Math.max(0, Math.min(dial.width, dial.height) - 2 * (dial.stroke + 4))
        height: width
        hovered: dial.hovered
        pressed: dial.pressed
        driven: dial.driven
    }
    // Resolves the arcs' colours; draws nothing itself.
    Part {
        id: value
        kind: Part.DialValue
        theme: dial.theme
        showFace: false
        hovered: dial.hovered
        pressed: dial.pressed
        driven: dial.driven
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        // The full 270° scale.
        ShapePath {
            strokeColor: value.fill
            strokeWidth: dial.stroke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: dial.width / 2; centerY: dial.height / 2
                radiusX: dial.r; radiusY: dial.r
                startAngle: 135; sweepAngle: 270
            }
        }
        // The value: from the origin to the current position.
        ShapePath {
            strokeColor: dial.mixed ? "transparent" : value.ink
            strokeWidth: dial.stroke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: dial.width / 2; centerY: dial.height / 2
                radiusX: dial.r; radiusY: dial.r
                startAngle: dial.originAngle; sweepAngle: dial.angle - dial.originAngle
            }
        }
    }

    // The pointer: a short line aimed at the value.
    Item {
        visible: !dial.mixed
        x: dial.width / 2
        y: dial.height / 2
        rotation: dial.angle
        transformOrigin: Item.TopLeft
        Rectangle {
            x: dial.r * 0.3
            y: -1
            width: dial.r * 0.7 - dial.stroke / 2 - 2
            height: 2
            radius: height / 2
            color: face.ink
        }
    }
}
