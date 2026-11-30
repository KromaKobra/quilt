pragma ComponentBehavior: Bound

// A bench for tuning a Material: drag the numbers and watch a raised card, a
// pressed-in well and a button that springs between the two. Copy the values
// into your theme's Look when they look right. Build Quilt, then:
//
//     qml6 -I build/quilt/qml examples/box-lab.qml
//
// docs/theming.md explains materials, elevation and the press spring.
import QtQuick
import Quilt.Controls
import Quilt.Themes.Quilt

ApplicationWindow {
    id: window
    width: 900
    height: 560
    visible: true
    title: "Box lab"
    // The controls draw in the Quilt theme.
    QuiltSpec { id: quilt }
    Component.onCompleted: Theme.spec = quilt
    // The lab's own surface, whatever the application's theme.
    background: Rectangle { color: lab.surface }

    // The material under test, and the colours it is made from.
    QtObject {
        id: lab
        property color surface: "#e6e9f0"
        property color highlight: "#f5ffffff"
        property color lowlight: "#99a3b1c6"
        property real offset: 6
        property real blur: 16
        property real insetOffset: 3
        property real insetBlur: 7
        property real elevation: 1
        property real springFrequency: 4.2
        property real springDamping: 0.45
    }
    Material {
        id: specimen
        fill: lab.surface
        raiseA { x: -lab.offset; y: -lab.offset; blur: lab.blur; color: lab.highlight }
        raiseB { x: lab.offset; y: lab.offset; blur: lab.blur; color: lab.lowlight }
        insetA { x: lab.insetOffset; y: lab.insetOffset; blur: lab.insetBlur; color: lab.lowlight }
        insetB { x: -lab.insetOffset; y: -lab.insetOffset; blur: lab.insetBlur; color: lab.highlight }
    }
    // A one-part theme, so the button below springs with the lab's values.
    ThemeSpec {
        id: spec
        name: "Lab"
        light: Colors { surface: lab.surface; text: "#2e3446"; accent: "#ff5f2e" }
        motion { springFrequency: lab.springFrequency; springDamping: lab.springDamping }
        look: Component {
            Look {
                button: PartStyle {
                    radius: 999
                    rest.material: specimen
                    pressed { elevation: -0.7; scale: 0.97 }
                }
            }
        }
    }

    Row {
        anchors { left: parent.left; top: parent.top; margins: 48 }
        spacing: 56

        // The specimens, on the lab's surface.
        Column {
            spacing: 48
            Box { width: 200; height: 140; radius: 28; material: specimen; elevation: lab.elevation }
            Box { width: 200; height: 60; radius: 30; material: specimen; elevation: -1 }
            Part {
                id: press
                width: 200
                height: 56
                kind: Part.Button
                ThemeScope.spec: spec
                ThemeScope.dark: false
                pressed: tap.pressed
                TapHandler { id: tap }
                Text { anchors.centerIn: parent; text: "Press me"; color: press.ink; scale: press.squish; font.pixelSize: 15 }
            }
        }

        // The controls, on a plain panel so they read under any material.
        Part {
            width: 380
            height: 460
            kind: Part.Panel
            Inspector {
                anchors { fill: parent; margins: 8 }
                Section {
                    title: "Raised pair"
                    PropertyRow { label: "Offset"; NumberField { value: lab.offset; from: 0; to: 24; onEdited: v => lab.offset = v } }
                    PropertyRow { label: "Blur"; NumberField { value: lab.blur; from: 0; to: 60; onEdited: v => lab.blur = v } }
                    PropertyRow { label: "Elevation"; NumberField { value: lab.elevation; from: -1; to: 1.5; step: 0.05; decimals: 2; onEdited: v => lab.elevation = v } }
                }
                Section {
                    title: "Inset pair"
                    PropertyRow { label: "Offset"; NumberField { value: lab.insetOffset; from: 0; to: 12; onEdited: v => lab.insetOffset = v } }
                    PropertyRow { label: "Blur"; NumberField { value: lab.insetBlur; from: 0; to: 30; onEdited: v => lab.insetBlur = v } }
                }
                Section {
                    title: "Colours"
                    PropertyRow { label: "Surface"; ColorField { value: lab.surface; onEdited: v => lab.surface = v } }
                    PropertyRow { label: "Highlight"; ColorField { value: lab.highlight; onEdited: v => lab.highlight = v } }
                    PropertyRow { label: "Lowlight"; ColorField { value: lab.lowlight; onEdited: v => lab.lowlight = v } }
                }
                Section {
                    title: "Spring"
                    PropertyRow { label: "Frequency"; NumberField { value: lab.springFrequency; from: 0; to: 12; step: 0.1; decimals: 1; suffix: " Hz"; onEdited: v => lab.springFrequency = v } }
                    PropertyRow { label: "Damping"; NumberField { value: lab.springDamping; from: 0.05; to: 1.5; step: 0.05; decimals: 2; onEdited: v => lab.springDamping = v } }
                }
            }
        }
    }
}
