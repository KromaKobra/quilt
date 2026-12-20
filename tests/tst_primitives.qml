pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quilt.Controls
import Quilt.Themes.Quilt

// What every control draws with: Box (a material, its shadows, its
// corners), Part (a kind of part in a state, styled by the theme's Look),
// focus rings and flashes made only when needed, painters, and an
// application's own kinds of part.
//
// HOW THIS FILE WORKS (Qt Quick Test; see CONTRIBUTING.md)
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

    // A theme with two kinds of part of an application's own: a play button
    // based on the theme's primary button, and a badge made from nothing.
    ThemeSpec {
        id: custom
        name: "Custom kinds"
        light: Colors { surface: "#ffffff"; control: "#eeeeee"; text: "#000000"; accent: "#0055ff"; accentInk: "#ffffff" }
        dark: Colors { dark: true; surface: "#000000"; control: "#222222"; text: "#ffffff"; accent: "#66aaff"; accentInk: "#000000" }
        look: Component {
            QuiltLook {
                id: customLook
                PartStyle {
                    name: "playButton"
                    base: customLook.primaryButton
                    radius: 999
                    rest.fill: "#ff8800"
                    hovered.fill: "#ffaa33"
                }
                PartStyle { name: "badge"; rest { fill: "#00aa55"; ink: "#ffffff" } }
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
    function namedStyle(look, name) {
        for (const o of look.data)
            if (o instanceof PartStyle && o.name === name)
                return o;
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

        // ---- An application's own kinds of part

        function test_a_named_part_draws_with_the_themes_style_of_that_name() {
            Theme.spec = custom;
            const play = createTemporaryObject(partComponent, root,
                                               { kind: Part.PrimaryButton, name: "playButton", width: 40, height: 40 });
            compare(play.fill, Qt.color("#ff8800"));
            compare(play.ink, Theme.palette.accentInk);         // from its base, the primary button
            compare(play.effectiveRadius, 20);                  // its own radius: a circle
            play.hovered = true;
            compare(play.fill, Qt.color("#ffaa33"));

            const badge = createTemporaryObject(partComponent, root, { kind: Part.Button, name: "badge" });
            compare(badge.fill, Qt.color("#00aa55"));
            compare(badge.ink, Qt.color("#ffffff"));
        }

        function test_a_theme_without_the_name_draws_the_part_as_its_kind() {
            const play = createTemporaryObject(partComponent, root, { kind: Part.PrimaryButton, name: "playButton" });
            compare(play.fill, Theme.palette.accent);           // the Quilt theme has no play button
            compare(play.ink, Theme.palette.accentInk);
            compare(play.implicitHeight, Theme.metrics.controlHeight);  // the kind's height either way

            Theme.spec = custom;
            compare(play.fill, Qt.color("#ff8800"));            // follows a change of theme
            Theme.spec = quilt;
            compare(play.fill, Theme.palette.accent);
        }

        function test_the_name_and_the_style_can_change_while_shown() {
            Theme.spec = custom;
            const part = createTemporaryObject(partComponent, root, { kind: Part.PrimaryButton });
            compare(part.fill, Theme.palette.accent);
            part.name = "badge";
            compare(part.fill, Qt.color("#00aa55"));
            part.name = "";
            compare(part.fill, Theme.palette.accent);

            // Renaming the style in the look restyles the parts that asked for it.
            part.name = "badge";
            const badge = root.namedStyle(Theme.look, "badge");
            verify(badge);
            badge.name = "tag";
            compare(part.fill, Theme.palette.accent);
            badge.name = "badge";
            compare(part.fill, Qt.color("#00aa55"));
            badge.rest.fill = "#123456";                        // and editing it restyles them too
            compare(part.fill, Qt.color("#123456"));
            badge.rest.fill = "#00aa55";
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
