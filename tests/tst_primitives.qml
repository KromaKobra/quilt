pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quilt.Controls
import Quilt.Themes.Quilt

// What every control draws with: Box (a material, its shadows, its
// corners), Part (a kind of part in a state, styled by the theme's Look),
// focus rings and flashes made only when needed, and painters.
//
// HOW THIS FILE WORKS (Qt Quick Test; docs/testing.md has more)
//   - The root item is the test's window content.
//   - Each `Component { id: ... }` is a template for the thing under test;
//     every test creates a fresh one with createTemporaryObject().
Item {
    id: root
    width: 400
    height: 300

    // Quilt has no theme of its own; these tests run under the Quilt theme.
    QuiltSpec { id: quilt }
    Component.onCompleted: Theme.spec = quilt

    // A theme whose look paints every field and button.
    ThemeSpec {
        id: painted
        name: "Painted"
        light: Colors { surface: "#ffffff"; control: "#eeeeee"; text: "#000000"; accent: "#0055ff" }
        dark: Colors { dark: true; surface: "#000000"; control: "#222222"; text: "#ffffff"; accent: "#66aaff" }
        look: Component {
            QuiltLook {
                id: look
                field: PartStyle { rest.fill: look.palette.control; painter: swatch }
                button: PartStyle { rest.fill: look.palette.control; painter: swatch }
                Component {
                    id: swatch
                    Rectangle {
                        readonly property Part host: parent as Part
                        objectName: "painter"
                        color: host ? host.fill : "gray"
                    }
                }
            }
        }
    }

    Material {
        id: raised
        fill: "#e6e8ef"
        raiseA { x: -6; y: -6; blur: 16; color: "#e6ffffff" }
        raiseB { x: 6; y: 6; blur: 16; color: "#99a3b1c6" }
    }

    Component { id: boxComponent; Box { width: 80; height: 40 } }
    Component { id: partComponent; Part { width: 80; height: 24 } }
    Component { id: buttonComponent; Button { text: "Apply" } }
    Component { id: fieldComponent; TextField { width: 120; text: "abc" } }
    Component { id: numberComponent; NumberField { width: 120; value: 5; from: 0; to: 10 } }

    function childNamed(host, name) {
        for (const c of host.children)
            if (c.objectName === name)
                return c;
        return null;
    }
    function ringOf(host) {
        for (const c of host.children)
            if (c instanceof Part && c.kind === Part.FocusRing)
                return c;
        return null;
    }

    TestCase {
        name: "Primitives"
        when: windowShown

        function cleanup() {
            Theme.spec = quilt;
            Theme.dark = true;
        }

        // ---- Box

        function test_box_radius_fits_and_corners_override() {
            const b = createTemporaryObject(boxComponent, root, { color: "red" });
            compare(b.effectiveRadius, 0);
            b.radius = 999;
            compare(b.effectiveRadius, 20);                 // half the short side: a pill
            b.radius = 6;
            b.topLeftRadius = 0;
            compare(b.effectiveRadius, 6);
            compare(b.topLeftRadius, 0);
        }

        function test_box_shadows_reach_out_and_follow_elevation() {
            const b = createTemporaryObject(boxComponent, root, { material: raised });
            verify(b.overflow > 20);                        // offset 6, blur 16: about 6 + 24
            const up = b.overflow;
            b.elevation = 0;
            compare(b.overflow, 0);                         // flat: no shadow
            b.elevation = 0.5;
            verify(b.overflow > 0 && b.overflow < up);
            b.material = null;
            compare(b.overflow, 0);
        }

        // ---- The Quilt theme's look, part by part (what Face used to draw)

        function test_quilts_parts_draw_what_the_controls_drew() {
            const p = Theme.palette;
            const f = createTemporaryObject(partComponent, root, { kind: Part.Field });
            compare(f.fill, p.control);
            f.hovered = true;
            compare(f.fill, p.controlHover);
            f.hovered = false;
            f.flat = true;
            compare(f.fill, Qt.color("transparent"));

            const b = createTemporaryObject(partComponent, root, { kind: Part.Button });
            compare(b.fill, p.control);
            b.pressed = true;
            compare(b.fill, p.controlFill);
            compare(b.ink, p.text);

            const primary = createTemporaryObject(partComponent, root, { kind: Part.PrimaryButton });
            compare(primary.fill, p.accent);
            compare(primary.ink, p.accentInk);

            const tool = createTemporaryObject(partComponent, root, { kind: Part.ToolButton });
            compare(tool.fill, Qt.color("transparent"));
            tool.hovered = true;
            compare(tool.fill, p.controlHover);
            tool.danger = true;
            compare(tool.fill, p.danger);
            compare(tool.ink, p.dangerInk);

            const item = createTemporaryObject(partComponent, root, { kind: Part.Item });
            item.hovered = true;
            compare(item.fill, p.controlFill);
            item.checked = true;
            compare(item.fill, p.accent);
            compare(item.ink, p.accentInk);

            const seg = createTemporaryObject(partComponent, root, { kind: Part.Segment, checked: true });
            compare(seg.fill, p.controlFill);
            compare(seg.effectiveRadius, Theme.metrics.innerRadius);

            const check = createTemporaryObject(partComponent, root, { kind: Part.CheckBox, width: 14, height: 14 });
            compare(check.fill, Qt.color("transparent"));
            check.checked = true;
            check.pressed = true;
            compare(check.fill, p.accent);                  // a ticked box ignores the press

            const disabled = createTemporaryObject(partComponent, root, { kind: Part.Button, enabled: false });
            compare(disabled.ink, p.textTertiary);
        }

        // ---- Rings, flashes, painters

        function test_rings_and_flash_are_made_when_needed() {
            const f = createTemporaryObject(fieldComponent, root);
            const frame = f.background as Part;
            compare(root.ringOf(frame), null);              // never focused: no ring
            f.forceActiveFocus();
            const ring = root.ringOf(frame);
            verify(ring);
            verify(ring.visible);
            f.focus = false;
            verify(!ring.visible);
            frame.flash();
            verify(frame.children.length > 1);              // the flash, made on first use
        }

        function test_an_invalid_field_rings_in_the_error_colour() {
            const n = createTemporaryObject(numberComponent, root);
            const frame = n.background as Part;
            frame.invalid = true;
            const ring = root.ringOf(frame);
            verify(ring && ring.visible);
            verify(ring.invalid);
        }

        function test_no_painters_in_the_quilt_look() {
            const b = createTemporaryObject(buttonComponent, root);
            compare(root.childNamed(b.background, "painter"), null);
            compare(Theme.look.field.painter, null);
        }

        function test_a_theme_paints_through_its_parts() {
            const b = createTemporaryObject(buttonComponent, root);
            const n = createTemporaryObject(numberComponent, root, { y: 40 });
            const size = Qt.size(b.implicitWidth, b.implicitHeight);
            const bg = b.background as Part;

            Theme.spec = painted;
            const p = root.childNamed(bg, "painter");
            verify(p);
            compare(p.host, bg);                    // the painter reaches its part…
            verify(!p.enabled);                     // …but never its input
            compare(p.width, bg.width);
            compare(p.height, bg.height);
            compare(p.color, bg.fill);
            compare(Qt.size(b.implicitWidth, b.implicitHeight), size);    // the button keeps its size
            verify(root.childNamed(n.background, "painter"));

            Theme.spec = quilt;
            tryVerify(() => root.childNamed(bg, "painter") === null);   // (destroyed a moment later)
        }

        function test_painter_follows_the_theme_mode() {
            const b = createTemporaryObject(buttonComponent, root);
            Theme.spec = painted;
            const p = root.childNamed(b.background, "painter");
            compare(p.color, Qt.color("#222222"));
            Theme.dark = false;
            const q = root.childNamed(b.background, "painter");
            compare(q.color, Qt.color("#eeeeee"));
        }
    }
}
