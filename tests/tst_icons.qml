pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quilt.Controls
import Quilt.Themes.Quilt
import "../Quilt/Style/Icons.js" as Icons

// A theme's own icons (Typography.icons): path data, or SVG markup with
// strokes and fills, on the theme's grid (Typography.iconGrid). Quilt turns
// each glyph into one stroke path and one fill path the first time it is
// drawn and keeps them; markup it can't draw in one colour is refused with
// a warning naming the glyph.
//
// HOW THIS FILE WORKS (Qt Quick Test; see CONTRIBUTING.md)
//   - The root item is the test's window content.
//   - Each `Component { id: ... }` is a template for the thing under test;
//     every test creates a fresh one with createTemporaryObject().
//   - grabImage() renders an item and reads its pixels: what was drawn.
Item {
    id: root
    width: 400
    height: 300

    // Quilt has no theme of its own; these tests start under the Quilt theme.
    QuiltSpec { id: quilt }
    Component.onCompleted: Theme.spec = quilt

    // A theme whose glyphs are drawn on 24 units, in markup.
    ThemeSpec {
        id: inked
        name: "Inked"
        light: Colors { surface: "#ffffff"; text: "#000000"; textSecondary: "#333333"; accent: "#0055ff"; danger: "#ff0000"; dangerInk: "#ffffff" }
        dark: Colors { dark: true; surface: "#000000"; text: "#ffffff"; textSecondary: "#cccccc"; accent: "#66aaff"; danger: "#ff0000"; dangerInk: "#ffffff" }
        type {
            iconGrid: 24
            iconStrokeWidth: 0.85
            icons: ({
                // A ring, stroked, around a dot, filled.
                "disc": '<circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="2" fill="currentColor" stroke="none"/>',
                // Quilt's own close, redrawn.
                "close": '<path d="M6 6l12 12M18 6 6 18"/>',
                "tile": '<rect x="4" y="6" width="16" height="12"/>',
                "rounded": '<rect x="4" y="6" width="16" height="12" rx="3"/>',
                "egg": '<ellipse cx="12" cy="12" rx="6" ry="9"/>',
                "stroke": '<line x1="2" y1="3" x2="20" y2="21"/>',
                "zigzag": '<polyline points="2,2 6,10 10,2"/>',
                "wedge": "<polygon points='2 2, 10 2, 6 8' fill='currentColor'/>",
                // A relative move after another shape: from the origin, not where the circle ended.
                "pin": '<circle cx="4" cy="4" r="1"/><path d="m16 3 5 5-4 1Z"/>',
                // Path data still works, on the theme's grid.
                "slash": "M 2 22 L 22 2",
                // Refused: each takes a colour, a transform or a shape of its own.
                "red": '<path d="M2 2H10" stroke="#ff0000"/>',
                "turned": '<path d="M2 2H10" transform="rotate(45)"/>',
                "grouped": '<g><path d="M2 2H10"/></g>',
                "check": '<path d="M2 12 9 19 22 5" fill="red"/>'
            })
        }
        look: Component { QuiltLook { } }
    }

    Component { id: icon; Icon { theme: Theme.instance } }
    // A theme with one glyph of its own, for the test that makes thousands.
    Component {
        id: passing
        ThemeSpec {
            id: spec
            property string path
            type { icons: ({ mine: spec.path }) }
        }
    }
    Component {
        id: windowComponent
        ApplicationWindow {
            width: 400
            height: 200
            frameless: true
            property alias bar: bar
            menuBar: TitleBar { id: bar }
        }
    }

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
    // The icon's Shape, and its paths: stroked, then (for glyphs with
    // filled shapes) filled.
    function shapeOf(i) { return i.children[0]; }
    function strokePathOf(i) { return shapeOf(i).data[0]; }

    TestCase {
        name: "Icons"
        when: windowShown

        function init() {
            Theme.spec = inked;
            Theme.dark = false;
        }
        function cleanup() {
            Theme.spec = quilt;
            Theme.dark = true;
        }

        // What it draws: the ring stroked, the dot filled, nothing between.
        function test_markup_draws_strokes_and_fills() {
            const i = createTemporaryObject(icon, root, { name: "disc", size: 48, color: "#ff0000" });
            verify(i._glyph.stroke !== "");
            verify(i._glyph.fill !== "");
            const image = grabImage(i);
            compare(image.pixel(24, 24), Qt.color("#ff0000"));             // the dot, filled
            compare(image.pixel(40, 24), Qt.color("#ff0000"));             // the ring, at radius 8 units: 16 px
            verify(!Qt.colorEqual(image.pixel(32, 24), "#ff0000"));       // between them: nothing
            verify(!Qt.colorEqual(image.pixel(4, 4), "#ff0000"));         // outside: nothing
        }

        // Most glyphs are only stroked; an Icon adds a path for filled shapes
        // when it first draws a glyph with any, and keeps it.
        function test_the_fill_path_comes_with_the_first_filled_glyph() {
            const i = createTemporaryObject(icon, root, { name: "tile", size: 48, color: "#ff0000" });
            compare(root.shapeOf(i).data.length, 1);
            verify(!Qt.colorEqual(grabImage(i).pixel(24, 24), "#ff0000"));  // inside the rectangle: nothing
            i.name = "disc";
            compare(root.shapeOf(i).data.length, 2);
            compare(grabImage(i).pixel(24, 24), Qt.color("#ff0000"));       // the dot, filled
            i.color = "#0000ff";
            compare(grabImage(i).pixel(24, 24), Qt.color("#0000ff"));       // in the icon's colour
            i.name = "tile";
            compare(root.shapeOf(i).data.length, 2);
            verify(!Qt.colorEqual(grabImage(i).pixel(24, 24), "#0000ff"));  // the dot gone
        }

        function test_a_24_unit_glyph_at_several_sizes() {
            for (const size of [12, 18, 24, 48]) {
                const i = createTemporaryObject(icon, root, { name: "disc", size: size, color: "#ff0000" });
                compare(i.implicitWidth, size);
                compare(root.shapeOf(i).width, 24);                        // drawn on its grid…
                compare(root.shapeOf(i).scale, size / 24);                 // …scaled to the size
                compare(root.strokePathOf(i).strokeWidth, 0.85 * 2);       // the stroke in 12-grid units, doubled
                const dot = grabImage(i).pixel(size / 2, size / 2);         // at 12 px the dot is 1 px across: antialiased
                verify(dot.r > 0.95 && dot.g < 0.5, "size " + size + ": " + dot);
            }
        }

        function test_quilts_own_glyphs_stay_on_their_grid() {
            const i = createTemporaryObject(icon, root, { name: "minus", size: 24 });
            compare(i._glyph.grid, 12);                                     // a theme on 24 that doesn't redraw it
            compare(root.shapeOf(i).scale, 2);
            compare(root.strokePathOf(i).strokeWidth, 0.85);
            const own = createTemporaryObject(icon, root, { path: "M 2 6 H 10" });
            compare(own._glyph.grid, 12);                                   // an Icon's own path: 12 units
            compare(own._glyph.stroke, "M 2 6 H 10");
        }

        function test_each_shape_becomes_one_path() {
            const glyph = name => createTemporaryObject(icon, root, { name: name })._glyph;
            compare(glyph("tile").stroke, "M 4 6 H 20 V 18 H 4 Z");
            compare(glyph("stroke").stroke, "M 2 3 L 20 21");
            compare(glyph("zigzag").stroke, "M 2 2 L 6 10 L 10 2");
            compare(glyph("wedge").stroke, "M 2 2 L 10 2 L 6 8 Z");
            compare(glyph("wedge").fill, glyph("wedge").stroke);           // filled and stroked
            compare(glyph("slash").stroke, "M 2 22 L 22 2");               // path data as it is
            compare(glyph("slash").grid, 24);
            compare(glyph("disc").fill, "M 14 12 A 2 2 0 0 1 12 14 A 2 2 0 0 1 10 12 A 2 2 0 0 1 12 10 A 2 2 0 0 1 14 12 Z");
            verify(glyph("pin").stroke.indexOf("M 0 0 m16 3") > 0);         // the relative move, from the origin
        }

        // The drawing covers what the shapes say, and no more.
        function test_curved_shapes_have_the_right_extent() {
            const within = (name, x, y, w, h) => {
                const i = createTemporaryObject(icon, root, { name: name });
                const r = root.shapeOf(i).boundingRect;
                const slack = root.strokePathOf(i).strokeWidth / 2 + 0.05;
                verify(Math.abs(r.x - x) <= slack && Math.abs(r.y - y) <= slack, name + " at " + r.x + ", " + r.y);
                verify(Math.abs(r.width - w) <= 2 * slack && Math.abs(r.height - h) <= 2 * slack, name + " " + r.width + " x " + r.height);
            };
            within("rounded", 4, 6, 16, 12);
            within("egg", 6, 3, 12, 18);
            within("disc", 4, 4, 16, 16);
            within("pin", 3, 3, 18, 6);                                     // the circle and the path from 16, 3
        }

        // Every Icon that draws a glyph shares one conversion of it.
        function test_a_glyph_is_converted_once() {
            const a = createTemporaryObject(icon, root, { name: "disc" });
            const b = createTemporaryObject(icon, root, { name: "disc", size: 40 });
            verify(a._glyph === b._glyph);
            Theme.dark = true;                                              // another instance, the same glyph
            const c = createTemporaryObject(icon, root, { name: "disc" });
            verify(a._glyph === c._glyph);
        }

        function test_a_theme_redraws_a_built_in_glyph_in_the_title_bar() {
            const win = createTemporaryObject(windowComponent, root);
            win.show();
            const close = root.find(win.bar, i => i instanceof Icon && i.name === "close");
            verify(close);
            compare(close._glyph.grid, 24);
            compare(close._glyph.stroke, "M6 6l12 12M18 6 6 18");
            Theme.spec = quilt;                                             // Quilt's again
            compare(close._glyph.grid, 12);
        }

        function test_markup_it_cant_draw_in_one_colour_is_refused() {
            const refused = (name, why) => {
                ignoreWarning('Quilt: the icon "' + name + '" can\'t be drawn: ' + why);
                return createTemporaryObject(icon, root, { name: name });
            };
            compare(refused("red", 'stroke="#ff0000": a glyph takes its icon\'s colour (currentColor or none)')._glyph.stroke, "");
            compare(refused("turned", "<path> can't have transform")._glyph.stroke, "");
            compare(refused("grouped", "<g> isn't a shape Quilt draws (path, circle, ellipse, rect, line, polyline, polygon)")._glyph.stroke, "");
            // A refused redrawing of one of Quilt's glyphs: Quilt's is drawn.
            const check = refused("check", 'fill="red": a glyph takes its icon\'s colour (currentColor or none)');
            compare(check._glyph.grid, 12);
            verify(check._glyph.stroke !== "");
        }

        // What is kept for a theme must not be freed while the theme is there, nor
        // looked at once it has gone. (In a WeakMap Qt did both, and crashed.)
        function test_themes_come_and_go_while_garbage_is_collected() {
            const drawing = n => "M 0 0 H " + n % 500;
            let kept = [], junk = [];
            for (let n = 0; n < 30000; n++) {
                const theme = passing.createObject(root, { path: drawing(n) });
                Icons.glyph("mine", theme.type);
                kept.push(theme);
                for (let k = 0; k < 40; k++)
                    junk.push({ k: k, list: [k, String(k) + n] });
                if (n % 20 === 0)
                    wait(0);
                if (kept.length === 500) {
                    const wrong = kept.filter((theme, k) => Icons.glyph("mine", theme.type).stroke !== drawing(k));
                    compare(wrong.length, 0);
                    kept.forEach(theme => theme.destroy());
                    kept = [];
                    junk = [];
                }
            }
        }

        // Icons keep what they made from the theme's icons until those, or
        // the grid, change; then they redraw at once.
        function test_editing_the_themes_icons_redraws_them() {
            const i = createTemporaryObject(icon, root, { name: "tile", size: 48 });
            const icons = inked.type.icons;
            const before = i._glyph;
            Theme.dark = true;                                              // the same type: nothing to redo
            verify(i._glyph === before);
            inked.type.icons = Object.assign({}, icons, { tile: "M 1 1 L 5 5", fresh: "M 0 0 H 4" });
            compare(i._glyph.stroke, "M 1 1 L 5 5");
            verify(i.names.indexOf("fresh") >= 0);
            inked.type.iconGrid = 16;
            compare(i._glyph.grid, 16);
            compare(root.shapeOf(i).scale, 3);
            inked.type.iconGrid = 24;
            inked.type.icons = icons;
            verify(i._glyph === before);                                    // converted once: the same again
            compare(i.names.indexOf("fresh"), -1);
        }

        function test_names_include_the_themes_own() {
            const i = createTemporaryObject(icon, root);
            verify(i.names.indexOf("disc") >= 0);
            verify(i.names.indexOf("chevron-down") >= 0);                   // Quilt's, still
            compare(i.names.filter(n => n === "close").length, 1);          // once, though redrawn
            Theme.spec = quilt;
            compare(i.names.indexOf("disc"), -1);
        }

        // Quilt's dotted glyphs keep their heavier stroke; markup says itself
        // what is filled.
        function test_dots_are_heavier_only_in_quilts_glyphs() {
            compare(createTemporaryObject(icon, root, { name: "disc" })._glyph.dots, false);
            Theme.spec = quilt;
            const more = createTemporaryObject(icon, root, { name: "more" });
            compare(root.strokePathOf(more).strokeWidth, Theme.type.iconStrokeWidth + 0.4);
        }
    }
}
