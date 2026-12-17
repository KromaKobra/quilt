# Controls and inspectors

[Documentation](README.md) · [Controls API](reference/controls.md) · [Parameter API](reference/parameters.md)

Import `Quilt.Controls` in a [themed window](getting-started.md#first-window).
If you also import Qt Quick Controls, use `import Quilt.Controls as Q` and
qualify names such as `Q.Button` and `Q.Inspector`.

## Bind edits to your model

Bind the field to the model and write changes back in `onEdited`.
The field reads the result after each edit, including any rounding or limits
your model applies. The [C++ example](../examples/cpp-host/) uses the same
pattern with a QObject.

```qml
Inspector {
    anchors.fill: parent
    Section {
        title: "Shape"
        PropertyRow {
            label: "Width"
            NumberField {
                value: shape.width
                from: 10
                to: 400
                onEdited: v => shape.width = Math.round(v)
            }
        }
    }
}
```

## Undo

| Signal | When |
|---|---|
| `editStarted()` | The first moment a gesture changes the value: a drag passes its threshold, a key is typed, a dropdown option is chosen |
| `edited(value)` | Each time the in-progress value changes. With `live: false`, once, at the end |
| `editFinished(committed)` | Exactly once per `editStarted`. `committed` is false when the user cancelled |

Connect the three transaction signals to your undo stack. A whole drag, however many values it passes through, becomes one step:

```qml
NumberField {
    value: shape.width
    onEditStarted: undo.begin("Change width")
    onEdited: v => shape.width = v
    onEditFinished: committed => committed ? undo.commit() : undo.rollback()
}
```

On cancellation the field emits `edited(startValue)` before `editFinished(false)`.
With a parameter object, implement `beginEdit()` and `endEdit(committed)` once
on the object. See the undo history in [sandbox.qml](../examples/sandbox.qml).

## Parameter states

Set state properties directly or supply a [parameter object](#parameter-objects).

```qml
NumberField { value: 1.5; defaultValue: 1 }                                 // modified: a dot in the row's gutter
NumberField { value: w / 2; paramState: Param.Driven; expression: "width / 2"; message: "Follows Width" }
NumberField { paramState: Param.Mixed }                                     // a multiple selection that differs
NumberField { value: 2; paramState: Param.Invalid; message: "Missing ')'" }
NumberField { value: 3.14; readOnly: true }                                 // no fill: can't be edited
```

| State | Looks like | Behaves like |
|---|---|---|
| Modified (`defaultValue` set and different) | An accent dot left of the label | Clicking the dot resets. So does `reset()` and the row menu |
| `Param.Driven` | Violet value with an `ƒ` badge | Can't be dragged or stepped. Clicking shows the `expression` for editing. Typing a plain number replaces it |
| `Param.Mixed` | The word "Mixed" (a dash in a checkbox) | Can't be dragged. Typing a value sets it on everything |
| `Param.Invalid` | A red ring, the last good value dimmed | `message` explains why, in the tooltip |
| `readOnly` | The value with no field fill | Text can still be selected and copied |
| `enabled: false` | The control at reduced opacity | Skipped by Tab |

`message` is the tooltip: what drives the value, or why it is invalid. With `acceptsExpressions: true`, typing `=` followed by an expression emits `expressionEdited(text)` (without the `=`) instead of `edited`, and `""` means "remove the expression".

## Parameter objects

If your model exposes each value as an object, pass it to the control through `param`.

```qml
PropertyRow { label: "Width"; NumberField { param: shape.params.width } }
```

A *parameter object* is anything with the members below: a QML `QtObject`, a C++ `QObject`, a Python object. It is duck-typed: there is no base class and nothing to register. Only `value` and `setValue` are required; each optional member switches on one feature.

| Member | Required | Enables |
|---|---|---|
| `value` | Yes | Display. Always the current, evaluated value |
| `setValue(v)` | Yes | Editing |
| `beginEdit()`, `endEdit(committed)` | | Undo grouping |
| `defaultValue` | | The modified marker and reset |
| `reset()` | | Your own reset (otherwise `setValue(defaultValue)`) |
| `state` | | `Param.Normal`, `Driven`, `Mixed` or `Invalid` |
| `expression` | | The text shown when the user edits a driven value |
| `setExpression(text)` | | Typing `=…`, Paste as Link, Remove Expression |
| `message` | | Tooltip text |
| `reference` | | Copy Reference: the name other expressions use for it |
| `readOnly` | | Display without editing |

When `param` is set, it replaces the control's own `value`, `defaultValue`, `paramState`, `expression`, `message` and `readOnly`.

## A generated inspector

Give the inspector a list of parameter objects and it builds the rows: one per parameter, grouped into sections by `group`, with a control chosen from `type`.

```qml
Inspector {
    model: selection.parameters                     // a JS array, a list of QObjects, a ListModel or a C++ item model
    delegates: ({ "curve": curveEditor })           // your own control for your own type
}
```

Each parameter describes itself with these members, beyond the adapter's:

| Member | |
|---|---|
| `label` (or `name`) | The row label |
| `group` | The section it goes in. Parameters without one come first, outside any section |
| `type` | Picks the control (table below). Without a type, the value decides: a boolean is a checkbox, a string a text field, anything else a number field |
| `control` | Asks for a specific control for its type: `"slider"`, `"segmented"`, `"switch"`, `"textarea"` |
| `description` | Tooltip on the label |
| hints | `from`, `to`, `minimum`, `maximum`, `step`, `stepSize`, `decimals`, `integer`, `suffix`, `displayScale`, `wrap`, `logarithmic`, `steppers`, `units`, `exclusive`, `alpha`, `swatches`, `labels`, `linkable`, `mode`, `seconds`, `placeholderText`, `minimumLines`, `maximumLines`, `live`, `options`. Either as members of the parameter, or gathered in one `hints` object |

| `type` / `control` | Control |
|---|---|
| `number`, `float`, `angle`, … (anything else) | `NumberField` |
| `int` | `NumberField` with `integer: true` |
| `bool` | `CheckBox` |
| `switch` | `Switch` |
| `string`, `text` | `TextField` |
| `textarea`, `multiline` | `TextArea` |
| `enum`, `options` | `ComboBox`, with `options` as its model |
| `segmented` | `SegmentedButton`, with `options` as its model |
| `slider` | `Slider` |
| `color` | `ColorField` |
| `vector` | `VectorField` |
| `date`, `time`, `datetime` | `DateField` in that mode |

**Your own types.** `delegates` maps a type (or `control`) name to a `Component`. Its root receives the parameter in a `param` property, plus any hint whose name matches one of its properties:

```qml
Component {
    id: curveEditor
    CurveField { property var param; height: 3 * Theme.metrics.rowHeight }
}
```

**Item models.** A row of a `ListModel` or C++ model either carries a whole parameter object in a role named `parameter`, or is described by roles named like the members above (`value`, `label`, `type`, `group`, `from`, …). An edit writes the `value` role; typing `=…` writes the `expression` role when the model has one.

## Quilt.Params: linking and expressions

`Quilt.Params` is a small reference engine for applications that don't have their own: values, defaults, expressions that refer to other values, and undo hooks. Applications with their own engine connect it through the adapter instead; nothing in `Quilt.Controls` depends on this module.

```qml
import Quilt.Params

ParameterSet {
    id: params

    Parameter { name: "cube.width"; label: "Width"; group: "Size"; value: 100; defaultValue: 100; suffix: " px" }
    Parameter { name: "cube.height"; label: "Height"; group: "Size"; value: 50; expression: "width / 2" }   // follows cube.width
    Parameter { name: "card.angle"; label: "Angle"; from: 0; to: 360; suffix: "°"; expression: "cube.width * 0.9" }

    onEditStarted: parameter => undo.begin()
    onEditFinished: (parameter, committed) => undo.end(committed)
}

Inspector { model: params.list("cube.") }
```

- **Names** may contain dots. Inside an expression, a bare name is first looked up next to the parameter (`cube.height` sees `cube.width` as `width`), then from the top. A component of a vector, size or colour is read as `cube.position.x`.
- **Evaluation** happens when something changes, on the UI thread: only what depends on the change is re-evaluated, in dependency order.
- **Cycles** are refused when they are entered. The parameter becomes `Invalid`, keeps its last good value, and says "Circular reference". It recovers by itself when the cycle is broken.
- **Linking from the UI.** Type `=cube.width * 2` into any field. Right-click › Copy Reference on one row, then Paste as Link on another. Typing a plain number into a driven field replaces the expression with that number; Remove Expression keeps the current value.
- **Saving and undo.** `save()` returns every value and expression as plain data (JSON-safe, colours and vectors included); `restore(state)` puts it back and re-evaluates. That is all an undo stack needs: see `history` in [sandbox.qml](../examples/sandbox.qml).
- **Size.** It is meant for interactive editing of hundreds or a few thousand values. It is not a per-frame animation evaluator or a constraint solver.
