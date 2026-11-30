pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import Quilt.Style
// Expr.js: Quilt's arithmetic parser, for typed text such as "2*pi".
import "Expr.js" as Expr

// Edits a number: drag it, type it, or step it.
//
//     NumberField { value: shape.width; suffix: " px"; onEdited: v => shape.width = v }
//     NumberField { value: shape.opacity; from: 0; to: 1; displayScale: 100; suffix: "%" }   // a slider
//     NumberField { value: mesh.segments; integer: true; minimum: 3; steppers: true }        // a stepper
//
// Drag horizontally to change the value (Shift x10, Ctrl x0.1, Esc cancels).
// Click to type; arithmetic such as 2*pi, (a+b)/2 and +=10 is evaluated.
// Up/Down and the wheel step a focused field. docs/controls.md has the rest.
//
// HOW IT IS BUILT. A T.Control (the plainest Qt Quick template: focus,
// padding, `background` and `contentItem` slots) holding:
//   - background: a FieldFrame (the field's fill, ring and slider fill);
//   - contentItem: the value as Text, and a TextInput shown only while typing;
//   - a MouseArea that turns a click into typing and a sideways drag into a
//     "scrub" (scrubBegin / scrubBy / scrubEnd);
//   - a WheelHandler and Keys.onPressed for stepping (stepBy);
//   - a ValueEdit (`edit`, at the bottom) through which every change goes,
//     so this control has the same edit transaction as every other one.
T.Control {
    id: control

    // The theme this control draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    // ---- the value

    // The number. Bind it to your data: `value: shape.width`.
    property real value: 0
    property bool integer: false   // whole numbers only

    // The soft range: what the fill bar shows and what a drag covers. Setting
    // both turns the field into a slider. Typing may go beyond it.
    property real from: Number.NEGATIVE_INFINITY
    property real to: Number.POSITIVE_INFINITY
    // The hard limits: what the value can ever be.
    property real minimum: Number.NEGATIVE_INFINITY
    property real maximum: Number.POSITIVE_INFINITY

    // One step (arrow keys; a drag lands on multiples of it): 1 for integers,
    // 1% of the range for a slider, otherwise 0.1.
    property real step: integer ? 1 : (ranged ? (to - from) / 100 : 0.1)
    property bool wrap: false               // go round from `to` back to `from` (angles)
    property bool logarithmic: false        // spread a ranged field logarithmically (needs from > 0)
    property bool live: true                // false: report only the final value of a drag

    // ---- how it is shown

    property int decimals: integer ? 0 : 3  // at most this many; trailing zeros are dropped
    property real displayScale: 1           // shown = value * displayScale (100 with a "%" suffix)
    property string suffix                  // "°", " px", "%": shown dimmed, never part of the edit text
    property string lead                    // a short dim label inside the field, e.g. "X"
    property bool steppers: false           // − and + buttons at the ends
    property bool flat: false               // no fill of its own; for use inside another control
    property bool scrubbable: true          // false: dragging doesn't change the value

    // ---- typed input

    property var units: ({})                // { cm: 0.01, mm: 0.001 }: "5cm" multiplies by the unit
    property var resolver: null             // function(name): the value of a name used in arithmetic
    property var textFromValue: null        // function(value): your own display text
    property var valueFromText: null        // function(text): your own parser; return NaN to reject
    property var listHandler: null          // function(numbers): takes over when a list is typed (VectorField)

    // ---- parameter state. See docs/controls.md.

    property var param: null                // a parameter object; replaces the properties below
    property var defaultValue               // enables the modified marker and reset()
    property int paramState: Param.Normal
    property string expression              // what editing shows while the value is driven
    property string message                 // tooltip: what drives the value, or why it is invalid
    property bool readOnly: false
    property bool acceptsExpressions: false // typing "=…" emits expressionEdited

    // ---- read-only state, for the app and for the parts below
    readonly property bool modified: edit.modified
    readonly property bool ranged: isFinite(from) && isFinite(to) && to > from
    readonly property bool editing: input.visible         // the text input is showing (the user is typing)
    readonly property bool scrubbing: _scrub              // a drag is changing the value
    readonly property bool focused: _focused || _scrub    // it has the keyboard, or is being dragged
    readonly property bool canScrub: enabled && scrubbable && !edit.readOnly && !edit.driven && !edit.mixed
    readonly property real position: _positionOf(Number(edit.shown))    // 0..1 along the soft range
    readonly property bool fillsRow: true   // PropertyRow stretches it

    // The value as shown, without the suffix. When the field is too narrow,
    // decimals are dropped one by one until the text fits (`metrics` measures
    // text width; `content.room` is the space available).
    readonly property string displayText: {
        if (edit.mixed)
            return content.room < metrics.advanceWidth(qsTr("Mixed")) ? "—" : qsTr("Mixed");
        const v = Number(edit.shown);
        if (control.textFromValue)
            return String(control.textFromValue(v));
        let d = Math.max(0, control.decimals);
        let s = control._format(v * control.displayScale, d);
        while (d > 0 && metrics.advanceWidth(s) > content.room)
            s = control._format(v * control.displayScale, --d);
        return s;
    }

    // The edit transaction (see ValueEdit.qml): one per gesture.
    signal editStarted()
    signal edited(real value)
    signal editFinished(bool committed)
    signal expressionEdited(string text)    // without the leading "="

    // ---- actions (public methods; PropertyRow and VectorField call these too)

    function reset() { edit.reset(); }
    function setExpression(text: string) { edit.setExpression(text); }  // "" removes it
    function increase() { stepBy(1, Qt.NoModifier); }
    function decrease() { stepBy(-1, Qt.NoModifier); }
    function activate() { beginEdit(); }    // what clicking the row label does
    // The value as text for the clipboard (full precision, no suffix).
    function copyText(): string { return edit.mixed ? "" : _plain(Number(edit.shown) * displayScale); }
    // Pasted text is read like typed text. A list ("1, 2, 3") goes to
    // listHandler when there is one (VectorField fills all components).
    function pasteText(text: string) {
        if (edit.readOnly)
            return;
        const r = _parse(text.trim());
        if (r.ok && r.list)
            listHandler(r.list);
        else if (r.ok)
            edit.instant(_clean(_limit(r.value / displayScale)));
    }

    // `n` steps up (or down, if negative), landing on a multiple of the step.
    // `modifiers`: Shift steps x10, Ctrl x0.1 (Theme.stepFactor). E.g. step 0.5,
    // value 1.2, one step up gives 1.5 (not 1.7): steps land on the step grid.
    function stepBy(n: int, modifiers: int) {
        if (!enabled || edit.readOnly || edit.driven || edit.mixed)
            return;
        const cur = Number(edit.shown);
        let v;
        // A logarithmic slider steps by 1% of its position instead.
        if (ranged && logarithmic && from > 0) {
            v = _valueAt(_positionOf(cur) + n * 0.01 * Theme.stepFactor(modifiers));
        } else {
            const q = step * Theme.stepFactor(modifiers);
            if (!(q > 0))
                return;
            // How many steps from zero the value is; round to the grid in the direction
            // of travel (the tiny 1e-6 forgives float error), then add n steps.
            const k = cur / q;
            v = ((n > 0 ? Math.floor(k + 1e-6) : Math.ceil(k - 1e-6)) + n) * q;
        }
        edit.step(_clean(_limit(v, cur)));
    }

    // Scrubbing (dragging the value sideways), as three calls so a row label
    // can drive it too: scrubBegin() at the start, scrubBy(dx) for each pointer
    // move (dx: pixels moved since the last call), scrubEnd(commit) at the end.
    function scrubBegin(): bool {
        if (!canScrub)
            return false;
        // Typing in progress: apply the text first (or drop it if invalid).
        if (editing && !commitEdit())
            cancelEdit();
        edit.begin();
        // The drag is measured from the value it started at, as total travel.
        _scrubStart = Number(edit.shown);
        _scrubTravel = 0;
        _scrubCancelled = false;
        _scrub = true;
        control.forceActiveFocus(Qt.MouseFocusReason);     // so Esc reaches us
        return true;
    }

    function scrubBy(dx: real, modifiers: int) {
        if (!_scrub || _scrubCancelled)
            return;
        const speed = Theme.stepFactor(modifiers);
        const fine = speed < 1;
        let v;
        if (ranged && logarithmic && from > 0) {
            const p0 = _positionOf(_scrubStart);
            // Logarithmic: travel is a fraction of the range per pixel (one field
            // width, at least 160 px, covers the whole range).
            _scrubTravel += dx / Math.max(160, width) * speed;
            const p = Math.min(1, Math.max(0, p0 + _scrubTravel));
            _scrubTravel = p - p0;
            v = _valueAt(p);
        } else {
            // Linear: a ranged field covers its range in one field width (at least
            // 160 px); an unranged one moves half a step per pixel.
            _scrubTravel += dx * (ranged ? (to - from) / Math.max(160, width) : step / 2) * speed;
            const raw = _scrubStart + _scrubTravel;
            v = _limit(raw, _scrubStart);
            if (!wrap && v !== raw)
                _scrubTravel = v - _scrubStart;             // at a limit: no dead travel on the way back
            // Land on multiples of the step (of a tenth of it with Ctrl held).
            const q = step * (fine ? Theme.fineFactor : 1);
            if (q > 0)
                v = _limit(Math.round(v / q) * q, _scrubStart);
        }
        edit.set(_clean(v));
    }

    function scrubEnd(commit) {
        if (!_scrub)
            return;
        _scrub = false;
        edit.end(commit !== false && !_scrubCancelled);
        control.focus = false;                  // a drag leaves no focus behind for the wheel to act on
    }

    // Typing. Shows the text input over the value. `replacement` starts the text
    // with what the user just typed (a key pressed on a focused field);
    // without it, the current value's text is shown, all selected.
    function beginEdit(replacement) {
        if (!enabled || edit.readOnly || editing)
            return;
        _inputError = "";
        _editStartText = _editText();
        input.text = replacement !== undefined ? replacement : _editStartText;
        input.visible = true;
        input.forceActiveFocus(Qt.MouseFocusReason);
        if (replacement !== undefined)
            input.cursorPosition = input.text.length;
        else
            input.selectAll();
    }

    // Applies the typed text. Returns false, and stays in editing, when the
    // text can't be understood (the error shows as a ring and a tooltip).
    function commitEdit(): bool {
        if (!editing)
            return true;
        const text = input.text.trim();
        if (text === "" || text === _editStartText) {       // nothing typed: nothing changes
            _endEdit();
            return true;
        }
        // "=expr" in a field that takes expressions: hand the expression over.
        if (text[0] === "=" && edit.acceptsExpressions) {
            _endEdit();
            edit.setExpression(text.slice(1).trim());
            return true;
        }
        const r = _parse(text);
        if (!r.ok) {
            _inputError = r.error;
            return false;
        }
        _endEdit();
        if (r.list) {
            listHandler(r.list);
            return true;
        }
        // The typed number is in display units (e.g. a percentage); convert back.
        const typed = r.value / displayScale;
        const v = _clean(_limit(typed));
        if (!edit.same(v, typed))
            frame.flash();                      // rounded or clamped: show that it was corrected
        edit.instant(v);
        return true;
    }

    function cancelEdit() { _endEdit(); }

    // ---- internals (underscore = not part of the API)

    property bool _scrub: false   // a drag is in progress
    property bool _scrubCancelled: false   // Esc was pressed during the drag: ignore the rest of it
    property real _scrubStart: 0   // the value the drag started from
    property real _scrubTravel: 0   // how far the drag has moved the value so far
    property real _wheel: 0   // wheel movement not yet used up as a whole notch
    property string _inputError   // why the typed text was refused ("" when it wasn't)
    property string _editStartText   // the text editing started with, to detect "nothing typed"
    readonly property bool _focused: control.activeFocus || input.activeFocus
    // The display dropped decimals or the suffix for want of room.
    readonly property bool _cut: !edit.mixed && !textFromValue
                                 && (displayText !== _format(Number(edit.shown) * displayScale, Math.max(0, decimals))
                                     || (suffix !== "" && !suffixText.visible))
    // The colour of the value text in each state.
    readonly property color _ink: !enabled ? control.theme.palette.textTertiary
                                  : edit.driven ? control.theme.palette.driven
                                  : edit.mixed ? control.theme.palette.textSecondary
                                  : edit.invalid ? control.theme.palette.textTertiary : control.theme.palette.text

    // Losing focus ends a run of key or wheel steps.
    on_FocusedChanged: if (!_focused) edit.flush()

    // Hides the text input, keeping keyboard focus on the field itself.
    function _endEdit() {
        if (!editing)
            return;
        const hadFocus = input.activeFocus;
        _inputError = "";
        input.visible = false;
        if (hadFocus)
            control.forceActiveFocus(Qt.TabFocusReason);
    }

    // A step from the keyboard or wheel; while typing, the text is applied first.
    function _nudge(n, modifiers) {
        if (editing) {
            if (!commitEdit())
                return;
            stepBy(n, modifiers);
            beginEdit();
        } else {
            stepBy(n, modifiers);
        }
    }

    // The text editing starts from: empty for a mixed value, "=expression" for a
    // driven one, otherwise the full-precision number (not the rounded display).
    function _editText(): string {
        if (edit.mixed)
            return "";
        if ((edit.driven || edit.invalid) && edit.expression !== "")
            return "=" + edit.expression;
        return _plain(Number(edit.shown) * displayScale);
    }

    // Reads typed text. Returns { ok, value } or { ok: false, error }, or
    // { ok, list } for a list of numbers. Order: strip the suffix, then try the
    // app's own parser, then a list, then Quilt's arithmetic (Expr.js).
    function _parse(text: string): var {
        let t = text;
        // The field's own suffix is accepted and ignored: "45°", "12 px". (But
        // "5cm" in a field of metres is a unit, not 5c followed by the suffix.)
        const unit = suffix.trim();
        // The regular expression /[A-Za-z_]{2}$/ checks that the suffix isn't the
        // end of a longer word (a unit name).
        if (unit !== "" && t.endsWith(unit) && !/[A-Za-z_]{2}$/.test(t.slice(0, t.length - unit.length + 1)))
            t = t.slice(0, -unit.length).trim();
        if (valueFromText) {
            const v = Number(valueFromText(t));
            return isFinite(v) ? { ok: true, value: v * displayScale } : { ok: false, error: qsTr("Not a number") };
        }
        if (listHandler) {
            const numbers = Expr.list(t);
            if (numbers)
                return { ok: true, list: numbers };
        }
        if (t[0] === "=")
            t = t.slice(1);
        // `current` lets "+=10" add to the current value.
        return Expr.compute(t, {
            units: units,
            resolve: resolver,
            current: edit.mixed ? NaN : Number(edit.shown) * displayScale
        });
    }

    // Clamps to the hard limits. With `reference` (the value a drag or step
    // started from) also to the soft range, widened to include that value.
    function _limit(v: real, reference): real {
        let lo = minimum, hi = maximum;
        if (reference !== undefined && ranged) {
            if (wrap) {
                const span = to - from;
                // Wrapping: bring the value back into [from, to) by modulo arithmetic.
                // (The double % makes negative values wrap correctly too.)
                return from + ((((v - from) % span) + span) % span);
            }
            // Widened to include the start value, so a value already outside the soft
            // range doesn't jump into it when the drag begins.
            lo = Math.max(lo, Math.min(from, reference));
            hi = Math.min(hi, Math.max(to, reference));
        }
        return Math.min(hi, Math.max(lo, v));
    }

    // Removes floating-point fuzz (0.30000000000000004), and fractions of ints.
    function _clean(v: real): real {
        // toPrecision(12) keeps 12 significant digits, which drops the binary
        // rounding noise; parseFloat turns the text back into a number.
        return integer ? Math.round(v) : parseFloat(v.toPrecision(12));
    }

    // The number with at most `places` decimals and no trailing zeros
    // ("1.500" -> "1.5", "2.000" -> "2"). Never "-0".
    function _format(v: real, places: int): string {
        let s = v.toFixed(places);
        if (places > 0)
            s = s.replace(/\.?0+$/, "");
        return Number(s) === 0 ? "0" : s;
    }

    // The number at full useful precision, for editing and copying.
    function _plain(v: real): string {
        return String(parseFloat(v.toPrecision(12)));
    }

    // Where a value sits along the soft range, 0..1 (logarithmic or linear).
    function _positionOf(v: real): real {
        if (!ranged)
            return 0;
        const p = logarithmic && from > 0 ? Math.log(Math.max(v, from) / from) / Math.log(to / from)
                                          : (v - from) / (to - from);
        return Math.min(1, Math.max(0, p));
    }

    // The inverse: the value at a position 0..1 along the range.
    function _valueAt(p: real): real {
        const t = Math.min(1, Math.max(0, p));
        return logarithmic && from > 0 ? from * Math.pow(to / from, t) : from + (to - from) * t;
    }

    // ---- the control's own properties (sizes, focus, accessibility)
    implicitWidth: 96
    implicitHeight: control.theme.metrics.controlHeight
    leftPadding: steppers ? control.theme.metrics.controlHeight : control.theme.metrics.controlPadding
    rightPadding: steppers ? control.theme.metrics.controlHeight : control.theme.metrics.controlPadding
    // Reachable with Tab, but not focused by a click (a click starts typing in
    // the inner TextInput instead).
    activeFocusOnTab: true
    focusPolicy: Qt.TabFocus
    opacity: enabled ? 1 : 0.4

    // Accessibility: what a screen reader announces.
    Accessible.role: ranged ? Accessible.Slider : Accessible.SpinBox
    Accessible.name: lead
    Accessible.description: [edit.mixed ? "" : displayText + suffix, edit.stateText].filter(t => t !== "").join(", ")
    Accessible.editable: !edit.readOnly
    Accessible.onIncreaseAction: increase()
    Accessible.onDecreaseAction: decrease()

    font.family: control.theme.type.fontFamilyValue
    font.pixelSize: control.theme.type.fontSize
    font.features: ({ "tnum": 1 })              // digits of equal width: nothing shifts while dragging

    // Keys while the field has focus but isn't being typed into. `event =>`
    // receives the key event; setting event.accepted stops it going further.
    Keys.onPressed: event => {
        if (control.editing)
            return;
        // "plain": no Ctrl/Alt/Meta, so a typed character is text, not a shortcut.
        const plain = !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier));
        if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
            control.stepBy(event.key === Qt.Key_Up ? 1 : -1, event.modifiers);
        } else if (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown) {
            control.stepBy(event.key === Qt.Key_PageUp ? 10 : -10, event.modifiers);
        } else if ((event.key === Qt.Key_Home || event.key === Qt.Key_End) && control.ranged && control.canScrub) {
            edit.step(event.key === Qt.Key_Home ? control.from : control.to);
        } else if (event.key === Qt.Key_Escape && (control._scrub || edit.active)) {
            control._scrubCancelled = control._scrub;   // later movement of this drag is ignored
            edit.end(false);                            // restores the value from before the drag or steps
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_F2) {
            control.beginEdit();
        } else if (event.key === Qt.Key_Backspace || event.key === Qt.Key_Delete) {
            control.beginEdit("");
        } else if (event.matches(StandardKey.Copy)) {
            Clipboard.copy(control.copyText());
        } else if (event.matches(StandardKey.Paste)) {
            control.pasteText(Clipboard.paste());
        } else if (plain && event.text.length === 1 && event.text > " " && event.text !== "\x7f") {
            control.beginEdit(event.text);          // typing on a focused field replaces its value
        } else {
            return;
        }
        event.accepted = true;
    }

    // Measures text widths in the field's font (used by displayText).
    FontMetrics { id: metrics; font: control.font }

    // The field's background (FieldFrame.qml: the theme's Part.Field).
    background: FieldFrame {
        id: frame
        theme: control.theme
        hovered: mouse.containsMouse || minus.containsMouse || plus.containsMouse
        focused: control.focused && !control.flat
        invalid: (edit.invalid || control._inputError !== "") && !control.flat
        flat: control.flat || edit.readOnly
        driven: edit.driven
        // The slider part: how far along the soft range the value is.
        leveled: control.ranged && !edit.mixed && !control.flat && !control.editing
        level: control.position
        levelActive: control._scrub

        // The slider fill, drawn from the left up to the value's position
        // (Part.FieldLevel): square at its right end until it is full.
        Part {
            z: 3                                // over the ring, as before
            kind: Part.FieldLevel
            theme: control.theme
            visible: frame.leveled
            width: Math.round(parent.width * frame.level)
            height: parent.height
            topRightRadius: frame.level >= 1 ? -1 : 0
            bottomRightRadius: frame.level >= 1 ? -1 : 0
            hovered: frame.hovered
            pressed: frame.levelActive
            driven: frame.driven
        }
    }

    // What is drawn inside the field.
    contentItem: Item {
        id: content

        // Width the value text may use.
        readonly property real room: width - (leadText.visible ? leadText.width + 6 : 0)
                                     - (badge.visible ? badge.width + 4 : 0)

        // The optional dim lead label ("X").
        Text {
            id: leadText
            anchors.verticalCenter: parent.verticalCenter
            visible: control.lead !== ""
            text: control.lead
            color: control.theme.palette.textSecondary
            font.family: control.theme.type.fontFamily
            font.pixelSize: control.theme.type.fontSize
            renderType: control.theme.type.textRenderType
        }

        // The value and suffix, shown when not typing.
        Row {
            id: shown
            anchors.verticalCenter: parent.verticalCenter
            x: control.steppers ? Math.round((parent.width - width) / 2)
                                : (leadText.visible ? leadText.width + 6 : 0)
            visible: !control.editing

            Text {
                id: valueText
                text: control.displayText
                color: control._ink
                font: control.font
                renderType: control.theme.type.textRenderType
            }
            Text {
                id: suffixText
                visible: control.suffix !== "" && !edit.mixed
                         && valueText.implicitWidth + implicitWidth <= content.room
                text: control.suffix
                color: edit.driven ? control._ink : control.theme.palette.textSecondary
                font: control.font
                renderType: control.theme.type.textRenderType
            }
        }

        // "ƒ": this value is computed by something else.
        Text {
            id: badge
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            visible: edit.driven && !control.editing
            text: "ƒ"
            color: control.theme.palette.driven
            font.family: control.theme.type.fontFamily
            font.pixelSize: control.theme.type.fontSize
            font.italic: true
            renderType: control.theme.type.textRenderType
        }

        // The text input, shown only while typing (see beginEdit).
        TextInput {
            id: input
            anchors {
                left: parent.left
                right: parent.right
                leftMargin: control.steppers ? 0 : shown.x
                verticalCenter: parent.verticalCenter
            }
            visible: false
            clip: true
            selectByMouse: true
            // A theme may give text fields its own cursor shape (see Caret.qml).
            cursorDelegate: (control.theme.motion.caretStyle !== ThemeSpec.Line) ? caret : null
            horizontalAlignment: control.steppers ? TextInput.AlignHCenter : TextInput.AlignLeft
            color: control.theme.palette.text
            selectionColor: control.theme.palette.textSelection
            selectedTextColor: control.theme.palette.text
            font: control.font
            renderType: control.theme.type.textRenderType
            // Hints for on-screen keyboards: no word suggestions or capitals.
            inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase

            onTextEdited: control._inputError = ""
            onActiveFocusChanged: {
                // Clicking elsewhere applies the text. Text that can't be
                // understood is dropped: focus is never held hostage.
                if (!activeFocus && visible && !control.commitEdit())
                    control.cancelEdit();
            }

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    control.commitEdit();
                } else if (event.key === Qt.Key_Escape) {
                    control.cancelEdit();
                } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                    control._nudge(event.key === Qt.Key_Up ? 1 : -1, event.modifiers);
                } else if (event.key === Qt.Key_Backtab) {
                    // The field itself is the previous focus stop; skip past it.
                    if (!control.commitEdit())
                        control.cancelEdit();
                    const previous = control.nextItemInFocusChain(false);
                    if (previous)
                        previous.forceActiveFocus(Qt.BacktabFocusReason);
                } else {
                    return;
                }
                event.accepted = true;
            }
        }
    }

    // A MouseArea receives presses, moves and releases. Click to type, drag
    // sideways to scrub. A drag that starts mostly vertical is neither, so
    // scrolling a panel by pen or trackpad is safe.
    MouseArea {
        id: mouse
        anchors.fill: parent
        anchors.leftMargin: control.steppers ? control.theme.metrics.controlHeight : 0
        anchors.rightMargin: control.steppers ? control.theme.metrics.controlHeight : 0
        enabled: control.enabled && !control.editing
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        // While scrubbing, no parent (such as a Flickable) may take the drag over.
        preventStealing: control._scrub
        cursorShape: control.canScrub ? Qt.SizeHorCursor
                   : edit.readOnly ? Qt.ArrowCursor : Qt.IBeamCursor

        property real pressX: 0
        property real pressY: 0
        property real lastX: 0
        property bool decided: false            // this press is a scrub, or not a click any more

        onPressed: event => {
            pressX = lastX = event.x;
            pressY = event.y;
            decided = false;
        }
        onPositionChanged: event => {
            if (!pressed)
                return;
            if (control._scrub) {
                control.scrubBy(event.x - lastX, event.modifiers);
                lastX = event.x;
            } else if (!decided) {
                // Not yet decided: wait until the pointer has moved dragThreshold pixels,
                // then decide by direction.
                const dx = Math.abs(event.x - pressX), dy = Math.abs(event.y - pressY);
                if (dx >= Theme.dragThreshold && dx >= dy) {
                    decided = true;
                    lastX = event.x;            // the value starts from here: no jump
                    control.scrubBegin();
                } else if (dy >= Theme.dragThreshold) {
                    decided = true;
                }
            }
        }
        onReleased: {
            if (control._scrub)
                control.scrubEnd(true);
            // A press and release without a drag is a click: start typing.
            else if (!decided && containsMouse)
                control.beginEdit();
        }
        // The system took the pointer away (a popup opened, say): cancel the drag.
        onCanceled: control.scrubEnd(false)
    }

    // The wheel only steps a field that has keyboard focus. Otherwise the
    // event is left for the panel to scroll.
    WheelHandler {
        enabled: control._focused && control.enabled
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            // A wheel notch is 120 units; trackpads send many small deltas. Collect
            // them and step once per whole notch.
            control._wheel += event.angleDelta.y;
            while (Math.abs(control._wheel) >= 120) {
                const n = control._wheel > 0 ? 1 : -1;
                control._wheel -= n * 120;
                control._nudge(n, event.modifiers);
            }
        }
    }

    // The − and + buttons of a stepper field (an inline component, used twice
    // below: `minus` at the left, `plus` at the right).
    component StepButton: MouseArea {
        id: button
        required property int direction
        width: control.theme.metrics.controlHeight
        height: control.height
        visible: control.steppers
        enabled: control.enabled && !edit.readOnly && !edit.driven && !edit.mixed
        hoverEnabled: true

        onPressed: event => {
            control._nudge(direction, event.modifiers);
            repeat.interval = 400;
            repeat.start();
        }
        onReleased: repeat.stop()
        onCanceled: repeat.stop()

        // The button's face (Part.StepButton). The Quilt theme shows it only while
        // hovered or pressed.
        Part {
            id: stepFace
            anchors.fill: parent
            anchors.margins: 2
            kind: Part.StepButton
            theme: control.theme
            hovered: button.containsMouse
            pressed: button.pressed
        }
        Icon {
            anchors.centerIn: parent
            theme: control.theme
            scale: stepFace.squish
            name: button.direction > 0 ? "plus" : "minus"
            size: 10
            color: button.containsMouse ? control.theme.palette.text : control.theme.palette.textSecondary
        }
        // Holding repeats, slowly at first and then faster.
        Timer {
            id: repeat
            repeat: true
            onTriggered: {
                control._nudge(button.direction, Qt.NoModifier);
                interval = Math.max(30, interval > 200 ? 90 : interval - 4);
            }
        }
    }

    StepButton { id: minus; direction: -1 }
    StepButton { id: plus; direction: 1; x: control.width - width }

    // Why the text was refused; else what drives the value; else the whole
    // value, when there was no room to show all of it.
    Tip {
        text: control._inputError !== "" ? control._inputError
            : edit.message !== "" ? edit.message
            : control._cut ? control._plain(Number(edit.shown) * control.displayScale) + control.suffix : ""
        shown: control._inputError !== "" || mouse.containsMouse
        pressed: mouse.pressed
        immediate: control._inputError !== ""
    }

    // A press elsewhere in the window applies the typed text first, before
    // whatever was clicked can act on it (change the selection, say).
    PressOutside {
        target: control
        active: control.editing
        onPressed: {
            if (!control.commitEdit())
                control.cancelEdit();
            control.focus = false;
        }
    }

    // The value plumbing (see ValueEdit.qml): every change above goes through it.
    ValueEdit { id: edit; owner: control; live: control.live }

    // The theme's custom text cursor, created only if the theme asks for one.
    Component { id: caret; Caret { } }
}
