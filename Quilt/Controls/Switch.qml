import QtQuick
import QtQuick.Templates as T
import Quilt.Style

// Turns a feature or a whole section on and off. For an ordinary yes/no
// property use a CheckBox.
//
//     Switch { checked: fx.enabled; onEdited: v => fx.enabled = v }
//
// Built on T.Switch (Qt's template, which also lets the thumb be dragged).
// The track and thumb are drawn by SwitchPart (Quilt.Style).
T.Switch {
    id: control

    // The theme this control draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    // Parameter state: the same members on every value control (see
    // ValueEdit.qml and docs/controls-guide.md §5-6).
    property var param: null
    property var defaultValue
    property int paramState: Param.Normal
    property string expression
    property string message
    property bool readOnly: false
    property bool acceptsExpressions: false
    readonly property bool modified: edit.modified

    // The edit transaction (see ValueEdit.qml).
    signal editStarted()
    signal edited(bool value)
    signal editFinished(bool committed)
    signal expressionEdited(string text)

    function reset() { edit.reset(); }
    function setExpression(text: string) { edit.setExpression(text); }  // "" removes it
    // What clicking the row label does: toggle.
    function activate() {
        control.forceActiveFocus(Qt.MouseFocusReason);
        if (!edit.readOnly && !edit.driven)
            edit.instant(edit.mixed ? true : !control.checked);
    }
    function copyText(): string { return control.checked ? "true" : "false"; }
    function pasteText(text: string) {
        const t = text.trim().toLowerCase();
        if (!edit.readOnly && (t === "true" || t === "false" || t === "1" || t === "0"))
            edit.instant(t === "true" || t === "1");
    }

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset, implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: control.theme.metrics.controlHeight
    spacing: 8
    hoverEnabled: true
    opacity: enabled ? 1 : 0.4

    Accessible.description: edit.stateText

    font.family: control.theme.type.fontFamily
    font.pixelSize: control.theme.type.fontSize

    // The template has already moved the thumb (a click or a drag). Report
    // it, then show whatever the application made of it.
    onToggled: {
        if (edit.readOnly || edit.driven)
            // Not allowed to change: put the switch back where it was.
            edit.restore(!control.checked);
        else
            edit.instant(control.checked);
    }

    indicator: SwitchPart {
        theme: control.theme
        x: control.leftPadding
        y: Math.round((control.height - height) / 2)
        on: control.checked && !edit.mixed
        mixed: edit.mixed
        driven: edit.driven && control.checked
        hovered: control.hovered
        pressed: control.down
        focused: control.visualFocus
        // `visualPosition` is where the template says the thumb is (0..1), which
        // follows the pointer while the thumb is dragged.
        position: control.visualPosition
    }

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
