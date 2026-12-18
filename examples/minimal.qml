// The smallest useful Quilt app: four docked panels, one of them an
// inspector that edits a shape. Run from the repository root:
//
//     qml6 -I build/quilt/qml examples/minimal.qml   (after building Quilt: see gallery.qml)
//
// Drag tabs to rearrange, drag a tab outside the window to pop it out,
// drag split gaps to resize, double-click a tab to maximize it. In the
// inspector, drag a number sideways, or click it and type.
//
// See docs/getting-started.md for integration options.
import QtQuick
// `import Quilt` gives DockArea, DockPanel and Dock (docking).
import Quilt
// `import Quilt.Controls` gives the controls, the property grid and a
// themed ApplicationWindow (and brings Quilt.Style's Theme along).
import Quilt.Controls
// Quilt has no theme of its own: import the one the app uses (any module in
// themes/, or a ThemeSpec of your own) and set it as Theme.spec below.
import Quilt.Themes.Quilt

// The window. Everything inside it is its content.
ApplicationWindow {
    width: 1200
    height: 760
    // Never let the window get smaller than the docked panels can fit. These are
    // *bindings*: they stay up to date as panels move or change size.
    minimumWidth: dock.minimumWidth
    minimumHeight: dock.minimumHeight
    visible: true
    title: "Quilt — minimal"

    // The theme: made here, applied once the window is complete.
    QuiltSpec { id: quilt }
    Component.onCompleted: Theme.spec = quilt

    // The application's data. Quilt never keeps a copy of it.
    // A QtObject is a plain object with properties: a stand-in for a real app's
    // data model. Properties declared with `property <type> <name>: <value>`.
    QtObject {
        id: box
        property string name: "Box"
        property real size: 160
        property real angle: 15
        property color fill: "#4c8dff"
        property bool visible: true
    }

    // F6 hides single-panel strips. Group two panels first to try
    // switching tabs with Tab followed by the arrow keys.
    Shortcut {
        sequence: "F6"
        onActivated: dock.style.hideSingleTabs = !dock.style.hideSingleTabs
    }

    // The docking surface: fills the window and holds every panel.
    DockArea {
        id: dock
        anchors.fill: parent

        // A panel. `panelId` must be unique and stable (saved layouts use it);
        // `title` is the tab text. Whatever is declared inside is its content.
        DockPanel {
            panelId: "viewport"
            title: "Viewport"
            // The "viewport": a square drawn from the data. Each property is bound to
            // `box`, so editing box.size in the inspector resizes it immediately.
            Rectangle {
                anchors.centerIn: parent
                width: box.size
                height: box.size
                rotation: box.angle
                radius: 12
                color: box.fill
                visible: box.visible
            }
        }

        DockPanel {
            panelId: "outliner"
            title: "Outliner"
            // `area: Dock.Left` is a hint for the starting layout: dock on the left,
            // taking `areaSize` (20%) of the window.
            area: Dock.Left
            areaSize: 0.2
            // A scrolling list of 40 rows; each row shows a dim Label.
            ListView {
                anchors { fill: parent; margins: 8 }
                clip: true
                model: 40
                delegate: Label { required property int index; text: "Object " + index; dim: true; padding: 4 }
            }
        }

        DockPanel {
            panelId: "inspector"
            title: "Inspector"
            area: Dock.Right
            // Inspectors need some width; the panel can't be dragged narrower than 220 px.
            minimumWidth: 220
            // The property grid. Rows keep labels and values aligned.
            Inspector {
                anchors.fill: parent
                // The pattern used by every control: bind the value to your data, and write
                // it back in onEdited. `v => box.name = v` is an arrow function that
                // receives the edited value as v.
                PropertyRow { label: "Name"; TextField { text: box.name; onEdited: v => box.name = v } }
                // A collapsible section of rows.
                Section {
                    title: "Shape"
                    PropertyRow {
                        label: "Size"
                        // `defaultValue` turns on the "modified" dot (click it to reset). `from`
                        // and `to` make the field a slider with a fill. `wrap` makes an angle go
                        // round from 360 back to 0.
                        NumberField { value: box.size; defaultValue: 160; from: 10; to: 400; suffix: " px"; onEdited: v => box.size = v }
                    }
                    PropertyRow {
                        label: "Angle"
                        NumberField { value: box.angle; defaultValue: 0; from: 0; to: 360; wrap: true; suffix: "°"; onEdited: v => box.angle = v }
                    }
                    // `alpha: false`: no opacity part. Colours arrive as `c`.
                    PropertyRow { label: "Fill"; ColorField { value: box.fill; alpha: false; onEdited: c => box.fill = c } }
                    PropertyRow { label: "Visible"; CheckBox { checked: box.visible; onEdited: v => box.visible = v } }
                }
            }
        }

        // Docked along the bottom, spanning the full width (declared last).
        DockPanel {
            panelId: "timeline"
            title: "Timeline"
            area: Dock.Bottom
            Label { anchors.centerIn: parent; text: "Timeline"; dim: true }
        }
    }
}
