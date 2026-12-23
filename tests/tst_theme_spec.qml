import QtQuick
import QtQuick.Window
import QtTest
import QtQuick.Templates as T
import Quilt.Controls
import Quilt.Themes
import Quilt.Themes.Quilt

// The theme engine: Theme follows a ThemeSpec (switching, overrides, the
// mode a one-mode theme draws, borrowing another theme's feel), with no
// theme nothing is styled, instances are shared, ThemeScope themes part of
// the tree, and a PartStyle lays its states over each other in a fixed order.
//
// HOW THIS FILE WORKS (Qt Quick Test; see CONTRIBUTING.md)
//   - The root item is the test's window content.
//   - The `TestCase` runs every function whose name starts with test_, one
//     after another, once the window is shown (`when: windowShown`). Inside
//     them, compare(), verify() and tryCompare() check the results.
Item {
    id: root
    width: 300
    height: 200

    // The theme the tests start from, and return to.
    QuiltSpec { id: quilt }
    Component.onCompleted: Theme.spec = quilt

    // A two-mode theme with its own sizes and motion, drawn with the Quilt
    // theme's look.
    ThemeSpec {
        id: paper
        name: "Paper"
        light: Colors { surface: "#faf7f0"; canvas: "#f4efe6"; text: "#2b2620"; accent: "#c2410c" }
        dark: Colors { dark: true; surface: "#2a2622"; canvas: "#201c18"; text: "#efe9dd"; accent: "#ff7a45" }
        metrics { radius: 0; controlHeight: 30 }
        motion { duration: 300; hoverReveal: false }
        look: Component { QuiltLook { } }
    }
    // One whose colours the tests change while it is in use.
    ThemeSpec {
        id: live
        name: "Live"
        dark: Colors { dark: true; canvas: "#101010"; surface: "#202020"; text: "#ffffff"; textSecondary: "#aaaaaa"; accent: "#4c8dff" }
        look: Component { Look { button: PartStyle { rest.fill: "#336699"; pressed.fill: "#224466" } } }
    }
    // One mode each, with a look that styles nothing.
    ThemeSpec {
        id: night
        name: "Night"
        dark: Colors { dark: true; surface: "#000000"; text: "#ffffff" }
        look: Component { Look { } }
    }
    ThemeSpec {
        id: day
        name: "Day"
        light: Colors { surface: "#ffffff"; text: "#000000" }
        look: Component { Look { } }
    }
    // A theme with a look of its own, to test part styles.
    ThemeSpec {
        id: styled
        name: "Styled"
        light: Colors { surface: "#e6e8ef"; text: "#2f3445"; accent: "#ff5f2e"; accentInk: "#ffffff" }
        motion { springFrequency: 6; springDamping: 0.5 }
        look: Component {
            Look {
                id: look
                Material { id: raised; fill: look.palette.surface; raiseA { x: 4; y: 4; blur: 8; color: "#40000000" } }
                button: PartStyle {
                    radius: 999
                    rest { material: raised; ink: look.palette.text }
                    hovered.fill: "#eeeeee"
                    checked { fill: look.palette.accent; ink: look.palette.accentInk }
                    pressed { elevation: -0.6; scale: 0.9 }
                    checkedPressed.fill: "#ff0000"
                    disabled.opacity: 0.5
                }
                // Starts from the button: only what differs.
                segment: PartStyle { base: look.button; rest.fill: "#123456" }
            }
        }
    }

    Binding { id: brand; target: Theme; property: "overrides"; value: ({ accent: "#00aa55" }); when: false }

    Component { id: part; Part { width: 80; height: 24 } }

    SignalSpy { id: dropped; target: Theme; signalName: "invalidated" }

    // A subtree in the other mode, with a popup inside it.
    Item {
        id: scoped
        ThemeScope.dark: false
        Item {
            id: inner
            readonly property ThemeInstance theme: ThemeScope.instance
        }
        T.Popup { id: popup; readonly property ThemeInstance theme: ThemeScope.instance }
    }

    // Counts how often a binding that reads one role is worked out again. The
    // counts are in a plain object: a property would be read by the bindings too.
    QtObject {
        id: reads
        readonly property var count: ({ text: 0, accent: 0, selection: 0, part: 0 })
        readonly property color text: { ++count.text; return Theme.palette.text }
        readonly property color accent: { ++count.accent; return Theme.palette.accent }
        readonly property color selection: { ++count.selection; return Theme.palette.selection }
        function clear() {
            for (const name in count)
                count[name] = 0;
        }
    }
    // A part that draws nothing of its own takes the palette's text as its ink.
    Part { id: plain; name: "nothing"; kind: Part.Item; onLookChanged: ++reads.count.part }

    Part { id: resting; y: 100; width: 40; height: 20; kind: Part.Button }
    SignalSpy { id: frames; target: root.Window.window; signalName: "frameSwapped" }

    TestCase {
        name: "ThemeSpec"
        when: windowShown

        function cleanup() {
            brand.when = false;
            quilt.dark.scrim = undefined;
            live.dark.text = "#ffffff";
            live.dark.textSecondary = "#aaaaaa";
            live.dark.accent = "#4c8dff";
            live.dark.selection = undefined;
            Theme.feel = null;
            Theme.spec = quilt;
            Theme.reduceMotion = false;
            Theme.dark = true;
            Theme.overrides = ({});
        }

        function test_switching_specs() {
            const accent = String(Theme.palette.accent);
            Theme.spec = paper;
            compare(Theme.palette.accent, Qt.color("#ff7a45"));
            compare(Theme.metrics.radius, 0);
            compare(Theme.metrics.controlHeight, 30);
            Theme.dark = false;
            compare(Theme.palette.accent, Qt.color("#c2410c"));
            compare(Theme.palette.canvas, Qt.color("#f4efe6"));
            Theme.spec = quilt;
            compare(Theme.instance.dark, false);            // the chosen mode carries over
            Theme.dark = true;
            compare(String(Theme.palette.accent), accent);
            compare(Theme.metrics.radius, 8);
        }

        function test_a_spec_draws_with_its_look() {
            Theme.spec = paper;
            const b = createTemporaryObject(part, root, { kind: Part.Panel });
            compare(b.style, Theme.look.panel);
            verify(b.style !== null);
            compare(b.fill, paper.dark.surface);            // QuiltLook's panel, in Paper's colours
        }

        function test_a_spec_without_a_look_draws_nothing() {
            const s = createTemporaryQmlObject('import Quilt.Style; ThemeSpec { name: "Bare"; dark: Colors { dark: true; surface: "#123456" } }', root);
            ignoreWarning('Quilt: theme "Bare" has no look, so nothing is drawn');
            Theme.spec = s;
            compare(Theme.palette.surface, Qt.color("#123456"));    // its colours, but…
            const b = createTemporaryObject(part, root, { kind: Part.Panel });
            compare(b.style, null);                                 // …no part styles
            compare(b.fill, Qt.color("transparent"));
        }

        function test_instances_are_shared() {
            const a = Theme.instance;
            Theme.dark = false;
            verify(Theme.instance !== a);
            Theme.dark = true;
            compare(Theme.instance, a);                     // cached, not rebuilt
            compare(inner.theme.palette, quilt.light);      // no overrides: the spec's own palette
        }

        function test_overrides_survive_a_switch_and_yield() {
            brand.when = true;
            compare(Theme.palette.accent, Qt.color("#00aa55"));
            Theme.spec = paper;
            compare(Theme.palette.accent, Qt.color("#00aa55"));
            compare(Theme.palette.surface, paper.dark.surface);  // the rest is still Paper's
            brand.when = false;
            compare(Theme.palette.accent, Qt.color("#ff7a45"));  // back to the theme's
        }

        function test_derived_roles_follow_the_accent() {
            brand.when = true;
            const a = Qt.color("#00aa55");
            const p = Theme.palette;
            fuzzyCompare(p.selection.r, a.r, 0.01);
            fuzzyCompare(p.selection.g, a.g, 0.01);
            fuzzyCompare(p.selection.a, 0.18, 0.01);
            fuzzyCompare(p.textSelection.a, 0.38, 0.01);
            compare(p.focus, a);
            compare(p.accent2, a);
            compare(p.fillInk, p.text);
        }

        // ---- Changing one role of a theme in use
        //
        // An application can bind a role to a colour the user is dragging, so a
        // change may only reach what reads that role.

        function test_a_role_is_only_news_to_what_reads_it() {
            Theme.spec = live;
            reads.clear();
            live.dark.accent = "#00aa55";
            compare(Theme.palette.accent, Qt.color("#00aa55"));
            compare(reads.count.accent, 1);
            compare(reads.count.text, 0);
            compare(reads.count.part, 0);

            reads.clear();
            live.dark.text = "#cccccc";
            compare(reads.count.text, 1);
            compare(reads.count.accent, 0);
            compare(plain.ink, Qt.color("#cccccc"));
            compare(live.dark.fillInk, Qt.color("#cccccc"));
        }

        function test_a_derived_role_is_news_with_its_source_until_set() {
            Theme.spec = live;
            reads.clear();
            live.dark.accent = "#00aa55";
            compare(reads.count.selection, 1);
            compare(Qt.alpha(reads.selection, 1), Qt.color("#00aa55"));

            live.dark.selection = "#123456";
            reads.clear();
            live.dark.accent = "#aa5500";
            compare(reads.count.selection, 0);
            compare(reads.selection, Qt.color("#123456"));
            live.dark.selection = undefined;        // derived again
            compare(Qt.alpha(reads.selection, 1), Qt.color("#aa5500"));
        }

        function test_an_override_hides_its_role_and_passes_on_the_others() {
            Theme.spec = live;
            Theme.overrides = ({ accent: "#ff00ff" });
            reads.clear();
            live.dark.accent = "#00aa55";
            compare(Theme.palette.accent, Qt.color("#ff00ff"));
            compare(reads.count.accent, 0);
            compare(reads.count.selection, 0);
            live.dark.text = "#cccccc";
            compare(reads.text, Qt.color("#cccccc"));
            compare(reads.count.text, 1);
            compare(reads.count.accent, 0);
        }

        function test_a_text_style_follows_the_text_it_takes_its_colour_from() {
            Theme.spec = live;
            const body = Theme.look.textStyles.body, secondary = Theme.look.textStyles.secondary;
            live.dark.text = "#cccccc";
            live.dark.textSecondary = "#999999";
            compare(body.color, Qt.color("#cccccc"));
            compare(secondary.color, Qt.color("#999999"));
        }

        function test_a_part_that_looks_the_same_is_not_drawn_again() {
            Theme.spec = live;
            const style = Theme.look.button;
            tryCompare(resting, "fill", Qt.color("#336699"));
            wait(100);                              // what the switch has to draw
            frames.clear();
            style.pressed.fill = "#ff0000";         // it is not pressed
            wait(100);
            compare(frames.count, 0);
            style.rest.fill = "#993366";
            tryVerify(() => frames.count > 0);
            const shown = grabImage(resting);
            compare(shown.pixel(20, 10), Qt.color("#993366"));
            style.rest.fill = "#336699";
        }

        // ---- The roles every application needs

        function test_a_spec_that_sets_none_has_the_defaults() {
            Theme.spec = day;
            compare(Theme.metrics.spacingTiny, 2);
            compare(Theme.metrics.spacingSmall, 4);
            compare(Theme.metrics.spacing, 8);
            compare(Theme.metrics.spacingLarge, 12);
            compare(Theme.metrics.spacingHuge, 20);
            compare(Theme.metrics.gap, 6);                  // panels keep their own gap
            compare(Theme.motion.durationSlow, 240);
            verify(!Theme.palette.success.valid);           // a colour of meaning, like error: the theme's to give
        }

        function test_the_scrim_follows_the_canvas_until_set() {
            const p = Theme.palette;
            compare(p.scrim, Theme.alpha(p.canvas, 0.6));
            Theme.overrides = ({ canvas: "#102030" });
            compare(Theme.palette.scrim, Theme.alpha(Qt.color("#102030"), 0.6));
            Theme.overrides = ({ canvas: "#102030", scrim: "#80ff0000" });
            compare(Theme.palette.scrim, Qt.color("#80ff0000"));
        }

        function test_success_and_scrim_carry_through_overrides() {
            const success = Theme.palette.success;
            verify(success.valid);
            quilt.dark.scrim = "#40000000";
            Theme.overrides = ({ accent: "#00aa55" });      // a palette of its own, copied from the spec's
            compare(Theme.palette.success, success);
            compare(Theme.palette.scrim, Qt.color("#40000000"));
            quilt.dark.scrim = undefined;                   // reset: derived again
            compare(Theme.palette.scrim, Theme.alpha(Theme.palette.canvas, 0.6));
        }

        function test_every_bundled_theme_has_the_new_roles() {
            for (const spec of Catalog.themes) {
                Theme.spec = spec;
                for (const dark of [true, false]) {
                    Theme.dark = dark;
                    const tag = spec.name + (dark ? " dark: " : " light: ");
                    verify(Theme.palette.success.valid, tag + "success");
                    verify(Theme.palette.scrim.a > 0, tag + "scrim");
                }
                const m = Theme.metrics;
                verify(0 < m.spacingTiny && m.spacingTiny < m.spacingSmall && m.spacingSmall < m.spacing
                       && m.spacing < m.spacingLarge && m.spacingLarge < m.spacingHuge, spec.name + ": a scale");
                verify(Theme.motion.durationSlow > Theme.motion.duration, spec.name + ": slow is slower");
            }
        }

        function test_single_mode_themes_draw_their_mode() {
            Theme.dark = false;
            Theme.spec = night;
            compare(night.modes, ThemeSpec.DarkOnly);
            compare(Theme.instance.dark, true);
            compare(Theme.palette.surface, Qt.color("#000000"));
            compare(Theme.dark, false);                     // the preference is kept
            Theme.spec = day;
            compare(day.modes, ThemeSpec.LightOnly);
            compare(Theme.instance.dark, false);
            Theme.dark = true;
            compare(Theme.instance.dark, false);
            Theme.spec = quilt;
            compare(Theme.instance.dark, true);             // the preference returns
            compare(quilt.modes, ThemeSpec.Both);
        }

        function test_reduce_motion_zeroes_durations_and_the_spring() {
            Theme.spec = styled;
            compare(Theme.motion.springFrequency, 6);
            Theme.spec = paper;
            compare(Theme.motion.duration, 300);
            Theme.reduceMotion = true;
            compare(Theme.motion.durationFast, 0);
            compare(Theme.motion.duration, 0);
            compare(Theme.motion.durationLayout, 0);
            compare(Theme.motion.durationSlow, 0);
            compare(styled.motion.springFrequency, 0);
            Theme.reduceMotion = false;
            compare(Theme.motion.duration, 300);
            compare(Theme.motion.durationSlow, 240);
        }

        function test_feel_takes_metrics_and_motion_only() {
            Theme.spec = paper;
            Theme.feel = quilt;
            compare(Theme.palette.accent, Qt.color("#ff7a45"));     // the look is Paper's
            compare(Theme.metrics.controlHeight, 24);               // the feel is the Quilt theme's
            compare(Theme.motion.duration, 120);
            compare(Theme.motion.hoverReveal, true);
            Theme.feel = null;
            compare(Theme.metrics.controlHeight, 30);
            compare(Theme.motion.hoverReveal, false);
        }

        // There is no theme to fall back to: with none, nothing is styled.
        function test_a_destroyed_spec_leaves_no_theme() {
            const s = createTemporaryQmlObject('import QtQml; import Quilt.Style; ThemeSpec { light: Colors { accent: "#123456" } metrics.controlHeight: 40; look: Component { Look { } } }', root);
            Theme.spec = s;
            compare(Theme.palette.accent, Qt.color("#123456"));
            compare(Theme.metrics.controlHeight, 40);
            Theme.feel = s;
            s.destroy();
            tryCompare(Theme, "spec", null);
            compare(Theme.instance.spec, null);
            verify(!Theme.palette.accent.valid);                    // no colours
            compare(Theme.metrics.controlHeight, 24);               // the default sizes
            const b = createTemporaryObject(part, root, { kind: Part.Panel });
            compare(b.style, null);                                 // no part styles
        }

        // Only what was made from it goes: a scope's theme is kept, not
        // rebuilt (rebuilding it as the application quits would fail).
        function test_a_destroyed_spec_drops_only_its_own_instances() {
            const s = createTemporaryQmlObject('import QtQml; import Quilt.Style; ThemeSpec { light: Colors { } look: Component { Look { } } }', root);
            Theme.spec = s;
            scoped.ThemeScope.spec = paper;
            const kept = inner.theme;
            compare(kept.spec, paper);
            s.destroy();
            tryCompare(Theme, "spec", null);
            compare(inner.theme, kept);
            scoped.ThemeScope.spec = null;
        }

        // Instances are cached by their spec's address. A spec destroyed after
        // another took its place must still take its instances with it, or a
        // new spec made at the same address would be handed them (with no
        // palette: theirs is gone).
        function test_a_spec_destroyed_after_a_switch_drops_its_instances() {
            const s = createTemporaryQmlObject('import QtQml; import Quilt.Style; ThemeSpec { light: Colors { } look: Component { Look { } } }', root);
            Theme.spec = s;
            Theme.spec = quilt;
            dropped.clear();
            s.destroy();
            tryCompare(dropped, "count", 1);
        }

        function test_grammar_is_never_themed() {
            Theme.spec = paper;
            compare(Theme.dragThreshold, 3);
            compare(Theme.coarseFactor, 10);
            compare(Theme.fineFactor, 0.1);
        }

        // ---- ThemeScope

        function test_a_scope_themes_its_subtree() {
            compare(Theme.instance.dark, true);
            compare(inner.theme.dark, false);
            compare(inner.theme.palette.surface, quilt.light.surface);
            compare(popup.theme.dark, false);               // popups inside follow it
            Theme.spec = paper;
            compare(inner.theme.spec, paper);               // what it doesn't set, it inherits
            compare(inner.theme.palette.surface, paper.light.surface);
        }

        function test_scoped_overrides_merge_over_the_applications() {
            Theme.overrides = ({ accent: "#00aa55" });
            scoped.ThemeScope.overrides = ({ surface: "#111111" });
            compare(inner.theme.palette.accent, Qt.color("#00aa55"));
            compare(inner.theme.palette.surface, Qt.color("#111111"));
            compare(Theme.palette.surface, quilt.dark.surface);
            scoped.ThemeScope.overrides = ({});
            compare(inner.theme.palette.surface, quilt.light.surface);
        }

        // ---- PartStyle and Part

        function test_states_are_laid_over_each_other_in_order() {
            Theme.spec = styled;
            Theme.dark = false;
            const b = createTemporaryObject(part, root, { kind: Part.Button });
            const raised = b.material;
            verify(raised !== null);
            compare(b.fill, Qt.color("#e6e8ef"));           // rest: the material's fill
            b.hovered = true;
            compare(b.fill, Qt.color("#eeeeee"));
            compare(b.material, raised);                    // a state sets only what it names
            b.checked = true;
            compare(b.fill, Qt.color("#ff5f2e"));           // checked lies over hovered
            compare(b.ink, Qt.color("#ffffff"));
            b.pressed = true;
            compare(b.fill, Qt.color("#ff0000"));           // checkedPressed over checked
            compare(b.effectiveRadius, 12);                 // radius 999: a pill
        }

        function test_unstyled_parts_borrow_or_draw_nothing() {
            Theme.spec = styled;
            const tool = createTemporaryObject(part, root, { kind: Part.ToolButton });
            compare(tool.style, Theme.look.button);         // a tool button falls back to the button
            const seg = createTemporaryObject(part, root, { kind: Part.Segment });
            compare(seg.fill, Qt.color("#123456"));         // its own, over its base
            compare(seg.effectiveRadius, 12);               // the base's radius
            const panel = createTemporaryObject(part, root, { kind: Part.Panel });
            compare(panel.style, null);                     // nothing to fall back to
            compare(panel.fill, Qt.color("transparent"));
        }

        function test_the_press_springs_unless_motion_is_reduced() {
            Theme.spec = styled;
            Theme.dark = false;
            const b = createTemporaryObject(part, root, { kind: Part.Button });
            compare(b.elevation, 1);
            b.pressed = true;
            verify(b.elevation > -0.6);                     // on its way, not there yet
            tryVerify(() => Math.abs(b.elevation + 0.6) < 0.01, 2000);
            tryVerify(() => Math.abs(b.squish - 0.9) < 0.001, 2000);
            b.pressed = false;
            Theme.reduceMotion = true;
            b.pressed = true;
            compare(b.elevation, -0.6);                     // no spring: at once
            compare(b.squish, 0.9);
        }

        function test_disabled_parts_take_the_disabled_state() {
            Theme.spec = styled;
            const b = createTemporaryObject(part, root, { kind: Part.Button });
            b.enabled = false;
            compare(b.style.disabled.opacity, 0.5);
            b.enabled = true;
        }
    }
}
