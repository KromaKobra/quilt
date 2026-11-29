import QtQuick
import QtQuick.Templates as T
import Quilt.Style

// A yes/no property of the thing being edited.
//
//     CheckBox { text: "Visible"; checked: shape.visible; onEdited: v => shape.visible = v }
//
// A mixed selection (paramState: Param.Mixed) shows a dash; clicking it
// turns the property on for everything.
//
// Built on T.CheckBox (Qt's template: click and Space handling, focus,
// accessibility). The box is drawn by CheckPart (Quilt.Style).
T.CheckBox {
    id: control

    // The theme this control draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    // Parameter state: the same members on every value control (see
    // ValueEdit.qml and docs/controls-guide.md §5-6).
    property var param: null                    // a parameter object; replaces the properties below
    property var defaultValue                   // enables the modified marker and reset()
    property int paramState: Param.Normal
    property string expression
    property string message
    property bool readOnly: false
    property bool acceptsExpressions: false
    readonly property bool modified: edit.modified

    // The edit transaction (see ValueEdit.qml). A click emits all three at once.
    signal editStarted()
    signal edited(bool value)
    signal editFinished(bool committed)
    signal expressionEdited(string text)

    function reset() { edit.reset(); }
    function setExpression(text: string) { edit.setExpression(text); }  // "" removes it
    // What clicking the row label does.
    function activate() { control.forceActiveFocus(Qt.MouseFocusReason); control._toggle(); }
    // The value as text for the row menu's Copy / Paste.
    function copyText(): string { return control.checked ? "true" : "false"; }
    function pasteText(text: string) {
        const t = text.trim().toLowerCase();
        if (!edit.readOnly && (t === "true" || t === "false" || t === "1" || t === "0"))
            edit.instant(t === "true" || t === "1");
    }

    // The one place a click changes the value: a mixed box becomes ticked,
    // otherwise it flips. Read-only and driven boxes ignore clicks.
    function _toggle() {
        if (!edit.readOnly && !edit.driven)
            edit.instant(edit.mixed ? true : !control.checked);
    }

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset, implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: control.theme.metrics.controlHeight
    spacing: 8
    hoverEnabled: true
    opacity: enabled ? 1 : 0.4

    Accessible.description: edit.stateText

    font.family: control.theme.type.fontFamily
    font.pixelSize: control.theme.type.fontSize

    // The template must not flip the box by itself: every change goes
    // through `edit`, so the box always shows the application's value.
    // `nextCheckState` is the template's hook for "what does a click change the
    // state to?"; answering "the current state" makes a click change nothing.
    nextCheckState: function() { return control.checkState; }
    onClicked: control._toggle()

    // The box (see Quilt/Style/CheckPart.qml).
    indicator: CheckPart {
        theme: control.theme
        x: control.leftPadding
        y: Math.round((control.height - height) / 2)
        on: control.checked || edit.mixed
        mixed: edit.mixed
        driven: edit.driven && on
        hovered: control.hovered
        pressed: control.down
        readOnly: edit.readOnly
        // `visualFocus` is true for keyboard focus only, so a click shows no ring.
        focused: control.visualFocus
    }

    // The label to the right of the box.
    contentItem: Text {
        leftPadding: control.indicator.width + control.spacing
        visible: control.text !== ""
        text: control.text
        font: control.font
        renderType: control.theme.type.textRenderType
        color: control.theme.palette.text
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    Tip { text: edit.message; shown: control.hovered; pressed: control.down }

    // The value plumbing (see ValueEdit.qml); here it edits `checked`.
    ValueEdit { id: edit; owner: control; name: "checked"; fallback: false }
}
