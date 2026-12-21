import QtQuick
import QtQuick.Templates as T
import Quilt.Style

// One line of text. Qt's TextField API, plus Quilt's edit contract:
// Enter or clicking away applies the text, Esc puts the old text back.
//
//     TextField { text: shape.name; onEdited: v => shape.name = v }
//     TextField { search: true; placeholderText: "Filter"; live: true; onEdited: v => list.filter = v }
//
// Built on T.TextField (Qt's text-field template: typing, selection, the
// caret, undo within the field). Quilt adds the look and routes the result
// through `edit` (a ValueEdit, at the bottom), so the text follows the same
// edit contract as every other control.
//
// Life of an edit: focus in (remember _startText) -> typing sets _dirty ->
// Enter, Tab or clicking away calls _commit() -> edit.instant(text) reports
// it. Esc calls _revert(), which puts _startText back.
T.TextField {
    id: control

    // The theme this control draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    property bool live: false               // true: report every keystroke, not just the result
    property int elide: Text.ElideRight     // how text that doesn't fit is cut while idle
    property bool search: false             // a search field: a leading glyph and a clear button
    property bool flat: false               // no fill or ring of its own; for use inside another control
    property string styleName               // a field style of the theme's own (a PartStyle of that name)

    // ---- parameter state: the same members on every value control. See
    // ValueEdit.qml and docs/controls.md for what each one does.
    property var param: null
    property var defaultValue
    property int paramState: Param.Normal
    property string expression
    property string message
    property bool acceptsExpressions: false

    readonly property bool modified: edit.modified
    readonly property bool fillsRow: true

    // The edit transaction (see ValueEdit.qml).
    signal editStarted()
    signal edited(string value)
    signal editFinished(bool committed)
    signal expressionEdited(string text)

    // Actions used by the row menu (PropertyRow) and the app.
    function reset() { edit.reset(); }
    function setExpression(text: string) { edit.setExpression(text); }  // "" removes it
    function activate() { control.forceActiveFocus(Qt.MouseFocusReason); control.selectAll(); }   // what clicking the row label does
    function copyText(): string { return edit.mixed ? "" : control.text; }
    function pasteText(text: string) { if (!control.readOnly) edit.instant(text); }

    property string _startText   // the text when focus arrived, for Esc
    property bool _dirty: false   // the user has typed since then
    // True when editing doesn't start from the value itself: a mixed field
    // starts empty, a driven one shows its "=expression".
    readonly property bool _special: edit.mixed || ((edit.driven || edit.invalid) && edit.expression !== "")

    // Applies what was typed.
    function _commit() {
        // Nothing typed: just put back what a mixed or driven field showed before.
        if (!_dirty) {
            if (_special)
                edit.restore(_startText);
            return;
        }
        _dirty = false;
        // A validator refused the text: put the old text back.
        if (!control.acceptableInput) {
            _revert();
        // "=..." hands an expression over instead of a value.
        } else if (control.text[0] === "=" && edit.acceptsExpressions) {
            const expr = control.text.slice(1).trim();
            edit.restore(_startText);
            if (control.live)
                edit.end(false);
            edit.setExpression(expr);
        // Live: every keystroke was already reported; just close the transaction.
        } else if (control.live) {
            edit.end(true);
        } else {
            edit.instant(control.text);
        }
        _startText = control.text;
    }

    // Puts the text from before typing back.
    function _revert() {
        if (control.live && edit.active)
            edit.end(false);
        else
            edit.restore(_startText);
        _dirty = false;
    }

    implicitWidth: 120
    implicitHeight: control.theme.metrics.controlHeight
    leftPadding: control.theme.metrics.controlPadding + (search ? 16 : 0)
    rightPadding: control.theme.metrics.controlPadding + (clear.visible ? 16 : 0)
    topPadding: 0
    bottomPadding: 0
    verticalAlignment: TextInput.AlignVCenter
    selectByMouse: true
    opacity: enabled ? 1 : 0.4

    Accessible.description: edit.stateText

    // While idle the text is drawn by `idle` below, so it can be cut with
    // an ellipsis and show "Mixed". The real text is made invisible
    // (transparent) until the field has focus.
    color: activeFocus ? control.theme.palette.text : "transparent"
    selectionColor: control.theme.palette.textSelection
    selectedTextColor: control.theme.palette.text
    placeholderTextColor: control.theme.palette.textTertiary
    cursorDelegate: (control.theme.motion.caretStyle !== ThemeSpec.Line) ? caret : null
    font.family: control.theme.type.fontFamily
    font.pixelSize: control.theme.type.fontSize
    renderType: control.theme.type.textRenderType

    // Focus arrived: remember the text. Focus left: apply what was typed.
    onActiveFocusChanged: {
        if (activeFocus) {
            _startText = text;
            _dirty = false;
            // A mixed value is typed over from empty; a driven one shows its expression.
            if (edit.mixed)
                edit.show("");
            else if (_special)
                edit.show("=" + edit.expression);
            if (focusReason === Qt.TabFocusReason || focusReason === Qt.BacktabFocusReason)
                selectAll();
        } else if (_dirty || _special) {
            _commit();                          // text that isn't acceptable is dropped here
        }
    }
    // Called for each change the user makes (not for changes made by code).
    onTextEdited: {
        if (!_dirty) {
            _dirty = true;
            if (live) {
                edit.begin();
                edit.startValue = _startText;
            }
        }
        if (live)
            edit.set(text);
    }
    // Enter pressed.
    onAccepted: _commit()
    // Esc: revert if something was typed; otherwise let the key go on (to a
    // dialog that closes on Esc, say).
    Keys.onEscapePressed: event => {
        if (_dirty)
            _revert();
        else
            event.accepted = false;
        selectAll();
    }

    background: FieldFrame {
        theme: control.theme
        name: control.styleName
        hovered: control.hovered
        focused: control.activeFocus && !control.flat
        invalid: (edit.invalid || (control._dirty && !control.acceptableInput)) && !control.flat
        flat: control.readOnly || control.flat
    }

    // The magnifier of a search field.
    Icon {
        theme: control.theme
        x: control.theme.metrics.controlPadding - 1
        anchors.verticalCenter: parent.verticalCenter
        visible: control.search
        name: "search"
        color: control.theme.palette.textTertiary
    }

    // The text as shown when the field has no focus (elided, or "Mixed").
    Text {
        id: idle
        x: control.leftPadding
        width: control.width - control.leftPadding - control.rightPadding
        anchors.verticalCenter: parent.verticalCenter
        visible: !control.activeFocus
        text: edit.mixed ? qsTr("Mixed") : control.displayText
        elide: control.elide
        color: !control.enabled ? control.theme.palette.textTertiary
             : edit.mixed ? control.theme.palette.textSecondary
             : edit.driven ? control.theme.palette.driven
             : edit.invalid ? control.theme.palette.textTertiary : control.theme.palette.text
        font: control.font
        renderType: control.theme.type.textRenderType
    }

    // The placeholder, shown when the field is empty.
    Text {
        x: control.leftPadding
        width: control.width - control.leftPadding - control.rightPadding
        anchors.verticalCenter: parent.verticalCenter
        visible: control.length === 0 && control.preeditText === "" && !edit.mixed
        text: control.placeholderText
        elide: Text.ElideRight
        color: control.placeholderTextColor
        font: control.font
        renderType: control.theme.type.textRenderType
    }

    // The clear button of a search field.
    MouseArea {
        id: clear
        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
        width: 16
        height: 16
        visible: control.search && control.length > 0 && !control.readOnly
        hoverEnabled: true
        cursorShape: Qt.ArrowCursor
        onClicked: {
            control._dirty = false;
            edit.instant("");
            control._startText = control.text;
        }
        Icon {
            theme: control.theme
            anchors.centerIn: parent
            name: "close"
            size: 10
            color: clear.containsMouse ? control.theme.palette.text : control.theme.palette.textSecondary
        }
    }

    // The parameter's message (what drives it, or why it's invalid) on hover.
    Tip { text: edit.message; shown: control.hovered && !control.activeFocus }

    // A press elsewhere in the window applies the text, as losing focus does.
    PressOutside {
        target: control
        active: control.activeFocus
        onPressed: control.focus = false
    }

    // The value plumbing (see ValueEdit.qml); here it edits `text`.
    ValueEdit { id: edit; owner: control; name: "text"; fallback: ""; live: control.live }

    Component { id: caret; Caret { } }
}
