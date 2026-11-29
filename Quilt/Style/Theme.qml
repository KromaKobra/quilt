pragma Singleton
import QtQuick
import QtQuick.Shapes

// Theme: the one set of design tokens (colours, sizes, timings) that docking
// and controls both draw from.
//
// How to read this file:
//   - `pragma Singleton` (first line) makes this a singleton: QML creates ONE
//     Theme object, shared by everything that imports Quilt.Style. Any file
//     writes `Theme.accent` to read the accent colour; no instance is declared.
//   - Each `property color x: _look().x` is a *binding*: x is recomputed
//     automatically whenever the value it reads changes. So when the app sets
//     `Theme.spec` to another ThemeSpec, or flips `Theme.dark`, every token
//     (and everything drawn with it) updates by itself.
//   - Assigning a token from JavaScript (`Theme.accent = "red"`) replaces its
//     binding with a fixed value; it then no longer follows the theme.
//
// Override any of them at start-up, or bind them, to restyle a whole app:
// Override any of them at start-up, or bind them, to restyle a whole app:
//
//     Component.onCompleted: { Theme.accent = "#ff8a3d"; Theme.dark = false; }
//
// Each token follows the current theme, `spec`, until you assign your own;
// an assigned token keeps its value when the theme changes. A Binding on a
// token gives it back to the theme when the Binding is released.
// docs/visual-design.md explains what each role is for, and
// docs/try-themes-and-layouts.md how themes and their painters work.
QtObject {
    id: theme

    property bool dark: true   // true: dark colours; false: light. Each spec picks its colours from this

    // --- Which theme is active -------------------------------------------------
    // `quilt` is Quilt's built-in look: a ThemeSpec with all defaults. It is
    // `readonly` so nobody can replace it; it is always there to fall back on.
    readonly property ThemeSpec quilt: ThemeSpec { }
    // `spec` is the theme currently applied. Apps assign their own ThemeSpec here.
    property ThemeSpec spec: quilt
    // `feel` (optional) takes motion, sizes and behaviour from another spec than
    // the look, so a look and a feel can be compared separately.
    property ThemeSpec feel: null
    // What the tokens read: Quilt's own when the spec is gone (destroyed
    // while in use: its window closed, say). Functions, not properties: a
    // property holding the spec would be cleared along with it.
    // The `??` operator means "the left side, unless it is null or undefined, in
    // which case the right side". So _look() returns the spec, or Quilt's own look.
    // The leading underscore in a name is a Quilt convention: "internal, not API".
    function _look(): ThemeSpec { return spec ?? quilt; }
    function _feel(): ThemeSpec { return feel ?? spec ?? quilt; }
    // The painters (custom drawing Components) of the current look; see Skins.qml.
    readonly property Skins skins: _look().skins

    // --- Preferences that apply under any theme ------------------------------------
    property bool reduceMotion: false           // every duration 0: nothing animates
    property bool reduceTransparency: false     // themes draw solid surfaces instead of glass and glows

    // --- Colour tokens. Each reads the same-named colour from the current look ----
    // Surfaces, from furthest to nearest
    property color canvas: _look().canvas               // behind the panels, in the gaps
    property color surface: _look().surface             // a panel, tab strip included
    property color raised: _look().raised               // popups, menus, tooltips
    property color control: _look().control             // a field or button at rest
    property color controlHover: _look().controlHover
    property color controlFill: _look().controlFill     // filled part of a ranged field, a selected segment
    property color border: _look().border               // hairlines, popup edges
    property color controlBorder: _look().controlBorder // outline of every control; set for high contrast
    property color panelOutline: _look().panelOutline   // outline of every docked panel
    property color shadow: _look().shadow               // under popups; transparent: none
    property color well: _look().well                   // an app's own canvas inside a panel: a viewport

    // Text
    property color text: _look().text                   // values, the current tab, section titles
    property color textSecondary: _look().textSecondary // labels, other tabs, glyphs
    property color textTertiary: _look().textTertiary   // placeholders, disabled text, captions

    // Meaning. The accent marks what is the user's: focus, selection, "on".
    property color accent: _look().accent
    property color accentInk: _look().accentInk                        // glyphs drawn on the accent
    property color driven: _look().driven                              // a value something else computes
    property color error: _look().error
    property color warning: _look().warning
    property color danger: _look().danger                              // the window close button, hovered
    property color dangerInk: _look().dangerInk                        // a glyph drawn on `danger`
    // For "derived" tokens, a spec may leave the value undefined; then the part
    // after `??` computes it from other tokens (e.g. the accent at 18% opacity).
    property color selection: _look().selection ?? alpha(accent, 0.18) // a selected row
    property color textSelection: _look().textSelection ?? alpha(accent, 0.38)
    property color rowHover: _look().rowHover ?? alpha(text, dark ? 0.035 : 0.045)
    property color focus: _look().focus ?? accent                      // the focus ring
    property color fillInk: _look().fillInk ?? text                    // text on controlFill

    // --- Type ----------------------------------------------------------------------
    // The family is the application font unless a theme or you set one.
    // `a || b` means "a, unless a is empty/zero/false, in which case b"; it lets a
    // spec leave a title font empty to mean "same as the normal font".
    property string fontFamily: _look().fontFamily
    property string fontFamilyTitle: _look().fontFamilyTitle || fontFamily  // section titles, tabs
    property string fontFamilyValue: _look().fontFamilyValue || fontFamily  // numbers and values
    property int fontSize: _look().fontSize
    property int fontSizeSmall: _look().fontSizeSmall
    property int fontSizeTitle: _look().fontSizeTitle || fontSize
    property int fontWeight: _look().fontWeight
    property int fontWeightStrong: _look().fontWeightStrong
    property int titleCapitalization: _look().titleCapitalization
    property real titleLetterSpacing: _look().titleLetterSpacing
    property int textRenderType: _look().textRenderType                     // native: crisper than Qt's at 12 px

    // --- Sizes, in pixels on a 4 px unit ---------------------------------------------
    // These come from _feel(), not _look(): they belong to how a theme *feels*,
    // which Theme.feel can take from another spec.
    property real controlHeight: _feel().controlHeight
    property real rowHeight: _feel().rowHeight          // a property row: the control plus 4 px of air
    property real tabHeight: _feel().tabHeight
    property real titleBarHeight: _feel().titleBarHeight
    property real gap: _feel().gap                      // between panels
    property real panelPadding: _feel().panelPadding
    property real gutter: _feel().gutter                // left of a row; holds the modified dot
    property real controlPadding: _feel().controlPadding
    property real glyphSize: _feel().glyphSize

    // --- Shape (pixels) ------------------------------------------------------------
    property real radius: _look().radius                // panels and popups
    property real controlRadius: _look().controlRadius
    property real innerRadius: _look().innerRadius      // a segment, a swatch, a checkbox
    property real focusWidth: _look().focusWidth
    property real focusOffset: _look().focusOffset      // the focus ring's distance outside a control
    property real controlBorderWidth: _look().controlBorderWidth
    property real outlineWidth: _look().outlineWidth
    readonly property real paintOverflow: 12            // how far a theme's painter may draw outside its item

    // --- Icons (see Icon.qml and Icons.js) -----------------------------------------
    property real iconStrokeWidth: _look().iconStrokeWidth
    property int iconCap: _look().iconCap
    property var icons: _look().icons                   // name → path, replacing Quilt's glyphs
    // Round line ends get round corners; square ends get sharp (mitre) corners.
    readonly property int _iconJoin: iconCap === ShapePath.RoundCap ? ShapePath.RoundJoin : ShapePath.MiterJoin

    // --- Motion (milliseconds) -------------------------------------------------------
    // Every animation in Quilt uses one of these three durations, so
    // reduceMotion (which sets all three to 0) turns every animation off at once.
    property int durationFast: reduceMotion ? 0 : _feel().durationFast
    property int duration: reduceMotion ? 0 : _feel().duration
    property int durationLayout: reduceMotion ? 0 : _feel().durationLayout
    property int easing: _feel().easing                 // every transition's curve

    // --- Feel: small behavioural choices a theme can make --------------------------
    // docs/try-themes-and-layouts.md ("Your own theme") lists them.
    property bool hoverReveal: _feel().hoverReveal      // dock buttons show on hover only
    property bool hoverFadeIn: _feel().hoverFadeIn && !reduceMotion   // hovered things fade in, not only out
    property real pressTravel: _feel().pressTravel      // pixels a pressed button sinks by
    property int caretStyle: _feel().caretStyle         // the text cursor's shape (ThemeSpec.Line, Bar, Block, Underline)
    property int knobDrag: _feel().knobDrag             // how a Knob is dragged (ThemeSpec.Vertical, Either, Rotary)
    property bool drawIn: _feel().drawIn && !reduceMotion   // painters may animate when they first appear

    // --- Behaviour shared by every control ----------------------------------------
    // Never part of a theme: these are
    // how the controls work, and they stay the same under every look.
    property real dragThreshold: 3              // pixels before a press becomes a drag
    property real coarseFactor: 10              // Shift
    property real fineFactor: 0.1               // Ctrl
    property int toolTipDelay: 600              // ms the pointer must rest before a tooltip shows
    property int popupType: 0                   // Popup.Item; 1 (Popup.Window) lets popups leave the window

    // --- Internal state (underscore = not part of the API) ---------------------------
    property double _toolTipSeen: 0             // internal: when a tooltip last showed
    readonly property bool _ownCaret: caretStyle !== ThemeSpec.Line     // internal: text fields use Caret
    property bool _preferDark: true             // internal: the mode to return to after a one-mode theme

    // --- Keeping `dark` and the spec in agreement --------------------------------
    // `onSpecChanged` is a *signal handler*: QML gives every property `x` a signal
    // `xChanged`, and a function named `onXChanged` runs each time x changes.

    // A theme that has only a dark or a light version decides `dark`; one
    // with both follows what was last chosen. The spec learns the mode last,
    // so its colours change in one step.
    onSpecChanged: {
        if (!spec) {
            spec = quilt;
            return;
        }
        if (spec.modes === ThemeSpec.Both)
            dark = _preferDark;
        _syncMode();
    }
    // Runs whenever the app (or a menu) flips Theme.dark.
    onDarkChanged: {
        if (_look().modes === ThemeSpec.Both)
            _preferDark = dark;
        _syncMode();
    }
    // Runs once, when the Theme object has been created and all its properties set.
    Component.onCompleted: _syncMode()

    // Tells the current spec which mode to paint in; or, if the spec supports only
    // one mode, forces `dark` to match it (which re-runs this via onDarkChanged).
    function _syncMode() {
        if (_look().modes === ThemeSpec.DarkOnly && !dark)
            dark = true;
        else if (_look().modes === ThemeSpec.LightOnly && dark)
            dark = false;
        else
            _look().dark = dark;
    }

    // --- Helper functions that any file can call as Theme.alpha(...), etc. ------

    // Returns colour `c` with its opacity replaced by `a` (0 = invisible, 1 = solid).
    // Type annotations such as `c: color` and `: color` (the return type) are
    // optional in QML; they document types and let the QML compiler check them.
    function alpha(c: color, a: real): color {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    // Blends `a` towards `b` by t (0..1).
    function mix(a: color, b: color, t: real): color {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t);
    }

    // Shift makes steps 10x coarser, Ctrl makes them 10x finer (the values of
    // coarseFactor/fineFactor). `&` tests whether a modifier bit is set.
    // The speed multiplier for a drag, key or wheel step with these modifiers.
    function stepFactor(modifiers: int): real {
        if (modifiers & Qt.ShiftModifier)
            return coarseFactor;
        if (modifiers & Qt.ControlModifier)
            return fineFactor;
        return 1;
    }
}
