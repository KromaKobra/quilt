# Quilt.Params API

[Documentation](../README.md) · [Guide](../controls.md)

[Parameter](#parameter) · [ParameterSet](#parameterset) · [MergedParameter](#mergedparameter)

## Parameter

| Property | Type | |
|---|---|---|
| `name` | `string` | Unique in its set; what expressions call it |
| `label` | `string` | Default: the last part of the name |
| `type`, `group`, `description`, `control` | `string` | For a generated inspector |
| `value` | `var` | The entered value, or the expression's result |
| `defaultValue` | `var` | |
| `expression` | `string` | `""` when not driven |
| `readOnly` | `bool` | |
| `state` | `int` *ro* | `Invalid` on an error, `Driven` with an expression, otherwise `Normal` |
| `message` | `string` *ro* | The error, or `= expression` |
| `reference` | `string` *ro* | The name |
| hints | `var` | `from`, `to`, `minimum`, `maximum`, `step`, `stepSize`, `decimals`, `integer`, `suffix`, `displayScale`, `wrap`, `logarithmic`, `steppers`, `units`, `live`, `options`, `exclusive`, `alpha`, `swatches`, `labels`, `linkable`, `mode`, `seconds`, `placeholderText`, `minimumLines`, `maximumLines` |
| `parameterSet` | `var` *ro* | Set by its set |

Signal `edited(value)`. Methods `setValue(v)` (replaces an expression), `setExpression(text)`, `reset()`, `beginEdit()`, `endEdit(committed)`. Your code may also assign `value` directly (an animation, a tool); dependants follow.

## ParameterSet

| Member | |
|---|---|
| *(default)* `parameters` | `list<Parameter>` |
| `count` | *ro* |
| `find(name)` | The parameter, or `null` |
| `list(prefix)` | The parameters whose name starts with `prefix`, in order |
| `add(parameter)`, `remove(parameter)` | At runtime. `add` returns `false` if the name is taken |
| `save()`, `restore(state)` | Every value and expression as plain data, and back |
| `editStarted(parameter)`, `editFinished(parameter, committed)` | Signals: hook your undo stack here |
| `changed(parameter)` | Signal: a value changed, for any reason |

## MergedParameter

`sources`: the parameters to merge (any objects with the adapter's members). It has the adapter's members and the first source's description and hints, reports `Param.Mixed` when the sources' values differ, and sends `setValue`, `setExpression` and `reset` to every source. Only the first source reports `beginEdit`/`endEdit`, so one edit is one undo step.
