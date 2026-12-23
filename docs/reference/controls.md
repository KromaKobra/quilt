# Controls API

[Documentation](../README.md) · [Guide](../controls.md)

- **Editing** — [Shared by every value control](#shared-by-every-value-control) · [Param, Expression, Clipboard](#param-expression-clipboard) · [Typed input and expressions](#typed-input-and-expressions)
- **Numbers and values** — [NumberField](#numberfield) · [Slider](#slider) · [VectorField](#vectorfield) · [ColorField](#colorfield) · [Knob](#knob) · [DateField](#datefield)
- **Text and choices** — [TextField](#textfield) · [TextArea](#textarea) · [CheckBox and Switch](#checkbox-and-switch) · [SegmentedButton](#segmentedbutton) · [ComboBox](#combobox)
- **Property grid** — [Inspector](#inspector) · [Section](#section) · [PropertyRow](#propertyrow)
- **General controls** — [Button and IconButton](#button-and-iconbutton) · [ScrollBar, ProgressBar, BusyIndicator, Label](#scrollbar-progressbar-busyindicator-label) · [ApplicationWindow, TitleBar, MenuBar](#applicationwindow-titlebar-menubar)

Properties marked *ro* are read-only. Every value control also has the [shared members](#shared-by-every-value-control).

## Shared by every value control

`NumberField`, `TextField`, `TextArea`, `CheckBox`, `Switch`, `SegmentedButton`, `ComboBox`, `Slider`, `VectorField`, `ColorField`, `Knob`, `DateField`.

| Property | Type | Default | |
|---|---|---|---|
| `param` | `var` | `null` | A [parameter object](../controls.md#parameter-objects); replaces the five below |
| `defaultValue` | `var` | undefined | Enables the modified marker and `reset()` |
| `paramState` | `int` | `Param.Normal` | `Param.Normal`, `Param.Driven`, `Param.Mixed`, `Param.Invalid` |
| `expression` | `string` | | What editing shows while driven |
| `message` | `string` | | Tooltip: what drives the value, or why it is invalid |
| `readOnly` | `bool` | `false` | Display without editing |
| `acceptsExpressions` | `bool` | `false` | Typing `=…` emits `expressionEdited` (without a `param`) |
| `modified` | `bool` *ro* | | Differs from `defaultValue` |

| Signal | |
|---|---|
| `editStarted()` | A transaction began |
| `edited(value)` | The value changed during it |
| `editFinished(bool committed)` | It ended; `false` when cancelled |
| `expressionEdited(string text)` | The user entered an expression; `""` removes it |

| Method | |
|---|---|
| `reset()` | Back to `defaultValue`, as one edit |
| `setExpression(text)` | Hands an expression to the application, as one edit |
| `activate()` | The control's main action: what clicking its row label does |
| `copyText()`, `pasteText(text)` | The value as text, and back; used by the row menu and Ctrl+C / Ctrl+V |

## NumberField

Edits an int or a float. Also the inspector's slider (`from`/`to`) and stepper (`steppers`).

| Property | Type | Default | |
|---|---|---|---|
| `value` | `real` | `0` | |
| `integer` | `bool` | `false` | Whole numbers only |
| `from`, `to` | `real` | ±∞ | The soft range: what the fill shows and a drag covers. Both set: a slider |
| `minimum`, `maximum` | `real` | ±∞ | Hard limits: what the value can ever be |
| `step` | `real` | 1 (int), 1% of the range, or 0.1 | One arrow-key step; a drag lands on multiples of it |
| `wrap` | `bool` | `false` | Go round from `to` back to `from` (angles) |
| `logarithmic` | `bool` | `false` | Spread a ranged field logarithmically (needs `from > 0`) |
| `live` | `bool` | `true` | `false`: one `edited` at the end of a drag |
| `decimals` | `int` | 0 (int) or 3 | At most this many shown; trailing zeros dropped |
| `displayScale` | `real` | `1` | Shown and typed as `value × displayScale` (100 for a percentage) |
| `suffix` | `string` | | `"°"`, `" px"`, `"%"`: shown dimmed, never part of the edit text |
| `lead` | `string` | | A short dim label inside the field, e.g. `"X"` |
| `steppers` | `bool` | `false` | − and + buttons; holding repeats |
| `flat` | `bool` | `false` | No fill or ring; for use inside another control |
| `scrubbable` | `bool` | `true` | Dragging changes the value |
| `units` | `var` | `{}` | `{ cm: 0.01 }`: what a unit after a number multiplies by |
| `resolver` | `function(name)` | `null` | The value of a name used in typed arithmetic |
| `textFromValue` | `function(value)` | `null` | Your own display text |
| `valueFromText` | `function(text)` | `null` | Your own parser; return `NaN` to reject |
| `listHandler` | `function(numbers)` | `null` | Takes over when a list such as `1, 2, 3` is typed |
| `ranged`, `editing`, `scrubbing`, `focused`, `canScrub` | `bool` *ro* | | |
| `position` | `real` *ro* | | 0..1 along the soft range |
| `displayText` | `string` *ro* | | What is shown, without the suffix |

Methods: `increase()`, `decrease()`, `stepBy(n, modifiers)`, `beginEdit([replacement])`, `commitEdit()` (false when the text is refused), `cancelEdit()`, `scrubBegin()`, `scrubBy(dx, modifiers)`, `scrubEnd(commit)`.

Keys: Up/Down step (Shift ×10, Ctrl ×0.1), PageUp/PageDown ×10, Home/End the ends of the range, Enter or F2 edits, typing replaces, Backspace clears, Esc cancels a drag or a run of steps, Ctrl+C / Ctrl+V.

## TextField

Qt's `TextField`, plus:

| Property | Type | Default | |
|---|---|---|---|
| `live` | `bool` | `false` | Report every keystroke instead of the result |
| `elide` | `int` | `Text.ElideRight` | How text that doesn't fit is cut while idle; `ElideMiddle` for paths |
| `search` | `bool` | `false` | A leading glyph and a clear button |
| `flat` | `bool` | `false` | No fill or ring |
| `styleName` | `string` | | A field style of the theme's own ([named part style](style.md#your-own-kinds-of-part)); a theme without it draws the usual field |

Enter or clicking away applies; Esc restores. A `validator` that refuses the text shows the invalid ring; text that can't be accepted is dropped when focus leaves.

## TextArea

| Property | Type | Default | |
|---|---|---|---|
| `text`, `placeholderText`, `readOnly`, `wrapMode` | | | As Qt's |
| `minimumLines`, `maximumLines` | `int` | `3`, `8` | It grows between these, then scrolls |
| `live` | `bool` | `false` | |
| `editing` | `bool` *ro* | | |
| `styleName` | `string` | | As TextField's |

Enter adds a line; Ctrl+Enter or clicking away applies; Esc restores. The wheel scrolls its text only while it has focus.

## CheckBox and Switch

Qt's `CheckBox` and `Switch` (`checked`, `text`, …). A click is one complete edit. A mixed checkbox shows a dash; clicking it turns the value on. Use a `Switch` for turning a feature or a section on, a `CheckBox` for a property.

## SegmentedButton

| Property | Type | Default | |
|---|---|---|---|
| `model` | `var` | `[]` | Strings, or `{ text, value, icon, tip, enabled }` (value defaults to text) |
| `value` | `var` | | The chosen option's value; an array of them when not exclusive |
| `exclusive` | `bool` | `true` | `false`: a row of independent toggles |
| `count`, `currentIndex` | `int` *ro* | | |

Methods: `isOn(index)`, `choose(index)`. Left/Right move the choice (Space toggles when not exclusive).

## ComboBox

Qt's `ComboBox`, plus:

| Property | Type | Default | |
|---|---|---|---|
| `value` | `var` | | The chosen option's value (its `valueRole`, or its text). Leave unset to work with `currentIndex` |
| `filterThreshold` | `int` | `12` | With more options than this, typing in the open list filters it |
| `filterable` | `bool` *ro* | | |
| `filterText` | `string` *ro* | | |
| `styleName` | `string` | | As TextField's |

Options are strings, or objects `{ text, value, icon, color, enabled }` (no `textRole`/`valueRole` needed). `icon` is an Icon name, `color` shows a chip, `enabled: false` greys an option out, and `{ separator: true }` draws a line. The arrow keys skip what can't be chosen. In the open list, Enter or Space chooses the highlighted option; the first Esc clears a filter and the next closes the list.

## Slider

The classic track and thumb, for use outside an inspector.

| Property | Type | Default | |
|---|---|---|---|
| `value`, `from`, `to` | `real` | `0`, `0`, `1` | |
| `stepSize` | `real` | `0` | `0`: continuous |
| `orientation` | `int` | `Qt.Horizontal` | |
| `live` | `bool` | `true` | |
| `horizontal`, `pressed` | `bool` *ro* | | |
| `position` | `real` *ro* | | |

Signal `moved()`. Methods `increase()`, `decrease()`, `valueAt(fraction)`. With a `defaultValue` the track shows a tick and the thumb snaps to it (Ctrl passes freely).

## VectorField

| Property | Type | Default | |
|---|---|---|---|
| `value` | `var` | `[0, 0, 0]` | An array, `vector2d`/`3d`/`4d`, `point`, `size` or `rect`; edits come back as the same kind |
| `labels` | `var` | X Y Z W (W H for a size) | |
| `linkable`, `linked` | `bool` | `false` | A chain toggle; while linked, components scale together |
| `componentStates` | `var` | | A `Param` state for each component |
| `integer`, `from`, `to`, `minimum`, `maximum`, `step`, `decimals`, `displayScale`, `suffix`, `live` | | | Passed to every component |
| `count` | `int` *ro* | | |

Pasting or typing `1, 2, 3` into any component fills them all. The components stack when the row is too narrow.

## ColorField

| Property | Type | Default | |
|---|---|---|---|
| `value` | `color` | `"#000000"` | |
| `alpha` | `bool` | `true` | Show and edit opacity |
| `swatches` | `var` | `[]` | Your palette, offered in the picker beside the recent colours |
| `live` | `bool` | `true` | |
| `pickerOpen` | `bool` *ro* | | |

Method `openPicker()`. The hex field takes `#fff`, `fff`, `rrggbbaa`, `rgb(…)`, `rgba(…)` and colour names. One visit to the picker is one edit: Esc restores the colour it opened with; Enter or a click outside keeps the new one. The picker keeps hue and saturation through black, white and grey.

## Knob

| Property | Type | Default | |
|---|---|---|---|
| `value`, `from`, `to` | `real` | `0`, `0`, `1` | |
| `step` | `real` | 1% of the range | |
| `logarithmic` | `bool` | `false` | Needs `from > 0` |
| `decimals` | `int` | `2` | |
| `displayScale`, `suffix` | | `1`, `""` | |
| `text` | `string` | | The caption; the value replaces it while hovered or dragged |
| `bipolar` | `bool` | `false` | Draw the arc from the middle (pan) |
| `valueVisible` | `bool` | `false` | Always show the value |
| `size` | `real` | `32` | Dial diameter |
| `live` | `bool` | `true` | |
| `pressed` | `bool` *ro* | | |
| `position` | `real` *ro* | | |
| `displayText` | `string` *ro* | | |

Drag up for more (200 px covers the range). Click to type a value.

## DateField

| Property | Type | Default | |
|---|---|---|---|
| `value` | `date` | now | |
| `mode` | `string` | `"date"` | `"date"`, `"time"` or `"datetime"` |
| `seconds` | `bool` | `false` | Show seconds |
| `minimum`, `maximum` | `var` | | Optional limits |
| `live` | `bool` | `true` | |
| `calendarOpen` | `bool` *ro* | | |
| `displayText` | `string` *ro* | | |

Method `openCalendar()`. Each segment works like a small number field: click it, type digits (the selection moves on when it is full), Up/Down, or drag sideways. Stepping carries into the next segment, and the day is kept within the month. Space opens the month grid.

## Inspector

| Property | Type | Default | |
|---|---|---|---|
| *(default)* `content` | | | Sections and rows |
| `model` | `var` | `null` | Parameter objects to build rows from ([generated inspector](../controls.md#a-generated-inspector)) |
| `delegates` | `var` | `{}` | `{ typeName: Component }` |
| `labelWidth` | `real` | 38% of the width, 80–200 px | Follows the width until the user drags the divider |
| `maximumFieldWidth` | `real` | `280` | |
| `stackBelow` | `real` | `200` | Narrower than this, labels go above controls |
| `filter` | `string` | | Show only rows whose label contains it |
| `searchable` | `bool` | `false` | A field above the rows that sets `filter` |
| `emptyText` | `string` | | Shown when there are no rows |
| `background` | `color` | the theme's `surface` | What the inspector sits on, for the scroll fades |
| `stacked` | `bool` *ro* | | |
| `count` | `int` *ro* | | Generated rows |
| `contentY`, `contentHeight` | `real` *ro* | | |

Method `reveal(item)`: scrolls an item inside into view.

## Section

| Property | Type | Default | |
|---|---|---|---|
| `title` | `string` | | |
| `expanded` | `bool` | `true` | |
| `key` | `string` | | Remember `expanded` between runs under this name (QtCore `Settings`, category `QuiltSections`) |
| *(default)* `content` | | | Rows, and at most one level of subsections |
| `accessory` | | | Items at the right of the header, e.g. a `Switch` |
| `contentEnabled` | `bool` | `true` | `false` dims the rows and blocks input |
| `divider` | `bool` | `true` | The hairline beneath |
| `hasModified` | `bool` *ro* | | A row inside differs from its default |

Method `toggle()`.

## PropertyRow

| Property | Type | Default | |
|---|---|---|---|
| `label` | `string` | | Also the control's accessible name |
| `description` | `string` | | Tooltip on the label |
| *(default)* `content` | | | The control: any item |
| `fill` | `var` | the control's `fillsRow` | Stretch the control to the column |
| `menu` | `var` | `[]` | Extra row-menu items: `{ text, enabled, triggered() }` |
| `control` | `Item` *ro* | | The first item in the row (or what its `Loader` loaded) |
| `modified`, `stacked` | `bool` *ro* | | |

## Button and IconButton

`Button` is Qt's `Button` plus `primary` (the one main action of a view, in the accent colour) and `iconName`. `IconButton` is a square `AbstractButton` with `iconName` or `iconPath`, `tip` (always give one), and `color` for the glyph at rest. Checkable buttons follow their binding after a click, like checkable actions.

Both take `styleName`: a button style of the theme's own, a [named part style](style.md#your-own-kinds-of-part) such as `"dangerButton"`. The button draws with it, and its label and glyph take the style's `ink`; under a theme without it, the button looks as it does without one.

## ScrollBar, ProgressBar, BusyIndicator, Label

Qt's APIs. `ScrollBar` is an overlay, hidden at rest, with a thumb never shorter than 24 px; `policy: ScrollBar.AlwaysOn` keeps it shown. `ProgressBar` eases between values and has an indeterminate mode, animated on the render thread. `BusyIndicator` adds `delay` (400 ms before it appears), `color`, and `showing` *ro*; once shown it stays at least 300 ms. `Label` adds `dim` for the secondary text colour, and `textStyle`: the name of one of the theme's [text styles](style.md#text-styles) (`body`, `secondary`, `caption`, `title`, or the theme's own), which sets its font and colour. Disabled, a label is drawn in `textTertiary` whatever its style.

## ApplicationWindow, TitleBar, MenuBar

`ApplicationWindow` is Qt's, plus `frameless`. It sets the canvas colour, the theme's font and a matching palette, for Qt's own controls. In that palette an accent that keeps changing, such as one being dragged, arrives once it has settled.

A frameless window with a `TitleBar` has the theme's `windowRadius` for corners, and square ones while maximized. This needs the window's `color` left alone: it is transparent, so that the corners can be, and the background fills the rest. Setting an opaque `color` gives square corners.

| `TitleBar` property | Type | Default | |
|---|---|---|---|
| *(default)* `menus` | | | `Menu`s |
| `title` | `string` | the window's title when frameless, else `""` | |
| `icon` | `url` | | A small image at the far left |
| `leading`, `trailing` | | | Your items, after the menus / before the window buttons |
| `color` | `color` | the theme's title bar (`Part.TitleBar`) | |
| `windowButtons` | `bool` | `frameless` | Minimize, maximize, close |
| `buttonsOnLeft` | `bool` | on macOS | |
| `resizeMargin` | `real` | `5` | Width of the resize edges of a frameless window |
| `window` | *ro* | | |
| `frameless`, `maximized` | `bool` *ro* | | |

Method `toggleMaximized()`. `MenuBar` and `MenuBarItem` are Qt's, themed; use them for a menu bar outside the title bar.

## Param, Expression, Clipboard

- `Param.Normal`, `Param.Driven`, `Param.Mixed`, `Param.Invalid`: the states.
- `Expression.evaluate(text, { resolve, units, current })` returns `{ ok, value, error }`. `Expression.parse(text)` returns `{ ok, ast, refs, error }` to evaluate many times with `Expression.run(ast, { resolve, units })`. `Expression.list(text)` reads `"1, 2, 3"` as `[1, 2, 3]`, or returns `null`.
- `Clipboard.copy(text)` and `Clipboard.paste()`: plain-text clipboard access from QML.

## Typed input and expressions

What a number field accepts:

| Typed | Result |
|---|---|
| `12.5`, `1,5` | The number (a lone comma is a decimal separator) |
| `2*pi`, `(120+48)/2`, `sqrt(2)`, `2^10` | The arithmetic |
| `+=10`, `-=5`, `*=2`, `/=2` | Applied to the current value |
| `45°`, `12 px` | The field's own suffix is accepted and ignored |
| `5cm` | 0.05, with `units: ({ cm: 0.01, mm: 0.001 })` on a field measured in metres |
| `2.7` in an `integer` field, a value past `minimum`/`maximum` | Corrected, and the field flashes once to say so |
| `=cube.width/2` | An expression, when the control accepts them |
| `1, 2, 3` in a vector component | Fills every component |
| Anything else | The field stays in editing with a red ring and the reason in a tooltip. Esc or clicking away restores the old value |

The language: numbers (`12`, `.5`, `1e-3`), `+ - * / % ^`, comparisons, `&& || !`, `cond ? a : b`, the constants `pi`, `tau`, `e`, `true`, `false`, and the functions `abs sign sqrt round floor ceil trunc exp ln log log2 sin cos tan asin acos atan atan2 rad deg pow mod min max clamp lerp step smoothstep if`. A number directly followed by a name multiplies by it (`2pi`, `90deg` with a `deg` unit).

The same evaluator is available to your code through the `Expression` singleton:

```qml
Expression.evaluate("w / 2", { resolve: name => vars[name] }).value
```

For your own parsing, give a `NumberField` a `valueFromText` (return `NaN` to reject) and `textFromValue`, and a `resolver` function to give names a meaning in its arithmetic.
