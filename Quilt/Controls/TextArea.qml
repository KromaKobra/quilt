import QtQuick
import QtQuick.Templates as T
import Quilt.Style

// Several lines of text. Enter adds a line; Ctrl+Enter, or clicking away,
// applies the text; Esc puts the old text back. It grows from minimumLines
// to maximumLines and then scrolls.
//
//     TextArea { text: shape.notes; onEdited: v => shape.notes = v }
//
// Built on the plain T.Control, holding a Flickable (for scrolling) around
// a T.TextArea (Qt's multi-line text template). The commit/revert logic is
// the same as TextField's.
T.Control {
    id: control

    // The theme this control draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    // `property alias x: area.x` exposes a property of the inner text area as
    // if it were this control's own.
    property alias text: area.text
    property alias placeholderText: area.placeholderText
    property alias readOnly: area.readOnly
    property alias wrapMode: area.wrapMode
    property int minimumLines: 3            // the height it starts at, in lines
    property int maximumLines: 8            // the most it grows to before scrolling
    property bool live: false               // true: report every keystroke
    property string styleName               // a field style of the theme's own (a PartStyle of that name)

    // ---- parameter state: the same members on every value control (see
    // ValueEdit.qml and docs/controls.md).
    property var param: null
    property var defaultValue
    property int paramState: Param.Normal
    property string expression
    property string message
    property bool acceptsExpressions: false

    readonly property bool modified: edit.modified
    readonly property bool fillsRow: true
    readonly property alias editing: area.activeFocus   // true while the text has focus

    signal editStarted()
    signal edited(string value)
    signal editFinished(bool committed)
    signal expressionEdited(string text)

    function reset() { edit.reset(); }
    function setExpression(text: string) { edit.setExpression(text); }
    function activate() { area.forceActiveFocus(Qt.MouseFocusReason); }
    function copyText(): string { return edit.mixed ? "" : area.text; }
    function pasteText(text: string) { if (!area.readOnly) edit.instant(text); }

    property string _startText   // the text when focus arrived, for Esc
    property bool _dirty: false   // the user has typed since then

    // Applies what was typed (see TextField._commit).
    function _commit() {
        if (!_dirty) {
            if (edit.mixed)
                edit.restore(_startText);
            return;
        }
        _dirty = false;
        if (live)
            edit.end(true);
        else
            edit.instant(area.text);
        _startText = area.text;
    }

    // Puts the text from before typing back.
    function _revert() {
        if (live && edit.active)
            edit.end(false);
        else
            edit.restore(_startText);
        _dirty = false;
    }

    implicitWidth: 160
    // Height: as many lines as the text has, kept between min and max lines.
    implicitHeight: Math.min(maximumLines, Math.max(minimumLines, area.lineCount)) * metrics.lineSpacing
                    + topPadding + bottomPadding
    padding: control.theme.metrics.controlPadding
    topPadding: 5
    bottomPadding: 5
    opacity: enabled ? 1 : 0.4

    Accessible.ignored: true                // the text item inside speaks for it

    font.family: control.theme.type.fontFamily
    font.pixelSize: control.theme.type.fontSize

    FontMetrics { id: metrics; font: control.font }

    background: FieldFrame {
        theme: control.theme
        name: control.styleName
        hovered: hover.hovered
        focused: area.activeFocus
        invalid: edit.invalid
        flat: area.readOnly
    }
    HoverHandler { id: hover; cursorShape: Qt.IBeamCursor }

    contentItem: Flickable {
        id: flick
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        // Its own text scrolls only while it has focus; otherwise the wheel
        // goes on to scroll the panel.
        interactive: area.activeFocus
        // The attached `T.ScrollBar.vertical` gives the Flickable a scroll bar.
        T.ScrollBar.vertical: ScrollBar { }

        // `T.TextArea.flickable` tells the text area which Flickable to scroll when
        // the caret moves out of view.
        T.TextArea.flickable: T.TextArea {
            id: area
            // The template doesn't size itself to its text; without this the
            // Flickable has nothing to scroll.
            implicitHeight: contentHeight + topPadding + bottomPadding
            padding: 0
            wrapMode: TextEdit.Wrap
            selectByMouse: true
            cursorDelegate: (control.theme.motion.caretStyle !== ThemeSpec.Line) ? caret : null
            Accessible.name: control.Accessible.name
            Accessible.description: edit.stateText
            color: !control.enabled ? control.theme.palette.textTertiary
                 : edit.mixed && !activeFocus ? "transparent"
                 : edit.driven ? control.theme.palette.driven : control.theme.palette.text
            selectionColor: control.theme.palette.textSelection
            selectedTextColor: control.theme.palette.text
            placeholderTextColor: control.theme.palette.textTertiary
            font: control.font
            renderType: control.theme.type.textRenderType

            onActiveFocusChanged: {
                if (activeFocus) {
                    control._startText = text;
                    control._dirty = false;
                    if (edit.mixed)
                        edit.show("");
                } else {
                    control._commit();
                }
            }
            // Each change made while focused: mark dirty, and report it if live.
            onTextChanged: {
                if (!activeFocus || text === control._startText && !control._dirty)
                    return;
                if (!control._dirty) {
                    control._dirty = true;
                    if (control.live) {
                        edit.begin();
                        edit.startValue = control._startText;
                    }
                }
                if (control.live)
                    edit.set(text);
            }
            // Ctrl+Enter applies; Esc reverts. Plain Enter is left to add a line.
            Keys.onPressed: event => {
                if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && (event.modifiers & Qt.ControlModifier)) {
                    control._commit();
                } else if (event.key === Qt.Key_Escape && control._dirty) {
                    control._revert();
                } else {
                    return;
                }
                event.accepted = true;
            }

            // The placeholder, and the word "Mixed" for a mixed selection.
            Text {
                visible: area.length === 0 && area.preeditText === "" && !edit.mixed
                text: area.placeholderText
                width: area.width
                wrapMode: Text.Wrap
                color: area.placeholderTextColor
                font: area.font
                renderType: control.theme.type.textRenderType
            }
            Text {
                visible: edit.mixed && !area.activeFocus
                text: qsTr("Mixed")
                color: control.theme.palette.textSecondary
                font: area.font
                renderType: control.theme.type.textRenderType
            }
        }
    }

    Tip { text: edit.message; shown: hover.hovered && !area.activeFocus }

    // A press elsewhere in the window applies the text, as losing focus does.
    PressOutside {
        target: control
        active: area.activeFocus
        onPressed: area.focus = false
    }

    ValueEdit { id: edit; owner: control; name: "text"; fallback: ""; live: control.live }

    Component { id: caret; Caret { } }
}
