pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import Quilt.Style
// Hex formatting and parsing helpers.
import "ColorUtil.js" as ColorUtil

// A colour: a swatch, its hex value, and its opacity.
//
//     ColorField { value: shape.fill; onEdited: c => shape.fill = c }
//
// Click the swatch for the picker. The hex field takes #fff, fff, rrggbbaa,
// rgb(…) and colour names. The opacity drags like any number.
//
// Three parts side by side: the swatch (opens the picker), a flat
// TextField for the hex value, and a flat NumberField for the opacity. The
// picker (ColorPicker.qml) is created when opened and destroyed when closed.
// One visit to the picker is one edit transaction.
T.Control {
    id: control

    // The theme this control draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    property color value: "#000000"
    property bool alpha: true               // the colour has opacity
    property var swatches: []               // your palette, offered in the picker
    property bool live: true                // false: one `edited` at the end of a drag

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
    readonly property bool fillsRow: true
    readonly property bool pickerOpen: _picker !== null   // the picker is open

    // The edit transaction (see ValueEdit.qml).
    signal editStarted()
    signal edited(color value)
    signal editFinished(bool committed)
    signal expressionEdited(string text)

    function reset() { edit.reset(); }
    function setExpression(text: string) { edit.setExpression(text); }
    function activate() { openPicker(); }
    function copyText(): string { return edit.mixed ? "" : "#" + ColorUtil.toHex(_color, alpha); }
    function pasteText(text: string) {
        const c = _parse(text);
        if (c !== null && !_locked)
            edit.instant(c);
    }

    // Creates the picker (as a child of this control), starts it on the current
    // colour (grey for a mixed selection) and opens it.
    function openPicker() {
        if (_locked || _picker)
            return;
        _picker = pickerComponent.createObject(control);
        _picker.load(edit.mixed ? Qt.rgba(0.5, 0.5, 0.5, 1) : _color);
        _picker.open();
    }

    // The colour shown now (the value, or the live preview while dragging).
    readonly property color _color: edit.shown
    readonly property bool _locked: edit.readOnly || edit.driven || !enabled
    property ColorPicker _picker: null   // the open picker, or null

    // A colour from text, or null. Text that gives no opacity keeps the
    // current one.
    function _parse(text: string): var {
        const keep = edit.mixed ? 1 : _color.a;
        const c = ColorUtil.parse(text);
        if (c)
            // `c[4]`: whether the text gave an opacity; otherwise keep the current one.
            return Qt.rgba(c[0], c[1], c[2], !alpha ? 1 : c[4] ? c[3] : keep);
        // Otherwise try a colour name ("red", "teal"); Qt.color throws on unknown
        // names, and `catch` turns that into null.
        try {
            const named = Qt.color(text.trim().toLowerCase());
            return Qt.rgba(named.r, named.g, named.b, alpha ? keep : 1);
        } catch (e) {
            return null;
        }
    }

    implicitWidth: 140
    implicitHeight: control.theme.metrics.controlHeight
    opacity: enabled ? 1 : 0.4

    Accessible.role: Accessible.ColorChooser
    Accessible.description: [copyText(), edit.stateText].filter(t => t !== "").join(", ")
    Accessible.onPressAction: openPicker()

    // Keep an open picker in step when the app changes the value meanwhile.
    onValueChanged: if (_picker) _picker.sync(value)

    background: FieldFrame {
        theme: control.theme
        hovered: hover.hovered
        focused: hex.activeFocus || opacityField.focused
        invalid: edit.invalid
        flat: edit.readOnly
    }
    HoverHandler { id: hover }

    contentItem: Item {
        // The swatch.
        Item {
            id: swatch
            x: 3
            y: 3
            width: 18
            height: 18

            // A checkerboard behind a see-through colour, so its transparency shows.
            // The image is a tiny 8 x 8 PNG embedded as text (a "data URL") and tiled.
            Image {
                anchors { fill: parent; margins: 1 }
                visible: control._color.a < 1 && !edit.mixed
                source: "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAAAAADhZOFXAAAAFklEQVR42mPoAYI0IGDAwwARIA4eBgBBhB5BaFSA3gAAAABJRU5ErkJggg=="
                fillMode: Image.Tile
                smooth: false
            }
            Rectangle {
                anchors.fill: parent
                radius: control.theme.metrics.innerRadius
                color: edit.mixed ? control.theme.palette.controlFill : control._color
                border.width: 1
                border.color: Theme.alpha(control.theme.palette.text, swatchHover.hovered && !control._locked ? 0.5 : 0.12)
                Icon {
                    theme: control.theme
                    anchors.centerIn: parent
                    visible: edit.mixed
                    name: "dash"
                    size: 10
                }
            }
            HoverHandler { id: swatchHover }
            TapHandler { onTapped: control.openPicker() }
        }

        // The hex value. Its own text edits are turned into colours here.
        TextField {
            id: hex
            x: 20
            width: parent.width - x - (opacityField.visible ? opacityField.width : 0)
            height: parent.height
            flat: true
            readOnly: control._locked
            paramState: edit.state
            text: ColorUtil.toHex(control._color, false)
            font.family: control.theme.type.fontFamilyValue
            font.features: ({ "tnum": 1 })
            // What can't be read as a colour is dropped: the field goes back
            // to showing the colour it has.
            onEdited: t => {
                const c = control._parse(t);
                if (c !== null)
                    edit.instant(c);
            }
        }

        // The opacity, as a percentage. A drag on it is one transaction of this
        // control (begin, set on each change, end).
        NumberField {
            id: opacityField
            anchors.right: parent.right
            width: 50
            height: parent.height
            visible: control.alpha && !edit.mixed
            flat: true
            integer: true
            from: 0
            to: 100
            suffix: "%"
            readOnly: control._locked
            value: control._color.a * 100
            onEditStarted: edit.begin()
            onEdited: n => edit.set(Qt.rgba(control._color.r, control._color.g, control._color.b, n / 100))
            onEditFinished: committed => edit.end(committed)
        }
    }

    // The picker, as a template; openPicker() creates it.
    Component {
        id: pickerComponent
        ColorPicker {
            alpha: control.alpha
            swatches: control.swatches
            onPicked: c => edit.set(c)   // each change in the picker is a step of the transaction
            // Closing ends the transaction: kept (Enter, click outside) or cancelled
            // (Esc, which restores the colour it opened with). A kept colour joins the
            // recent-colours list; then the picker destroys itself.
            onClosed: {
                const kept = !cancelled && edit.active;
                edit.end(!cancelled);
                if (kept)
                    ColorHistory.add(control.value);
                control._picker = null;
                destroy();
            }
        }
    }

    Tip { text: edit.message; shown: hover.hovered && !control.pickerOpen }

    // The value plumbing (see ValueEdit.qml).
    ValueEdit { id: edit; owner: control; fallback: "#808080"; live: control.live }
}
