# Theming

How Quilt's look is made, and how to make your own. Docking and the controls behave the same under every theme; a theme decides everything about how they look: colours, type, sizes, motion, depth, and the shape of every part.

For a hands-on start, see [try-themes-and-layouts.md](try-themes-and-layouts.md). For the Quilt theme's look and why it is the way it is, see [visual-design.md](visual-design.md).

- [The pieces](#the-pieces)
- [A theme in one file](#a-theme-in-one-file)
- [Colours: one palette per mode](#colours-one-palette-per-mode)
- [Type, metrics, motion](#type-metrics-motion)
- [Materials and depth](#materials-and-depth)
- [Part styles and states](#part-styles-and-states)
- [The parts](#the-parts)
- [Painters](#painters)
- [Applying a theme: Theme and ThemeScope](#applying-a-theme-theme-and-themescope)
- [Reading the theme in your own components](#reading-the-theme-in-your-own-components)
- [Shipping themes: themes/](#shipping-themes-themes)
- [Performance](#performance)
- [Soft, the reference theme](#soft-the-reference-theme)
- [Bauhaus, a theme of painters](#bauhaus-a-theme-of-painters)

## The pieces

```
ThemeSpec      one theme as data: palettes, type, metrics, motion, and a Look
   │           made concrete per mode (and per set of overrides), and cached
   ▼
ThemeInstance  what controls read: palette, type, metrics, motion, look
   │           chosen by Theme (the application's) or a ThemeScope (a subtree)
   ▼
Part           one themed surface of a control; it resolves its PartStyle for
   │           its state, and draws
   ▼
Box            the drawing primitive: a rounded box in a Material, with soft
               shadows outside and inside, all on the GPU in one batched pass
```

Everything in the chain lives in `Quilt.Style`. `Box`, `Part`, `Theme`, `ThemeScope` and the types a theme is written in are C++ (`Quilt/Style/native/`). `Quilt.Style` holds no theme: every theme, the Quilt theme included, is data in a module of its own in `themes/` (or a `ThemeSpec` in an application), and an application loads only the one it uses. With no theme set, nothing is styled, and Quilt warns once at start-up.

The vocabulary:

| Word | Means |
|---|---|
| **Palette** (`Colors`) | The colours of one mode, by role: `surface`, `text`, `accent`, … |
| **Material** | What a box is made of: a fill or gradient, an edge, two pairs of soft shadows |
| **Elevation** | How far a box stands out (+1, its raise shadows) or is pressed in (−1, its inset shadows) |
| **Part** | One kind of themed surface: a button, a field, a panel, a switch's thumb, … |
| **PartStyle** | How one kind of part looks in each of its states |
| **Look** | A theme's materials and part styles, written once for both modes |
| **Painter** | A Component a part style adds on top of the material, for what a material can't draw |

## A theme in one file

```qml
import QtQuick
import Quilt.Style

ThemeSpec {
    name: "Clay"

    light: Colors {
        canvas: "#ebe4dc"; surface: "#f4eee7"; raised: "#fbf8f4"
        control: "#efe8df"; controlHover: "#e8dfd4"; controlFill: "#dcd1c3"
        border: "#d8cdc0"; well: "#e9e1d7"
        highlight: "#ccffffff"; lowlight: "#66a08a72"
        text: "#3a2f26"; textSecondary: "#6e6155"; textTertiary: "#8a7c6f"
        accent: "#c2410c"; accentInk: "#ffffff"; driven: "#6b46c1"; error: "#b42318"; warning: "#8a5a00"
    }
    dark: Colors {
        dark: true
        canvas: "#1f1a16"; surface: "#2a241f"; raised: "#332c26"
        // … every role again, for the dark mode
    }

    type { fontFamily: "Nunito"; fontSize: 13; titleCapitalization: Font.AllUppercase }
    metrics { radius: 16; controlRadius: 10; gap: 14 }
    motion { springFrequency: 5; springDamping: 0.5 }

    look: Component {
        Look {
            id: look
            Material {
                id: raised
                fill: look.palette.raised
                raiseA { x: -4; y: -4; blur: 10; color: look.palette.highlight }
                raiseB { x: 4; y: 4; blur: 12; color: look.palette.lowlight }
            }
            button: PartStyle {
                radius: 999
                rest { material: raised; ink: look.palette.text }
                pressed { elevation: -0.6; scale: 0.97 }
            }
            // … the parts you restyle; the rest borrow (see "The parts")
        }
    }
}
```

Apply it with `Theme.spec = clay`. A spec draws only through its `look`: one without a look gives its colours and sizes but styles no part (Quilt warns). Two shortcuts make small themes small:

- **Borrow a look.** A theme that only wants other colours is two `Colors` and another theme's look, such as the Quilt theme's: `import Quilt.Themes.Quilt`, then `look: Component { QuiltLook { } }`. `QuiltLook { field: PartStyle { … } }` replaces only the parts you name.
- **Leave out a mode** and the theme has only the other: Theme draws it whatever `Theme.dark` asks for (`ThemeSpec.modes` reports `DarkOnly` or `LightOnly`).

## Colours: one palette per mode

`light` and `dark` are each a `Colors` object (a palette). The roles are the same in both; [visual-design.md](visual-design.md#colour) says what each one is for.

| Group | Roles |
|---|---|
| Surfaces | `canvas`, `surface`, `raised`, `control`, `controlHover`, `controlFill`, `border`, `controlBorder`, `panelOutline`, `shadow`, `well` |
| Depth | `highlight` (light, from the top left), `lowlight` (shade, to the bottom right): the halves of a soft shadow pair |
| Text | `text`, `textSecondary`, `textTertiary` |
| Meaning | `accent`, `accentInk`, `driven`, `error`, `warning`, `danger`, `dangerInk` |
| Derived | `accent2` (the accent gradient's far end), `selection`, `textSelection`, `rowHover`, `focus`, `fillInk`: computed from the others until set |
| Mode | `dark`: whether this is the dark palette |

A Look that wants roles of its own can subclass `Colors` in its module and read them from `look.tokens` (the spec's palette object); `look.palette` holds the shared roles with overrides applied.

`contrastTargets` on the spec lowers a contrast check on purpose, by role: `contrastTargets: ({ accent: 2.4 })`. `tests/tst_chrome.qml` checks every theme in `themes/`, in each mode, against Quilt's targets (text 7:1, secondary text 4.5:1, marks and tertiary text 3:1, ink on the accent 4.5:1) or the theme's own.

## Type, metrics, motion

Three groups, set with grouped syntax (`type { … }`, `metrics { … }`, `motion { … }`).

**`type`** (Typography): `fontFamily`, `fontFamilyTitle`, `fontFamilyValue` (empty: `fontFamily`), `fontSize`, `fontSizeSmall`, `fontSizeTitle` (0: `fontSize`), `fontWeight`, `fontWeightStrong`, `titleCapitalization`, `titleLetterSpacing`, `textRenderType`, `iconStrokeWidth`, `iconCap` (and `iconJoin`, which follows it), `icons` (a name → SVG path map replacing Quilt's glyphs). A theme's own font files go in the spec's `fonts` list; they load with the spec.

**`metrics`** (Metrics), in pixels: `controlHeight`, `rowHeight`, `tabHeight`, `titleBarHeight`, `gap` (between docked panels), `dockMargin` (between panels and the dock area's edge), `panelPadding`, `gutter`, `controlPadding`, `glyphSize`, `radius`, `controlRadius`, `innerRadius`, `focusWidth`, `focusOffset`, `outlineWidth`, `paintOverflow` (how far a part may draw outside itself: leave room for your shadows), and the sizes of small parts: `trackThickness`, `thumbSize`, `switchWidth`, `switchHeight`, `checkSize`, `knobSize`, `dialStroke`.

**`motion`** (Motion): `durationFast`, `duration`, `durationLayout`, `easing`; the **press spring** `springFrequency` (Hz; 0 jumps) and `springDamping` (1 settles without overshoot; below 1 bounces); and the behaviours `pressTravel`, `hoverReveal`, `hoverFadeIn`, `caretStyle` (`ThemeSpec.Line`, `Bar`, `Block`, `Underline`), `knobDrag` (`ThemeSpec.Vertical`, `Either`, `Rotary`), `drawIn`. With `Theme.reduceMotion` on, every duration reads 0 and the spring is off.

`Theme.feel` borrows metrics and motion from another spec while the colours and look stay: `Theme.feel = quilt` (a `QuiltSpec`) shows a theme with the Quilt theme's sizes and timing, to tell whether a reaction comes from how it looks or how it moves.

What a theme can't change is how the controls work: dragging, typing, stepping, Esc to cancel, Shift ×10 and Ctrl ×0.1 (`Theme.dragThreshold`, `coarseFactor`, `fineFactor`) are the same under every look.

## Materials and depth

A `Material` is what a box is made of:

```qml
Material {
    id: raised
    fill: look.palette.raised           // a colour…
    fill2: look.palette.surface         // …or a gradient to this one,
    gradientAngle: 145                  // in CSS degrees (180: top to bottom)
    border: "transparent"; borderWidth: 0
    raiseA { x: -4; y: -4; blur: 10; color: look.palette.highlight }   // outside the shape
    raiseB { x: 4; y: 5; blur: 12; color: look.palette.lowlight }
    insetA { x: 3; y: 3; blur: 6; color: look.palette.lowlight }       // inside it
    insetB { x: -3; y: -3; blur: 6; color: look.palette.highlight }
}
```

Each shadow is a `shadow` value: `x`, `y`, `blur` (the CSS blur radius), `spread`, `color`. A glow is a raise shadow with no offset. A shadow whose colour is transparent is off.

**Elevation** chooses between the pairs. At +1 a box shows its raise pair: it stands out of the surface. At −1 it shows its inset pair: it is pressed in. Between, the shadows shrink and fade through 0 (flat). A part's state sets its elevation, and the theme's spring moves it there, so a press is one number travelling from +1 to about −0.6 and back, with the overshoot a damping under 1 gives. That is Soft's "soft rubber".

`examples/box-lab.qml` is a bench for tuning a material: drag the values and watch a raised box, a pressed-in one and a button that springs between them.

`Box` is the item that draws a material; you can use it directly:

```qml
Box { width: 200; height: 120; radius: 24; material: raised; elevation: 1 }
Box { radius: 6; color: "#2a66dd"; borderColor: "#103070"; borderWidth: 1 }   // no material: a plain box
```

`radius` larger than half the short side makes a pill; `topLeftRadius` … `bottomRightRadius` set single corners. `overflow` says how far the drawing reaches outside the item.

## Part styles and states

A `PartStyle` says how one kind of part looks in each state:

```qml
button: PartStyle {
    radius: 999                                     // a pill
    rest { material: raised; ink: look.palette.text }
    hovered.elevation: 1.2
    checked { elevation: -0.85; ink: look.palette.accent }
    pressed { elevation: -0.7; scale: 0.97 }
    disabled { ink: look.palette.textTertiary; opacity: 0.55 }
}
```

A state (`PartState`) can set: `material`, `fill` and `fill2` (replacing the material's), `border`, `borderWidth`, `elevation`, `ink` (the colour of text and glyphs on the part), `scale` (the face drawn smaller or larger: a squeeze), `opacity`. Every value is optional.

**The states that apply are laid over each other, lowest first:**

```
rest, flat, hovered, marked, checked, checkedHovered, focused, driven,
pressed, checkedPressed, invalid, danger, disabled
```

A value a state sets replaces what the states below it set, and nothing else. A pressed, checked button takes `rest`, then `checked`, then `pressed`, then `checkedPressed`. `danger` applies to a destructive part that is hovered or pressed.

`base` starts a style from another one; the base's states lie under this one's, state by state. A Look usually has a few unnamed base styles that its parts share:

```qml
PartStyle { id: sunk; rest { material: well; elevation: -1 } }
field: PartStyle { base: sunk; flat { material: null; fill: "transparent" } }
```

`radius` (negative: the part's default from `metrics`), `inset` (the face drawn that far in from every side), and `edge` with `edgeWidth` (the face drawn as a bar along one side, `inset` in from its ends: a tab's underline) shape the face. `painter` adds drawing on top (see [Painters](#painters)).

## The parts

Every themed surface in Quilt is a `Part` of one of these kinds; the Look property of the same name styles it. A part whose style is null borrows the one in brackets, or draws nothing.

| Look property | Part | States it uses |
|---|---|---|
| `canvas` | Behind everything in a window | |
| `panel` | A docked panel, tab strip included | focused: it holds the focus |
| `tabStrip` | A panel's tab strip, over the panel | focused |
| `tab` | One tab | checked: current; focused: current in the active panel; hovered |
| `titleBar` | A frameless window's title bar | focused: the window is active |
| `splitHandle` | A split line being hovered or dragged | pressed: dragged |
| `dropIndicator` | Where a dragged tab will land | |
| `overlay` | Over a whole window (never takes input) | |
| `popup` | Menus, dropdown lists, pickers | |
| `toolTip` (popup) | Tooltips | |
| `item` | A row in a menu or list; a day in a calendar | hovered, checked, marked: today |
| `field` | Number, text, dropdown, date and colour fields | hovered, focused, flat: read-only, driven, invalid |
| `fieldLevel` | The level of a ranged number field | hovered, pressed: dragged, driven |
| `button` | A push button | hovered, pressed, checked, flat |
| `primaryButton` (button) | The one main action of a view | hovered, pressed |
| `toolButton` (button) | Icon buttons, menu titles, window buttons | hovered, pressed, checked, danger: a window's close |
| `stepButton` (toolButton) | The − and + inside a number field | hovered, pressed |
| `segmentTrack` | A segmented button's groove | focused |
| `segment` (button) | A segment | checked: selected, focused, driven, hovered |
| `checkBox` | A checkbox's box | checked: ticked, hovered, pressed, driven |
| `checkMark` | The tick: its `ink` | checked, driven |
| `switchTrack` | A switch's track | checked: on, hovered, pressed, driven |
| `switchThumb` (sliderThumb) | A switch's thumb | checked, hovered, pressed |
| `sliderTrack`, `sliderFill` | A slider's groove and fill | hovered, pressed, driven |
| `sliderThumb` | A slider's thumb | hovered, pressed, focused |
| `progressTrack` (sliderTrack), `progressFill` (sliderFill) | A progress bar | |
| `scrollThumb` | A scroll bar's thumb | hovered, pressed |
| `dialGroove` (sliderTrack) | A knob's ring | hovered, pressed, driven |
| `dialFace` | The disc inside it; its `ink` colours the pointer | hovered, pressed, driven |
| `dialValue` (sliderFill) | The arcs: `fill` the scale, `ink` the value. Not drawn as a box | hovered, pressed, driven |
| `spinner` | A busy indicator: its `ink` | |
| `focusRing` | Around a focused control | invalid: an error |
| `rule` | Separators and dividers | pressed: a divider being dragged |
| `section` | An inspector section's header | hovered, focused |

Sizes that belong to the control (a switch is `switchWidth` × `switchHeight`, a slider's groove `trackThickness` thick) are in `metrics`; everything about the look is in the part's style.

## Painters

A material draws boxes. For anything else (ticks around a dial, scanlines, a dot in a thumb) a part style takes a `painter`: a Component created inside the part, at its size, on top of its material and under the control's text and icons.

```qml
sliderThumb: PartStyle {
    rest.material: knob
    painter: Component {
        Item {
            id: dot
            readonly property Part host: parent as Part      // the part being drawn
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.3; height: width; radius: width / 2
                color: dot.host ? dot.host.theme.palette.accent : "transparent"
            }
        }
    }
}
```

The painter's parent is the `Part`: read its states (`hovered`, `pressed`, `checked`, `focused`, `invalid`, `driven`, `level`, …), its resolved `fill` and `ink`, its `squish` (the spring's current scale) and `theme`. The rules:

- **Read; never write.** Draw with the part's colours and the theme's, so an application's overrides still apply.
- **The part keeps its size**, and the painter takes no input (it is created disabled).
- **Stay close**: no further than `metrics.paintOverflow` outside the part.
- **Move only with the theme**: animate with `motion` durations, which reduced motion sets to 0.
- **Prefer data.** A painter is a QML object per part; a material, `inset` or `edge` costs nothing extra. The Quilt theme's look has no painters.

## Applying a theme: Theme and ThemeScope

`Theme` is the application's theme and the preferences that hold under any:

```qml
Theme.spec = soft                               // the theme (default: none, so nothing is styled)
Theme.dark = false                              // the mode, where the theme has both
Theme.overrides = ({ accent: "#ff8a3d" })       // palette roles of your own, over any theme
Theme.reduceMotion = true                       // every duration 0, no spring
```

Set the theme as early as you can: `Component.onCompleted` of the main window, or before the main QML file is loaded. Controls made before it is set are styled once more when it is.

`Theme.instance` is the result, and `Theme.palette`, `Theme.type`, `Theme.metrics`, `Theme.motion` and `Theme.look` are its parts, for code outside any scope.

`ThemeScope` themes part of the item tree differently. It attaches to any item, popup or window and applies to everything inside, popups included:

```qml
DockPanel { ThemeScope.dark: true }                         // one dark panel (its tab group too)
Item { ThemeScope.overrides: ({ accent: "#2fb67c" }) }      // its own accent, merged over the app's
Item { ThemeScope.spec: soft }                              // another theme altogether
```

What a scope doesn't set, it takes from the scope around it, and the outermost from `Theme`. A null spec and an empty overrides map take the enclosing scope's. Pop-out dock windows follow the main dock area's scope.

## Reading the theme in your own components

Quilt's controls read their theme once, at their root, and pass it down:

```qml
T.Control {
    id: control
    readonly property ThemeInstance theme: ThemeScope.instance

    background: Part { kind: Part.Button; theme: control.theme; hovered: control.hovered; pressed: control.pressed }
    contentItem: Text { color: control.theme.palette.text; font.pixelSize: control.theme.type.fontSize }
}
```

Do the same in a component of your own: one `ThemeScope.instance` per component, then `control.theme.palette.…`, `.type.…`, `.metrics.…`, `.motion.…`. A `Part` or `Icon` with no `theme` set finds its own (a `Part` from its ThemeScope; an `Icon` uses the application's), so passing it is about speed and about following scopes, not correctness.

## Shipping themes: themes/

A theme of your own can be a `ThemeSpec` anywhere in your application. Themes shipped for others are QML modules, one per theme, so an application takes only the one it uses. Quilt's live in `themes/`, and none is a default:

```
themes/
├── CMakeLists.txt      one target per theme (Quilt::Themes::<Name>), and Quilt::Themes: all of them
├── Catalog.qml         Quilt.Themes: `Catalog.themes`, every theme, for pickers that offer them all
├── Quilt/              Quilt.Themes.Quilt
│   ├── CMakeLists.txt
│   ├── QuiltSpec.qml   the ThemeSpec: palettes
│   └── QuiltLook.qml   the Look: part styles
├── Soft/               Quilt.Themes.Soft
│   ├── CMakeLists.txt
│   ├── Soft.qml        the ThemeSpec: palettes, type, metrics, motion
│   ├── SoftLook.qml    the Look: materials and part styles
│   └── fonts/          Nunito (SIL Open Font License)
└── Bauhaus/            Quilt.Themes.Bauhaus: the same layout; Jost (SIL Open Font License)
```

To add a theme: a folder with a spec and its look, a `qt_add_qml_module` for `Quilt.Themes.<Name>` in its `CMakeLists.txt` (copy Soft's), its `add_subdirectory` and `Quilt::Themes::<Name>` target in `themes/CMakeLists.txt`, and an entry and dependency for the catalog. It then appears in the examples' View › Theme menu and in the contrast test.

An application adds `themes/` after Quilt and links the one theme it uses; no other theme, and none of their fonts, ends up in it. Name the build directory `Quilt/Themes` so Qt's QML tooling finds the modules where their names say:

```cmake
add_subdirectory(path/to/Quilt Quilt)
add_subdirectory(path/to/Quilt/themes Quilt/Themes)
target_link_libraries(myapp PRIVATE Quilt::Quilt Quilt::Themes::Soft)
```

```qml
import Quilt.Themes.Soft

Soft { id: soft }
Component.onCompleted: Theme.spec = soft
```

`Quilt::Themes` and `import Quilt.Themes` bring every theme along, for a picker that offers them all (Quilt's examples, tests and benchmarks). An application that offers a few lists the ones it imports.

## Performance

- **One draw call for many boxes.** Every Box shares one GPU material whose parameters travel in the vertices, so the scene graph merges neighbouring boxes into a single draw call (`QSG_RENDERER_DEBUG=render` shows the batches). Shadows are computed analytically in the fragment shader: no textures, no offscreen passes, no blur filters.
- **Creating a control costs what it did.** A `Box` costs about what a `Rectangle` does. A `Part` adds about 2 µs and a control's `ThemeScope.instance` about 3 µs; the 300-row inspector benchmark builds in the same time as before the theme engine.
- **A new theme or mode creates no objects per control.** Instances are cached per spec, mode and overrides (an application rarely has more than two), so switching swaps one pointer per control and each part restyles in C++. `bench/bench_controls.qml` times a mode switch under a 300-row inspector: about 8 ms per 100 controls.
- **Springs run only while something moves**, on Qt's animation clock, and only a change of state springs: a new theme takes effect at once.
- **Painters are the exception.** They are QML objects, made only for the parts whose style has one.
- **The software renderer** (`QT_QUICK_BACKEND=software`, used by the tests and screenshots) draws boxes with the same formulas on the CPU, cached per box. It is for tests, not for speed.

## Soft, the reference theme

`themes/Soft` is the theme the engine was designed against: a smart-home panel where one matte off-white material is everything, every part is extruded from it or pressed into it with paired light and dark shadows, and one restrained accent (orange) marks state. Pressing feels like soft rubber: the spring is quick to give and bounces a little on the way back.

| Part | Soft |
|---|---|
| Panels | Cards extruded far from the canvas, which is the same colour |
| Fields, grooves, boxes | Pressed in (`well`, elevation −1) |
| Buttons, segments, thumbs | Extruded pills that spring in when pressed |
| On, selected, the main action | The accent, lit: a gradient with a glow |
| Focus | A soft accent glow instead of a ring |
| Titles and tabs | Uppercase with wide tracking; the current tab a small raised pill |

Read `themes/Soft/SoftLook.qml` as a worked example: five materials (card, raised, well, knob, glow) and three base styles do nearly everything.

## Bauhaus, a theme of painters

`themes/Bauhaus` is Soft's opposite: no shadows, no corners, no materials. Cream paper and four inks (red, yellow, blue, black), and every part a circle, a half-circle, a square or a triangle on an 8 px grid. Flat blocks (`fill`, radius 0 or 999) draw most of it; five small painters draw the shapes a box can't.

| Part | Bauhaus |
|---|---|
| Panels, buttons, tabs | Square blocks; buttons and the current tab black, red when pressed, on or current in the active panel |
| Checkbox | A square outline; ticked, a red disc grows in it (mixed: half a disc) |
| Switch | A cream disc holding a black half-disc that turns two quarter turns to face the way the thumb went |
| Slider | A diamond that turns a quarter when grabbed |
| Knob | A black disc, a yellow face with a red triangle at the top |
| Busy | Four quarter-discs, turning a quarter at a time |

Two habits worth copying from `themes/Bauhaus/BauhausLook.qml`:

- **Text that ignores the ink.** Most controls draw their text in `palette.text` whatever is behind it; only buttons and tabs take the part's `ink`. So a part behind palette text (a hovered menu row, a selected segment, a field's level) is filled with a colour that text reads on in both modes (`mark`: yellow in light, blue in dark), never with black.
- **Assembling on entry.** Each painter starts with `entered: !host.theme.motion.drawIn` and sets it true when completed; its shape's `scale` and `rotation` follow `entered` and the part's state through `Behavior`s on the theme's durations. Under reduced motion `drawIn` is off and the durations are 0, so the shapes appear in place and turns jump.
