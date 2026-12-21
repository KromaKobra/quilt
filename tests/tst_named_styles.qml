pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quilt.Controls
import Quilt.Themes.Quilt

// A stock control can wear a style of the theme's own: its `styleName` is
// passed to its face Part's `name`. Where the theme's Look has a PartStyle
// of that name the control draws with it, and buttons, menu rows and
// tooltips take its ink for their text and glyphs; where it hasn't, the
// control draws exactly as it would without the name.
//
// HOW THIS FILE WORKS (Qt Quick Test; see CONTRIBUTING.md)
//   - The root item is the test's window content.
//   - Each `Component { id: ... }` is a template for the thing under test;
//     every test creates a fresh one with createTemporaryObject().
Item {
    id: root
    width: 480
    height: 360

    // Quilt has no theme of its own; these tests start under the Quilt theme,
    // which has none of the styles below.
    QuiltSpec { id: quilt }
    Component.onCompleted: Theme.spec = quilt

    // The Quilt theme's look, plus a style of its own for each control.
    ThemeSpec {
        id: custom
        name: "Named styles"
        light: Colors { surface: "#ffffff"; control: "#eeeeee"; text: "#000000"; textSecondary: "#555555"; textTertiary: "#777777"; accent: "#0055ff"; accentInk: "#ffffff" }
        dark: Colors { dark: true; surface: "#000000"; control: "#222222"; text: "#ffffff"; textSecondary: "#aaaaaa"; textTertiary: "#888888"; accent: "#66aaff"; accentInk: "#000000" }
        look: Component {
            QuiltLook {
                id: look
                PartStyle {
                    name: "dangerButton"
                    base: look.button
                    rest { fill: "#5a1010"; ink: "#ff8080" }
                    hovered.fill: "#7a1818"
                }
                PartStyle { name: "transportButton"; rest { fill: "#102040"; ink: "#80c0ff" } }
                PartStyle { name: "underlined"; base: look.field; rest.fill: "#fffbe0" }
                PartStyle { name: "dangerMenuItem"; rest.ink: "#ff4040"; hovered { fill: "#ff4040"; ink: "#ffffff" } }
                PartStyle { name: "loudTip"; rest { fill: "#ffcc00"; ink: "#000000" } }
            }
        }
    }

    Component { id: button; Button { text: "Delete" } }
    Component { id: iconButton; IconButton { iconName: "play"; tip: "Play" } }
    Component { id: textField; TextField { width: 120; text: "abc" } }
    Component { id: textArea; TextArea { width: 160; text: "abc" } }
    Component { id: comboBox; ComboBox { width: 120; model: ["One", "Two"] } }
    Component { id: menuItem; MenuItem { text: "Remove" } }
    Component { id: toolTip; ToolTip { text: "Careful"; visible: true } }

    function find(item, predicate) {
        if (predicate(item))
            return item;
        for (let i = 0; i < item.children.length; ++i) {
            const found = find(item.children[i], predicate);
            if (found)
                return found;
        }
        return null;
    }
    function textOf(control) { return find(control.contentItem, i => i instanceof Text && i.visible); }
    function iconOf(control) { return find(control.contentItem, i => i instanceof Icon); }

    TestCase {
        name: "NamedStyles"
        when: windowShown

        function cleanup() {
            Theme.spec = quilt;
            Theme.dark = true;
        }

        function test_a_button_draws_with_its_named_style() {
            Theme.spec = custom;
            const b = createTemporaryObject(button, root, { styleName: "dangerButton" });
            const face = b.background as Part;
            verify(face.named);
            compare(face.fill, Qt.color("#5a1010"));
            compare(root.textOf(b).color, Qt.color("#ff8080"));     // the label takes its ink
            compare(b.height, Theme.metrics.controlHeight);         // still a button's size
            mouseMove(b);
            tryCompare(face, "fill", Qt.color("#7a1818"));
        }

        function test_without_the_style_a_button_draws_as_usual() {
            const b = createTemporaryObject(button, root, { styleName: "dangerButton" });
            const plain = createTemporaryObject(button, root, { y: 40 });
            const face = b.background as Part;
            verify(!face.named);
            compare(face.style, Theme.look.button);
            compare(face.fill, (plain.background as Part).fill);
            compare(root.textOf(b).color, root.textOf(plain).color);

            Theme.spec = custom;                                    // follows a change of theme
            verify(face.named);
            compare(face.fill, Qt.color("#5a1010"));
            Theme.spec = quilt;
            verify(!face.named);
            compare(face.style, Theme.look.button);
        }

        function test_a_primary_button_falls_back_to_the_primary_style() {
            const b = createTemporaryObject(button, root, { styleName: "dangerButton", primary: true });
            compare((b.background as Part).style, Theme.look.primaryButton);
        }

        function test_an_icon_buttons_glyph_takes_the_styles_ink() {
            Theme.spec = custom;
            const b = createTemporaryObject(iconButton, root, { styleName: "transportButton" });
            compare((b.background as Part).fill, Qt.color("#102040"));
            compare(root.iconOf(b).color, Qt.color("#80c0ff"));
            b.styleName = "";                                       // its usual colours again
            compare(root.iconOf(b).color, b.color);
        }

        function test_an_icon_button_without_the_style_keeps_its_colours() {
            const b = createTemporaryObject(iconButton, root, { styleName: "transportButton" });
            compare((b.background as Part).style, Theme.look.toolButton);
            compare(root.iconOf(b).color, b.color);
        }

        function test_fields_wear_a_named_frame() {
            Theme.spec = custom;
            for (const c of [textField, textArea, comboBox]) {
                const f = createTemporaryObject(c, root, { styleName: "underlined" });
                const frame = f.background as Part;
                verify(frame.named, String(f));
                compare(frame.fill, Qt.color("#fffbe0"), String(f));
                f.styleName = "missing";                            // a name the theme lacks: a field
                compare(frame.style, Theme.look.field, String(f));
            }
        }

        function test_a_menu_row_takes_the_styles_ink() {
            Theme.spec = custom;
            const row = createTemporaryObject(menuItem, root, { styleName: "dangerMenuItem", width: 160 });
            const text = root.textOf(row);
            compare(text.color, Qt.color("#ff4040"));
            row.highlighted = true;
            compare((row.background as Part).fill, Qt.color("#ff4040"));
            compare(text.color, Qt.color("#ffffff"));
            row.enabled = false;                                    // disabled: tertiary, as any row
            compare(text.color, Theme.palette.textTertiary);
        }

        function test_a_menu_row_without_the_style_draws_as_usual() {
            const row = createTemporaryObject(menuItem, root, { styleName: "dangerMenuItem", width: 160 });
            compare(root.textOf(row).color, Theme.palette.text);
            compare((row.background as Part).style, Theme.look.item);
        }

        function test_a_tooltip_takes_the_styles_ink() {
            Theme.spec = custom;
            const tip = createTemporaryObject(toolTip, root, { styleName: "loudTip" });
            compare((tip.background as Part).fill, Qt.color("#ffcc00"));
            compare((tip.contentItem as Text).color, Qt.color("#000000"));
            tip.styleName = "";
            compare((tip.background as Part).style, Theme.look.toolTip);
            compare((tip.contentItem as Text).color, Theme.palette.text);
        }
    }
}
