# Quilt.Style API

[Documentation](../README.md) · [Guide](../theming.md)

[Style module](#style-module) · [Theme](#theme) · [Colours: one palette per mode](#colours-one-palette-per-mode) · [Materials and depth](#materials-and-depth) · [Part styles and states](#part-styles-and-states) · [The parts](#the-parts) · [Your own kinds of part](#your-own-kinds-of-part) · [Text styles](#text-styles) · [Your own icons](#your-own-icons) · [Painters](#painters)

## Style module

| Type | |
|---|---|
| `Icon` | `name`, `path` (12×12 SVG path data), `color`, `size`, `strokeWidth` (in units of a 12-unit grid), `theme` (default: the application's); `names` *ro* lists every glyph, Quilt's and the theme's (see [Your own icons](#your-own-icons)) |
| `Menu`, `MenuItem`, `MenuSeparator`, `Action` | Qt's APIs. `MenuItem.shortcutText` overrides the shortcut shown; `MenuItem.styleName` gives the item a [part style of your own](#your-own-kinds-of-part) |
| `ToolTip` | Qt's `ToolTip`, themed, with "warm" timing: once one has shown, the next appears without the delay. `styleName`: a [part style of your own](#your-own-kinds-of-part) for it |
| `Tip` | A tooltip that is only created while wanted: `text`, `shown`, `pressed` (a press puts it away until the pointer leaves and returns), `immediate`, `styleName` |
| `Rebind` | `target`, `property`, `refresh()`: makes a property read its binding again |
| `Part` | One themed surface: `kind` (`Part.Button`, `Part.Field`, `Part.Popup`, … see [theming](#the-parts)), `name` (a kind of your own, see [below](#your-own-kinds-of-part)), `theme`, the states `hovered`, `pressed`, `checked`, `focused`, `invalid`, `driven`, `danger`, `flat`, `marked`; `focusRing`, `ringOffset`, `showFace`; *ro* `style`, `named` (the Look has a style of this `name`), `fill`, `ink`, `squish`; `flash()`. A `Box` too |
| `Box` | A rounded box in a `material`, at an `elevation` (+1 raised, −1 pressed in); `radius` and the four corner radii, `color`, `borderColor`, `borderWidth`; *ro* `effectiveRadius`, `overflow` |
| `TrackPart`, `SwitchPart`, `CheckPart`, `DialPart`, `Spinner`, `WindowOverlay` | The composite parts the controls draw with |
| `ThemeSpec`, `Colors`, `Look`, `PartStyle`, `PartState`, `TextStyle`, `Material`, `shadow` | What a theme is written in. See [theming.md](../theming.md) |
| `ThemeScope` | Attached: `spec`, `dark`, `overrides` for an item and everything inside it; *ro* `instance` |
| `ThemeInstance` | What `ThemeScope.instance` and `Theme.instance` hold: `spec`, `dark`, `overrides`, `palette`, `tokens`, `type`, `metrics`, `motion`, `look`; `alpha()`, `mix()` |

## Theme

`Theme` is a singleton: the application's theme and the preferences that hold under any. [theming.md](../theming.md) explains specs, instances and scopes.

| Member | Default | |
|---|---|---|
| `spec` | `null` | The current theme (a `ThemeSpec`). With none, nothing is styled, and Quilt warns once at start-up |
| `dark` | `true` | The mode to draw, where the theme has both |
| `overrides` | `{}` | Palette roles to replace over any theme, by name |
| `feel` | `null` | A second spec to take metrics and motion from |
| `reduceMotion` | `false` | Every duration becomes 0, and the press spring is off |
| `reduceTransparency` | `false` | Themes may draw solid surfaces instead of glass and glows |
| `instance` *ro* | | The result; `palette`, `type`, `metrics`, `motion`, `look` are its parts |
| `dragThreshold` | `3` px | Before a press becomes a drag |
| `coarseFactor`, `fineFactor` | `10`, `0.1` | Shift and Ctrl |
| `toolTipDelay` | `600` ms | |
| `popupType` | `Popup.Item` | `Popup.Window` lets popups leave the window |

Functions: `alpha(color, a)`, `mix(a, b, t)`, `stepFactor(modifiers)`.

What the instance's groups hold. The type, metrics and motion values are the defaults of a `ThemeSpec` that sets none; the Quilt theme uses them all but `gap` (0) and `windowRadius` (10). A palette has no defaults, so its values are the Quilt theme's:

| Group | Members |
|---|---|
| `palette` | `canvas` (`#0e0f12` dark, `#e4e6ea` light), `surface` (`#1a1c20`, `#fafafb`), `raised`, `control`, `controlHover`, `controlFill`, `border`, `controlBorder` (transparent: set it for an outline on every control), `panelOutline`, `shadow`, `well`, `highlight`, `lowlight`, `text` (`#e4e6ea`, `#1b1d21`), `textSecondary`, `textTertiary`, `accent` (`#4c8dff`, `#2a66dd`), `accent2`, `accentInk`, `driven`, `error`, `warning`, `success` (`#3fbf73`, `#1f7a3d`), `danger`, `dangerInk`, `selection`, `textSelection`, `rowHover`, `focus`, `fillInk`, `scrim` (`canvas` at 60%), `dark`. |
| `type` | `fontFamily` (the application font), `fontFamilyTitle`, `fontFamilyValue`, `fontSize` 12, `fontSizeSmall` 11, `fontSizeTitle`, `fontWeight` normal, `fontWeightStrong` medium, `titleCapitalization`, `titleLetterSpacing`, `textRenderType` native, `iconStrokeWidth` 1.3 (in units of a 12-unit grid), `iconCap` round, `iconJoin`, `icons` (see [Your own icons](#your-own-icons)), `iconGrid` 12 |
| `metrics` | `controlHeight` 24, `rowHeight` 28, `tabHeight` 32, `titleBarHeight` 36, `gap` 6 (between panels), `spacingTiny` 2, `spacingSmall` 4, `spacing` 8, `spacingLarge` 12, `spacingHuge` 20 (between things inside a panel), `dockMargin` 0, `panelPadding` 12, `gutter` 16, `controlPadding` 8, `glyphSize` 12, `radius` 8, `controlRadius` 4, `innerRadius` 3, `windowRadius` 0 (a frameless window's corners), `focusWidth` 1.5, `focusOffset` 1, `outlineWidth` 1, `paintOverflow` 12, `trackThickness` 4, `thumbSize` 12, `switchWidth` 26, `switchHeight` 14, `checkSize` 14, `knobSize` 32, `dialStroke` 3 |
| `motion` | `durationFast` 80, `duration` 120, `durationLayout` 160, `durationSlow` 240 ms (0 with motion reduced), `easing` OutCubic, `springFrequency` 0 (no spring), `springDamping` 1, `pressTravel` 0, `hoverReveal` true, `hoverFadeIn`, `caretStyle`, `knobDrag`, `drawIn` |

## Colours: one palette per mode

Define light and dark palettes with the same `Colors` roles.

| Group | Roles |
|---|---|
| Surfaces | `canvas`, `surface`, `raised`, `control`, `controlHover`, `controlFill`, `border`, `controlBorder`, `panelOutline`, `shadow`, `well` |
| Depth | `highlight` (light, from the top left), `lowlight` (shade, to the bottom right): the halves of a soft shadow pair |
| Text | `text`, `textSecondary`, `textTertiary` |
| Meaning | `accent`, `accentInk`, `driven`, `error`, `warning`, `success` (done, saved, connected), `danger`, `dangerInk` |
| Derived | `accent2` (the accent gradient's far end), `selection`, `textSelection`, `rowHover`, `focus`, `fillInk`, `scrim` (what the window is dimmed with behind a modal popup: `canvas` at 60%): computed from the others until set |
| Mode | `dark`: whether this is the dark palette |

Every role has a change signal of its own, and a derived role changes with the one it follows. So a role can be bound to a colour that keeps changing, such as one the user is dragging: only what reads it is updated.

A Look that wants roles of its own can subclass `Colors` in its module and read them from `look.tokens` (the spec's palette object); `look.palette` holds the shared roles with overrides applied.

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
| `panelDivider` | The 1 px line where panels of the same colour touch (`gap: 0`) | |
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

## Your own kinds of part

An application's own components can have kinds of part that Quilt doesn't: a play button, a badge, a track row. Give the theme a `PartStyle` with a `name`, declared directly inside its Look, and give the `Part` the same `name`:

```qml
Look {
    id: look
    primaryButton: PartStyle { rest { fill: look.palette.accent; ink: look.palette.accentInk } }
    PartStyle {
        name: "playButton"
        base: look.primaryButton            // start from the primary button
        radius: 999                         // a circle
        rest.fill2: look.palette.accent2    // a gradient
        hovered.scale: 1.06
        pressed.scale: 0.93
    }
}
```

```qml
Part {
    kind: Part.PrimaryButton                // what it is, for themes without a "playButton"
    name: "playButton"
    hovered: mouse.containsMouse
    pressed: mouse.pressed
}
```

A Part with a `name` draws with the Look's style of that name. Where the Look has none (another theme, or a scope with its own spec), it draws as its `kind`, so a component never draws nothing under a theme that doesn't know it. `kind` also gives the part its default radius and height. Changing the name, renaming the style or editing it restyles the parts at once. Two styles with one name: the first is used.

A named style takes nothing from its `kind` by itself. Set `base` for that, as above; a style without a `base` starts from nothing, as the badge in [tst_primitives.qml](../../tests/tst_primitives.qml) does.

Quilt's own `Button`, `IconButton`, `TextField`, `TextArea`, `ComboBox`, `MenuItem` and `ToolTip` (and `Tip`) take a `styleName`, passed to the `name` of the part they are drawn on, so a stock control can have a look of its own without being wrapped:

```qml
PartStyle {
    name: "dangerButton"
    base: look.button
    rest { fill: look.palette.danger; ink: look.palette.dangerInk }
}
```

```qml
Button { text: "Delete"; styleName: "dangerButton" }   // a button where the theme has no "dangerButton"
```

Where the style is found, the part draws with it, and the text and glyphs of a button, menu item or tooltip take its `ink` (a field's text keeps the palette's colours). Where it isn't, the control looks as it does without one. Controls drawn on several parts (sliders, switches, checkboxes, segmented buttons, scroll bars) have no `styleName`: build your own from parts.

## Text styles

A `TextStyle` is a paragraph style: a name for a font and a colour. A `Label` with a `textStyle` takes its font and colour from the Look's style of that name:

```qml
Label { text: "Recent files"; textStyle: "title" }
Label { text: "3 items"; textStyle: "caption" }
```

Every Look has four, made from the theme's `type` and palette, so text that uses them looks right under any theme:

| Name | Font | Colour |
|---|---|---|
| `body` | `fontFamily`, `fontSize`, `fontWeight` | `text` |
| `secondary` | as `body` | `textSecondary` |
| `caption` | `fontFamily`, `fontSizeSmall`, `fontWeight` | `textSecondary` |
| `title` | `fontFamilyTitle`, `fontSizeTitle`, `fontWeightStrong`, `titleLetterSpacing`, `titleCapitalization` | `text` |

A theme redefines them, or adds its own, by declaring `TextStyle`s directly inside its Look:

```qml
Look {
    id: look
    TextStyle { name: "title"; size: 20 }                   // the rest as the standard title
    TextStyle { name: "heading"; size: 15; weight: Font.DemiBold; color: look.palette.accent }
}
```

A `TextStyle` has `name`, `family`, `size` (pixels), `weight`, `italic`, `letterSpacing`, `capitalization` and `color`. What one leaves unset comes from the standard style of the same name, or from `body` for a name of your own. Two styles with one name: the first is used.

A disabled label is still drawn in `textTertiary`. A label whose `textStyle` the Look doesn't have looks as it does without one: the theme's font, in `text` (or `textSecondary` when `dim`). Editing a style or renaming it changes the labels that use it at once. `look.textStyles` holds every style by name, for text that isn't a `Label`: `font.pixelSize: ThemeScope.instance.look.textStyles.caption.size`.

## Your own icons

A theme redraws Quilt's glyphs, and adds its own, in `Typography.icons`: a map from name to drawing. `Icon { name: "close" }` then draws the theme's close, and `Icon { name: "waveform" }` a glyph only this theme has (under another theme, it draws nothing). `Icon.names` lists them all.

A drawing is SVG path data, as Quilt's own glyphs are, or SVG markup: the inside of an `<svg>` element, as icon editors export it.

```qml
type {
    iconGrid: 24                    // the theme's glyphs are drawn on 24 x 24
    icons: ({
        "close": "M6 6l12 12M18 6 6 18",
        "record": '<circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="4" fill="currentColor" stroke="none"/>',
        "card": '<rect x="3" y="5" width="18" height="14" rx="3"/>'
    })
}
```

- **Shapes.** Markup may hold `path`, `circle`, `ellipse`, `rect` (rounded with `rx` and `ry`), `line`, `polyline` and `polygon`, side by side; no groups.
- **Stroke and fill.** Each shape is stroked unless it says `stroke="none"`, and filled where it says `fill="currentColor"`. Both are drawn in the icon's `color`, with the theme's stroke (`iconStrokeWidth`, `iconCap`, `iconJoin`).
- **The grid.** `iconGrid` (12 by default) is the size of the box a theme's glyphs are drawn in. An Icon scales its glyph from that grid to its `size`; Quilt's own glyphs stay on 12, so a theme that redraws only some of them gets the rest at the right size. `iconStrokeWidth` is in units of a 12-unit grid whatever the glyph's grid: 1.3 is the same weight of line on a glyph drawn on 24.
- **Once.** Each glyph is turned into one stroked path and one filled path the first time it is drawn, and kept; every Icon that draws it shares them.
- **Refused.** Anything Quilt can't draw in one colour is refused, with a warning that names the glyph: a colour of its own (`stroke="#f00"`), a transform, a gradient, a `<g>`, text. Where the theme redraws one of Quilt's names, Quilt's own is drawn instead; a name of its own draws nothing.

An Icon's own `path` is path data on a 12-unit grid, whatever the theme's.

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
