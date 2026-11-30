pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import Quilt.Style

// Bauhaus's part styles and painters. No materials: every face is a flat
// block of one ink, square (radius 0) or round (999). Four inks do it all:
//
//   red      what is on or chosen: a tick, a switch, the main action
//   yellow   a slider's fill, a hovered tool, a split being dragged
//   blue     a hovered button; a value driven from elsewhere
//   black    structure: buttons, grooves, a knob, rules
//
// The palette's text colour is black in light mode and cream in dark, so a
// block filled with it inverts with the mode. Most controls draw their text
// in the palette's text colour whatever is behind it; only buttons and tabs
// take the part's ink. So a part behind palette text is marked with `mark`
// (yellow, or blue in dark mode), never with black.
//
// Painters draw the shapes a box can't: a diamond, a half-disc, a triangle,
// four quarter-discs. They turn by quarter turns with the part's state, and
// assemble (grow and turn into place) when they first appear, unless
// motion.drawIn is off (it is under reduced motion).
Look {
    id: look

    // Blocks of colour that don't change with the mode.
    readonly property color cream: "#fbf6ec"
    readonly property color coal: "#1c1b1f"
    readonly property color red: look.palette.accent
    readonly property color yellow: "#ecb22b"
    readonly property color blue: "#2a52b0"
    // Behind text in the palette's colour: a selection, a hover.
    readonly property color mark: look.dark ? look.blue : look.yellow
    // Grooves: black on paper; on black card stock, a lighter black.
    readonly property color groove: look.dark ? look.palette.controlFill : look.palette.text

    // What every control shares: it dims when disabled.
    PartStyle {
        id: control
        radius: 0
        disabled { ink: look.palette.textTertiary; opacity: 0.5 }
    }

    // --- Window and docking chrome -------------------------------------------

    canvas: PartStyle { rest.fill: look.palette.canvas }
    panel: PartStyle { radius: 0; rest.fill: look.palette.surface }
    tabStrip: PartStyle { rest.fill: "transparent" }
    // The current tab: a black block; in the active panel, a red one.
    tab: PartStyle {
        radius: 0
        rest { fill: "transparent"; ink: look.palette.textSecondary }
        hovered.ink: look.palette.text
        checked { fill: look.palette.text; ink: look.palette.surface }
        focused { fill: look.red; ink: look.cream }
    }
    titleBar: PartStyle { rest.fill: look.palette.canvas }
    splitHandle: PartStyle { radius: 0; rest.fill: look.yellow }
    dropIndicator: PartStyle {
        radius: 0
        rest { fill: look.alpha(look.blue, 0.3); border: look.blue; borderWidth: 3 }
    }
    overlay: null

    // --- Popups --------------------------------------------------------------

    popup: PartStyle {
        radius: 0
        rest { fill: look.palette.surface; border: look.palette.text; borderWidth: 2 }
    }
    toolTip: PartStyle {
        radius: 0
        rest { fill: look.palette.raised; border: look.palette.text; borderWidth: 2 }
    }
    item: PartStyle {
        base: control
        rest { fill: "transparent"; ink: look.palette.text }
        hovered.fill: look.alpha(look.mark, 0.45)
        marked { border: look.red; borderWidth: 2 }
        checked.fill: look.mark
    }

    // --- Fields and buttons --------------------------------------------------

    field: PartStyle {
        base: control
        rest { fill: look.palette.well; border: "transparent"; borderWidth: 2; ink: look.palette.text }
        hovered.border: look.alpha(look.palette.text, 0.45)
        focused.border: look.palette.text
        flat { fill: "transparent"; border: "transparent" }
        driven.border: look.palette.driven
        invalid.border: look.palette.error
    }
    fieldLevel: PartStyle {
        radius: 0
        rest { fill: look.dark ? look.red : look.yellow; opacity: 0.85 }
        hovered.opacity: 0.95
        pressed.opacity: 1
        driven.fill: look.dark ? look.blue : look.alpha(look.blue, 0.4)
    }
    // A black block; blue under the pointer, red when pressed or on.
    button: PartStyle {
        base: control
        rest { fill: look.palette.text; ink: look.palette.surface }
        flat { fill: "transparent"; ink: look.palette.text }
        hovered { fill: look.blue; ink: look.cream }
        checked { fill: look.red; ink: look.cream }
        pressed { fill: look.red; ink: look.cream; scale: 0.94 }
    }
    primaryButton: PartStyle {
        base: control
        rest { fill: look.red; ink: look.cream }
        hovered { fill: look.palette.text; ink: look.palette.surface }
        pressed { fill: look.red; ink: look.cream; scale: 0.94 }
    }
    toolButton: PartStyle {
        base: control
        rest { fill: "transparent"; ink: look.palette.textSecondary }
        hovered { fill: look.mark; ink: look.palette.text }
        checked { fill: look.palette.controlFill; ink: look.red }
        pressed { fill: look.mark; scale: 0.9 }
        danger { fill: look.palette.danger; ink: look.palette.dangerInk }
    }
    // The − and + in a field: discs.
    stepButton: PartStyle {
        base: control
        radius: 999
        rest { fill: "transparent"; ink: look.palette.textSecondary }
        hovered { fill: look.alpha(look.mark, 0.6); ink: look.palette.text }
        pressed { fill: look.mark; scale: 0.88 }
    }
    segmentTrack: PartStyle {
        radius: 0
        rest { fill: look.palette.control; border: look.palette.text; borderWidth: 2 }
    }
    segment: PartStyle {
        base: control
        rest { fill: "transparent"; ink: look.palette.textSecondary }
        hovered.ink: look.palette.text
        checked { fill: look.mark; ink: look.palette.text }
        focused { border: look.red; borderWidth: 2 }
        driven { border: look.palette.driven; borderWidth: 3 }
        pressed.scale: 0.96
    }

    // --- Toggles ---------------------------------------------------------------

    // A square outline; ticked, a red disc grows in it (half a disc: mixed).
    checkBox: PartStyle {
        base: control
        rest { fill: "transparent"; border: look.palette.text; borderWidth: 2 }
        hovered.fill: look.alpha(look.mark, 0.45)
        pressed.scale: 0.9
        invalid.border: look.palette.error
        painter: Component {
            Item {
                id: tick
                readonly property var host: parent
                // Starts unassembled when it should draw in, then settles.
                property bool entered: !(host && host.theme.motion.drawIn)
                Component.onCompleted: entered = true
                readonly property real d: Math.round(width * 0.56)

                Item {
                    anchors.centerIn: parent
                    // Mixed: only the disc's left half.
                    anchors.horizontalCenterOffset: tick.host && tick.host.mixed ? -tick.d / 4 : 0
                    width: tick.host && tick.host.mixed ? tick.d / 2 : tick.d
                    height: tick.d
                    clip: true
                    scale: tick.entered && tick.host && tick.host.checked ? tick.host.squish : 0
                    Behavior on scale {
                        NumberAnimation {
                            duration: tick.host ? tick.host.theme.motion.duration : 0
                            easing.type: Easing.OutBack
                        }
                    }
                    Rectangle {
                        width: tick.d
                        height: tick.d
                        radius: tick.d / 2
                        color: !tick.host ? "transparent"
                             : tick.host.driven ? tick.host.theme.palette.driven : tick.host.theme.palette.accent
                    }
                }
            }
        }
    }
    // The disc draws the tick (above); Quilt's own tick is hidden.
    checkMark: PartStyle { rest.ink: "transparent" }
    switchTrack: PartStyle {
        base: control
        rest.fill: look.groove
        checked.fill: look.red
        driven.fill: look.blue
    }
    // A cream disc holding a black half-disc, which turns two quarter turns
    // to face the way the thumb went.
    switchThumb: PartStyle {
        radius: 999
        rest.fill: look.cream
        pressed.scale: 0.88
        painter: Component {
            Item {
                id: thumb
                readonly property Part host: parent as Part
                property bool entered: !(host && host.theme.motion.drawIn)
                Component.onCompleted: entered = true
                readonly property real d: Math.round(width * 0.5)

                Item {
                    anchors.centerIn: parent
                    width: thumb.d
                    height: thumb.d
                    scale: thumb.entered && thumb.host ? thumb.host.squish : 0
                    rotation: (thumb.entered ? 0 : -90) + (thumb.host && thumb.host.checked ? 180 : 0)
                    Behavior on scale {
                        NumberAnimation { duration: thumb.host ? thumb.host.theme.motion.durationLayout : 0; easing.type: Easing.OutBack }
                    }
                    Behavior on rotation {
                        NumberAnimation { duration: thumb.host ? thumb.host.theme.motion.durationLayout : 0; easing.type: Easing.OutBack }
                    }
                    // The left half of a disc: its round side faces back.
                    Item {
                        width: thumb.d / 2
                        height: thumb.d
                        clip: true
                        Rectangle {
                            width: thumb.d
                            height: thumb.d
                            radius: thumb.d / 2
                            color: look.coal
                        }
                    }
                }
            }
        }
    }

    // --- Ranges ------------------------------------------------------------------

    sliderTrack: PartStyle { radius: 0; rest.fill: look.groove }
    sliderFill: PartStyle {
        radius: 0
        rest.fill: look.yellow
        driven.fill: look.blue
    }
    // A diamond (a square at 45°) that turns a quarter when grabbed. The
    // face is bare; the ink colours the diamond.
    sliderThumb: PartStyle {
        rest { fill: "transparent"; ink: look.cream }
        hovered.ink: look.yellow
        pressed { ink: look.red; scale: 0.9 }
        painter: Component {
            Item {
                id: diamond
                readonly property Part host: parent as Part
                property bool entered: !(host && host.theme.motion.drawIn)
                Component.onCompleted: entered = true
                readonly property real side: Math.round(Math.min(width, height) / Math.SQRT2)

                Rectangle {
                    anchors.centerIn: parent
                    width: diamond.side
                    height: diamond.side
                    color: diamond.host ? diamond.host.ink : "transparent"
                    border.color: look.coal
                    border.width: 2
                    antialiasing: true
                    scale: diamond.entered && diamond.host ? diamond.host.squish : 0
                    rotation: (diamond.entered ? 45 : -45) + (diamond.host && diamond.host.pressed ? 90 : 0)
                    Behavior on scale {
                        NumberAnimation { duration: diamond.host ? diamond.host.theme.motion.durationLayout : 0; easing.type: Easing.OutBack }
                    }
                    Behavior on rotation {
                        NumberAnimation { duration: diamond.host ? diamond.host.theme.motion.duration : 0; easing.type: Easing.OutBack }
                    }
                }
            }
        }
    }
    progressTrack: PartStyle { radius: 0; rest.fill: look.alpha(look.palette.text, 0.15) }
    progressFill: PartStyle { radius: 0; rest.fill: look.red }
    scrollThumb: PartStyle {
        radius: 0
        rest.fill: look.alpha(look.palette.text, 0.35)
        hovered.fill: look.alpha(look.palette.text, 0.6)
        pressed.fill: look.red
    }
    // A knob: a black disc, a yellow face with a red triangle at the top,
    // the value in red.
    dialGroove: PartStyle { radius: 999; rest.fill: look.groove }
    dialFace: PartStyle {
        radius: 999
        rest { fill: look.yellow; ink: look.coal }
        pressed.scale: 0.94
        driven { fill: look.blue; ink: look.cream }
        painter: Component {
            Item {
                id: face
                readonly property Part host: parent as Part
                property bool entered: !(host && host.theme.motion.drawIn)
                Component.onCompleted: entered = true
                readonly property real s: Math.max(4, Math.round(width * 0.2))

                Shape {
                    x: (face.width - face.s) / 2
                    y: Math.round(face.height * 0.1)
                    width: face.s
                    height: face.s
                    preferredRendererType: Shape.CurveRenderer
                    scale: face.entered ? 1 : 0
                    rotation: face.entered ? 0 : -90
                    Behavior on scale {
                        NumberAnimation { duration: face.host ? face.host.theme.motion.durationLayout : 0; easing.type: Easing.OutBack }
                    }
                    Behavior on rotation {
                        NumberAnimation { duration: face.host ? face.host.theme.motion.durationLayout : 0; easing.type: Easing.OutBack }
                    }
                    ShapePath {
                        strokeColor: "transparent"
                        fillColor: face.host && face.host.driven ? look.cream : look.red
                        PathPolyline { path: [Qt.point(face.s / 2, 0), Qt.point(face.s, face.s), Qt.point(0, face.s), Qt.point(face.s / 2, 0)] }
                    }
                }
            }
        }
    }
    dialValue: PartStyle {
        rest { fill: look.alpha(look.cream, 0.22); ink: look.red }
        driven.ink: look.palette.driven
    }

    // --- The rest ----------------------------------------------------------------

    // Busy: four quarter-discs (red, yellow, blue, black) making a circle,
    // turning a quarter at a time.
    spinner: PartStyle {
        rest.ink: look.red
        painter: Component {
            Item {
                id: wheel
                readonly property var host: parent
                property bool entered: !(host && host.theme.motion.drawIn)
                Component.onCompleted: entered = true
                readonly property real d: Math.min(width, height)
                readonly property real r: d / 2
                property int turns: 0           // quarter turns so far

                Item {
                    id: disc
                    anchors.centerIn: parent
                    width: wheel.d
                    height: wheel.d
                    scale: wheel.entered ? 1 : 0
                    Behavior on scale {
                        NumberAnimation { duration: wheel.host ? wheel.host.theme.motion.durationLayout : 0; easing.type: Easing.OutBack }
                    }
                    Repeater {
                        model: [look.red, look.yellow, look.blue, look.palette.text]
                        // One quadrant of a full disc, clipped.
                        Item {
                            required property color modelData
                            required property int index
                            x: index === 1 || index === 2 ? wheel.r : 0
                            y: index >= 2 ? wheel.r : 0
                            width: wheel.r
                            height: wheel.r
                            clip: true
                            Rectangle {
                                x: -parent.x
                                y: -parent.y
                                width: wheel.d
                                height: wheel.d
                                radius: wheel.r
                                color: parent.modelData
                            }
                        }
                    }
                    // A quarter turn, a rest; with motion reduced the turns jump.
                    rotation: wheel.turns * 90
                    Behavior on rotation {
                        NumberAnimation { duration: wheel.host ? wheel.host.theme.motion.duration : 0; easing.type: Easing.OutBack }
                    }
                }
                Timer {
                    interval: (wheel.host ? wheel.host.theme.motion.duration : 0) + 220
                    repeat: true
                    running: !!wheel.host && wheel.host.running && wheel.host.visible
                    onTriggered: wheel.turns++
                }
            }
        }
    }
    focusRing: PartStyle {
        radius: 0
        rest { fill: "transparent"; border: look.palette.driven; borderWidth: look.metrics.focusWidth }
        invalid.border: look.palette.error
    }
    rule: PartStyle {
        rest.fill: look.alpha(look.palette.text, 0.25)
        pressed.fill: look.red
    }
    section: PartStyle {
        radius: 0
        rest.fill: "transparent"
        hovered.fill: look.alpha(look.mark, 0.35)
        focused.fill: look.alpha(look.mark, 0.35)
    }
}
