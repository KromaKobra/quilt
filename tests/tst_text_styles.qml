pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quilt.Controls
import Quilt.Themes
import Quilt.Themes.Quilt

// Named text styles: a Look's TextStyles, which a Label shows by name, the
// way a paragraph style works in a word processor. Every Look has the
// standard ones (body, secondary, caption, title), made from its theme's
// type and palette; a theme may redefine them and add its own.
//
// HOW THIS FILE WORKS (Qt Quick Test; see CONTRIBUTING.md)
//   - The root item is the test's window content.
//   - Each `Component { id: ... }` is a template for the thing under test;
//     every test creates a fresh one with createTemporaryObject().
Item {
    id: root
    width: 400
    height: 300

    // Quilt has no theme of its own; these tests start under the Quilt theme.
    QuiltSpec { id: quilt }
    Component.onCompleted: Theme.spec = quilt

    // A theme with text styles of its own: a heading, a redefined title that
    // only changes its colour, and two styles of one name.
    ThemeSpec {
        id: styled
        name: "Styled text"
        light: Colors { surface: "#ffffff"; text: "#111111"; textSecondary: "#444444"; textTertiary: "#777777"; accent: "#0055ff" }
        dark: Colors { dark: true; surface: "#000000"; text: "#eeeeee"; textSecondary: "#aaaaaa"; textTertiary: "#888888"; accent: "#66aaff" }
        type {
            fontFamily: "Serif"
            fontFamilyTitle: "Monospace"
            fontSize: 13
            fontSizeSmall: 11
            fontSizeTitle: 10
            fontWeight: Font.Normal
            fontWeightStrong: Font.Bold
            titleCapitalization: Font.AllUppercase
            titleLetterSpacing: 1.5
        }
        look: Component {
            Look {
                id: look
                TextStyle { name: "heading"; size: 19; weight: Font.DemiBold; italic: true; letterSpacing: 0.5 }
                TextStyle { name: "title"; color: look.palette.accent }
                TextStyle { name: "twice"; size: 30 }
                TextStyle { name: "twice"; size: 40 }
            }
        }
    }

    Component { id: label; Label { text: "Some text" } }

    function textStyleNamed(look, name) {
        for (const o of look.data)
            if (o instanceof TextStyle && o.name === name)
                return o;
        return null;
    }

    TestCase {
        name: "TextStyles"
        when: windowShown

        function cleanup() {
            Theme.spec = quilt;
            Theme.dark = true;
        }

        function test_a_style_sets_the_labels_font_and_colour() {
            Theme.spec = styled;
            const l = createTemporaryObject(label, root, { textStyle: "heading" });
            compare(l.font.pixelSize, 19);
            compare(l.font.weight, Font.DemiBold);
            compare(l.font.italic, true);
            compare(l.font.letterSpacing, 0.5);
            compare(l.font.family, "Serif");                   // unset: body text's
            compare(l.color, Theme.palette.text);
            Theme.dark = false;
            compare(l.color, Qt.color("#111111"));              // the mode's colours
        }

        function test_an_unknown_name_leaves_the_label_as_it_was() {
            const plain = createTemporaryObject(label, root);
            const l = createTemporaryObject(label, root, { textStyle: "noSuchStyle" });
            for (const p of ["family", "pixelSize", "weight", "italic", "letterSpacing", "capitalization"])
                compare(l.font[p], plain.font[p], p);
            compare(l.font.family, Theme.type.fontFamily);
            compare(l.font.pixelSize, Theme.type.fontSize);
            compare(l.color, Theme.palette.text);
            l.dim = true;
            compare(l.color, Theme.palette.textSecondary);
        }

        // Each bundled theme, each mode: the standard styles come from its
        // type and palette, so text that uses them looks right under any theme.
        function test_the_standard_styles_under_each_bundled_theme() {
            for (const spec of Catalog.themes) {
                Theme.spec = spec;
                for (const dark of [true, false]) {
                    Theme.dark = dark;
                    const t = Theme.type, p = Theme.palette;
                    const tag = spec.name + (dark ? " dark " : " light ");
                    const body = createTemporaryObject(label, root, { textStyle: "body" });
                    compare(body.font.family, t.fontFamily, tag + "body");
                    compare(body.font.pixelSize, t.fontSize, tag + "body");
                    compare(body.font.weight, t.fontWeight, tag + "body");
                    compare(body.color, p.text, tag + "body");
                    const secondary = createTemporaryObject(label, root, { textStyle: "secondary" });
                    compare(secondary.font.pixelSize, t.fontSize, tag + "secondary");
                    compare(secondary.color, p.textSecondary, tag + "secondary");
                    const caption = createTemporaryObject(label, root, { textStyle: "caption" });
                    compare(caption.font.pixelSize, t.fontSizeSmall, tag + "caption");
                    compare(caption.color, p.textSecondary, tag + "caption");
                    const title = createTemporaryObject(label, root, { textStyle: "title" });
                    compare(title.font.family, t.fontFamilyTitle, tag + "title");
                    compare(title.font.pixelSize, t.fontSizeTitle, tag + "title");
                    compare(title.font.weight, t.fontWeightStrong, tag + "title");
                    compare(title.font.capitalization, t.titleCapitalization, tag + "title");
                    fuzzyCompare(title.font.letterSpacing, t.titleLetterSpacing, 0.02, tag + "title");   // QFont keeps 1/64 px
                    compare(title.color, p.text, tag + "title");
                }
            }
        }

        // A theme redefines a standard style by naming only what differs.
        function test_a_redefined_standard_style_keeps_the_rest() {
            Theme.spec = styled;
            const l = createTemporaryObject(label, root, { textStyle: "title" });
            compare(l.color, Theme.palette.accent);             // its own
            compare(l.font.family, "Monospace");                // the standard title's
            compare(l.font.pixelSize, 10);
            compare(l.font.weight, Font.Bold);
            compare(l.font.capitalization, Font.AllUppercase);
            compare(l.font.letterSpacing, 1.5);
            const caption = createTemporaryObject(label, root, { textStyle: "caption" });
            compare(caption.font.pixelSize, 11);                // not redefined: standard
        }

        function test_two_of_one_name_the_first_wins() {
            Theme.spec = styled;
            const l = createTemporaryObject(label, root, { textStyle: "twice" });
            compare(l.font.pixelSize, 30);
            compare(Theme.look.textStyles["twice"].size, 30);
        }

        function test_a_disabled_label_is_tertiary_whatever_its_style() {
            Theme.spec = styled;
            const l = createTemporaryObject(label, root, { textStyle: "title", enabled: false });
            compare(l.color, Theme.palette.textTertiary);
            l.enabled = true;
            compare(l.color, Theme.palette.accent);
        }

        // Change the style and every label that uses the name changes with it.
        function test_a_live_edit_restyles_the_labels() {
            Theme.spec = styled;
            const a = createTemporaryObject(label, root, { textStyle: "heading" });
            const b = createTemporaryObject(label, root, { textStyle: "heading" });
            const heading = root.textStyleNamed(Theme.look, "heading");
            heading.size = 22;
            heading.color = "#ff0000";
            compare(a.font.pixelSize, 22);
            compare(b.font.pixelSize, 22);
            compare(b.color, Qt.color("#ff0000"));
            heading.color = undefined;                          // reset: body text's colour again
            compare(b.color, Theme.palette.text);

            heading.name = "subheading";                        // renamed: the labels lose it…
            compare(a.font.pixelSize, Theme.type.fontSize);
            a.textStyle = "subheading";                         // …and a label asking for the new name finds it
            compare(a.font.pixelSize, 22);
            heading.name = "heading";
            compare(b.font.pixelSize, 22);
            heading.size = 19;
        }

        // The standard styles follow the theme's type when it is edited.
        function test_the_standard_styles_follow_the_type() {
            Theme.spec = styled;
            const l = createTemporaryObject(label, root, { textStyle: "caption" });
            compare(l.font.pixelSize, 11);
            styled.type.fontSizeSmall = 12;
            compare(l.font.pixelSize, 12);
            styled.type.fontSizeSmall = 11;
        }

        function test_a_theme_switch_restyles_or_falls_back() {
            Theme.spec = styled;
            const l = createTemporaryObject(label, root, { textStyle: "heading" });
            compare(l.font.pixelSize, 19);
            Theme.spec = quilt;                                 // no heading here
            compare(l.font.pixelSize, Theme.type.fontSize);
            compare(l.font.weight, Font.Normal);
            Theme.spec = styled;
            compare(l.font.pixelSize, 19);
        }

        function test_every_look_has_the_standard_styles() {
            for (const name of ["body", "secondary", "caption", "title"])
                verify(Theme.look.textStyles[name] instanceof TextStyle, name);
            compare(Theme.look.textStyles.heading, undefined);
            Theme.spec = styled;
            verify(Theme.look.textStyles.heading instanceof TextStyle);
            compare(Theme.look.textStyles.title.color, Theme.palette.accent);   // the theme's own title
        }

        // A spec without a look draws nothing, but its text still has the
        // standard styles, in its type.
        function test_a_spec_without_a_look_still_has_the_standard_styles() {
            const s = createTemporaryQmlObject('import QtQuick; import Quilt.Style; ThemeSpec { name: "Bare"; dark: Colors { dark: true; text: "#abcdef" } type.fontSizeSmall: 9 }', root);
            ignoreWarning('Quilt: theme "Bare" has no look, so nothing is drawn');
            Theme.spec = s;
            const l = createTemporaryObject(label, root, { textStyle: "caption" });
            compare(l.font.pixelSize, 9);
            const body = createTemporaryObject(label, root, { textStyle: "body" });
            compare(body.color, Qt.color("#abcdef"));
        }
    }
}
