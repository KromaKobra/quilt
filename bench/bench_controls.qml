pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quilt
import Quilt.Controls

// What it costs to build Quilt's interface: a 300-row inspector and a
// docking area with six tab groups. Run with ../run-bench.sh, and compare
// the numbers before and after a change to the controls or the theme.
//
// A Qt Quick Test file like those in tests/, but its functions are named
// benchmark_ instead of test_: the runner calls each one repeatedly and
// reports how long one call takes ("msecs per iteration").
Item {
    id: root
    width: 1200
    height: 900

    property Item _built: null       // the inspector the switching benchmarks restyle

    // A 300-row inspector: 100 number fields, 100 toggles, 50 dropdowns and
    // 50 colour fields, made with Repeaters.
    Component {
        id: inspector
        Inspector {
            anchors.fill: parent
            Section {
                title: "Numbers"
                Repeater {
                    model: 100
                    PropertyRow {
                        required property int index
                        label: "Number " + index
                        NumberField { value: index; from: 0; to: 500 }
                    }
                }
            }
            Section {
                title: "Toggles"
                Repeater {
                    model: 50
                    PropertyRow {
                        required property int index
                        label: "Check " + index
                        CheckBox { checked: index % 2 === 0 }
                    }
                }
                Repeater {
                    model: 50
                    PropertyRow {
                        required property int index
                        label: "Switch " + index
                        Switch { checked: index % 3 === 0 }
                    }
                }
            }
            Section {
                title: "Choices"
                Repeater {
                    model: 50
                    PropertyRow {
                        required property int index
                        label: "Choice " + index
                        ComboBox { model: ["Low", "Medium", "High"]; value: "Medium" }
                    }
                }
                Repeater {
                    model: 50
                    PropertyRow {
                        required property int index
                        label: "Colour " + index
                        ColorField { value: Qt.hsva(index / 50, 0.6, 0.9, 1) }
                    }
                }
            }
        }
    }

    // A docking area with six panels, each its own tab group.
    Component {
        id: dock
        DockArea {
            anchors.fill: parent
            style.animationDuration: 0
            DockPanel { panelId: "a"; title: "Alpha" }
            DockPanel { panelId: "b"; title: "Beta"; area: Dock.Left }
            DockPanel { panelId: "c"; title: "Gamma"; area: Dock.Right }
            DockPanel { panelId: "d"; title: "Delta"; area: Dock.Bottom }
            DockPanel { panelId: "e"; title: "Epsilon"; area: Dock.Top }
            DockPanel { panelId: "f"; title: "Zeta"; area: Dock.Right }
        }
    }

    TestCase {
        name: "Bench"
        when: windowShown

        // Compile every type once, so the benchmarks time creation alone.
        function initTestCase() {
            inspector.createObject(root).destroy();
            dock.createObject(root).destroy();
            // Soft too, when installed: its look and font load once, here.
            if (Theme.available.length > 1) {
                Theme.spec = Theme.available[1];
                inspector.createObject(root).destroy();
                Theme.dark = !Theme.dark;
                Theme.dark = !Theme.dark;
                Theme.spec = Theme.quilt;
            }
            wait(50);
        }

        function benchmark_inspector_300_rows() {
            const item = inspector.createObject(root);
            item.destroy();
        }

        function benchmark_dock_area_6_groups() {
            const item = dock.createObject(root);
            item.destroy();
        }

        // The same inspector under the bundled Soft theme (when it is
        // installed): every part with shadows, a spring and gradients.
        function benchmark_inspector_300_rows_soft() {
            if (Theme.available.length < 2)
                skip("Quilt.Themes isn't installed");
            Theme.spec = Theme.available[1];
            const item = inspector.createObject(root);
            item.destroy();
            Theme.spec = Theme.quilt;
        }

        // Switching the mode under a built 300-row inspector: what every
        // part pays to restyle (instances are cached, so this is the
        // restyling alone after the first round).
        function benchmark_switch_mode_300_rows() {
            if (!root._built)
                root._built = inspector.createObject(root);
            Theme.dark = !Theme.dark;
        }

        // Switching the theme under it: Quilt's own and Soft, in turn.
        function benchmark_switch_theme_300_rows() {
            if (Theme.available.length < 2)
                skip("Quilt.Themes isn't installed");
            if (!root._built)
                root._built = inspector.createObject(root);
            Theme.spec = Theme.spec === Theme.quilt ? Theme.available[1] : Theme.quilt;
        }

        function cleanupTestCase() {
            if (root._built)
                root._built.destroy();
            Theme.spec = Theme.quilt;
            Theme.dark = true;
        }
    }
}
