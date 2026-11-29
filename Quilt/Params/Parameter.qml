import QtQuick
// Quilt.Controls provides Param (the state enum) used below.
import Quilt.Controls

// One value of your application, described so that an inspector can show
// it and so that it can follow other values through an expression.
//
//     Parameter { name: "cube.width"; label: "Width"; value: 100; defaultValue: 100; suffix: " px" }
//     Parameter { name: "cube.height"; label: "Height"; value: 50; expression: "width / 2" }
//
// Read `value`. It is the entered value, or the expression's result while
// an expression is set. Every Quilt control accepts one as `param:`, and
// Inspector { model: … } builds rows from a list of them.
//
// A Parameter is a *parameter object* in the sense of docs/controls-guide.md
// §6: it has the members controls look for (value, setValue, defaultValue,
// state, expression, setExpression, message, reference, readOnly, beginEdit,
// endEdit). The evaluating is done by its ParameterSet, not here: when its
// value or expression changes, it tells the set (_valueChanged,
// _expressionChanged), and the set updates every parameter that depends on it.
QtObject {
    id: parameter

    // ---- what it is

    property string name                    // unique in its ParameterSet; what expressions call it
    // The label defaults to the last part of the name: "cube.width" -> "width".
    property string label: name.split(".").pop()
    property string type                    // number, int, bool, string, enum, color, vector, date, …
    property string group                   // the inspector section it belongs to
    property string description             // tooltip on its row
    property string control                 // ask for a specific control: slider, segmented, switch, …

    // ---- its value

    // The current value. While an expression is set, the set writes the
    // expression's result here.
    property var value: 0
    property var defaultValue               // enables the modified marker and Reset to Default
    property string expression              // "" when the value is not driven
    property bool readOnly: false           // controls show it but don't let the user change it

    // The state controls show (see Quilt/Controls/Param.qml): invalid when the
    // last expression failed, driven while an expression is set.
    readonly property int state: _error !== "" ? Param.Invalid
                               : expression !== "" ? Param.Driven : Param.Normal
    // The tooltip: the error, or "= expression".
    readonly property string message: _error !== "" ? _error
                                    : expression !== "" ? "= " + expression : ""
    readonly property string reference: name    // what "Copy Reference" copies

    // ---- hints for its control; leave unset to take the control's defaults
    // Each is copied by a generated Inspector onto the control of the same
    // property name (see Inspector._applyHints). `var` so that "unset"
    // (undefined) can be told apart from 0 or false.

    property var from                       // numbers: NumberField, Slider, VectorField
    property var to
    property var minimum
    property var maximum
    property var step
    property var stepSize
    property var decimals
    property var integer
    property var suffix
    property var displayScale
    property var wrap
    property var logarithmic
    property var steppers
    property var units
    property var live
    property var options                    // an enum: the ComboBox / SegmentedButton model
    property var exclusive
    property var alpha                      // a colour
    property var swatches
    property var labels                     // a vector
    property var linkable
    property var mode                       // a date: "date", "time" or "datetime"
    property var seconds
    property var placeholderText            // text
    property var minimumLines
    property var maximumLines

    // The ParameterSet this belongs to; set by the set.
    property var parameterSet: null

    signal edited(var value)                // the user changed it (through a control)

    // ---- what controls call

    // Sets a plain value. This replaces an expression, if there was one.
    // (What a control calls when the user edits the value.)
    function setValue(v) {
        if (readOnly)
            return;
        // _settingValue stops onValueChanged (below) from notifying the set twice.
        _settingValue = true;
        if (expression !== "")
            expression = "";
        _error = "";
        value = _coerce(v);
        _settingValue = false;
        if (parameterSet)
            parameterSet._valueChanged(parameter);
        edited(value);
    }

    // Makes the value follow an expression; "" goes back to a plain value.
    // The set reacts through onExpressionChanged below.
    function setExpression(text) {
        if (readOnly)
            return;
        expression = String(text).trim();
    }

    // Back to the default value, with no expression.
    function reset() {
        if (readOnly)
            return;
        _settingValue = true;
        expression = "";
        _error = "";
        if (defaultValue !== undefined)
            value = defaultValue;
        _settingValue = false;
        if (parameterSet)
            parameterSet._valueChanged(parameter);
        edited(value);
    }

    // A control began / ended an edit transaction: passed on to the set's
    // signals, where the application connects its undo stack.
    function beginEdit() {
        if (parameterSet)
            parameterSet.editStarted(parameter);
    }

    function endEdit(committed) {
        if (parameterSet)
            parameterSet.editFinished(parameter, committed !== false);
    }

    // ---- internals

    property string _error   // why the last expression failed, or ""
    property bool _settingValue: false   // true while setValue/reset write `value` themselves
    property bool _evaluating: false   // true while the set writes an expression's result

    // A number from an expression, as this parameter's kind of value: a bool
    // parameter gets true/false (non-zero is true), an int one a whole number.
    function _coerce(v) {
        if (type === "bool" || typeof value === "boolean")
            return typeof v === "number" ? v !== 0 : !!v;
        if (type === "int" || integer === true)
            return typeof v === "number" ? Math.round(v) : v;
        return v;
    }

    // The expression changed (from setExpression, or set directly): the set
    // re-parses it and re-evaluates.
    onExpressionChanged: {
        if (parameterSet)
            parameterSet._expressionChanged(parameter);
    }
    // The application may also write `value` directly (an animation, a tool).
    onValueChanged: {
        if (parameterSet && !_settingValue && !_evaluating)
            parameterSet._valueChanged(parameter);
    }
}
