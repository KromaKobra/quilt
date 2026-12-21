pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import Quilt.Style

// One of many options. Qt's ComboBox API, plus `value`: bind it to the
// selected option's value instead of juggling indexes.
//
//     ComboBox { model: ["Normal", "Multiply", "Screen"]; value: layer.blend; onEdited: v => layer.blend = v }
//     ComboBox { model: [{ text: "Low", value: 1 }, { text: "High", value: 3 }]
//                value: render.quality; onEdited: v => render.quality = v }
//
// An array of { text, value } objects needs no textRole or valueRole. Such
// an option may also carry `icon` (an Icon name), `color` (a chip),
// `enabled: false`, or be `{ separator: true }`.
//
// With more than `filterThreshold` options, typing while the list is open
// narrows it to the options that contain what was typed.
//
// Built on T.ComboBox, Qt's template, which provides `model`, `currentIndex`,
// `count`, `textAt(i)`, `valueAt(i)`, `find(text)`, the `activated(index)`
// signal, the popup and keyboard basics. Quilt adds `value`, the look,
// separators/disabled options, filtering, and the edit contract.
//
// Flow of a choice: the user picks option i -> the template emits
// activated(i) -> onActivated reports the option's value through `edit` ->
// the app writes its data -> `value` changes -> _follow() moves currentIndex
// to match. If the app refuses, `value` doesn't change and _follow() puts
// currentIndex back: "a refused choice snaps back".
T.ComboBox {
    id: control
    readonly property int _windowHeight: Window.height

    // The theme this control draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    // The value of the selected option: its valueRole, or its text when
    // the model has no values. Leave it unset to work with currentIndex.
    property var value
    property int filterThreshold: 12            // more options than this, and typing filters the open list
    property string styleName                   // a field style of the theme's own (a PartStyle of that name)

    // Parameter state: the same members on every value control (see
    // ValueEdit.qml and docs/controls.md).
    property var param: null
    property var defaultValue
    property int paramState: Param.Normal
    property string expression
    property string message
    property bool readOnly: false
    property bool acceptsExpressions: false

    readonly property bool modified: edit.modified
    readonly property bool fillsRow: true
    readonly property bool filterable: count > filterThreshold
    readonly property alias filterText: control._filter

    // The edit transaction (see ValueEdit.qml). A choice emits all three at once.
    signal editStarted()
    signal edited(var value)
    signal editFinished(bool committed)
    signal expressionEdited(string text)

    function reset() { edit.reset(); }
    function setExpression(text: string) { edit.setExpression(text); }  // "" removes it
    // What clicking the row label does: focus and open the list.
    function activate() {
        control.forceActiveFocus(Qt.TabFocusReason);
        if (!_locked)
            control.popup.open();
    }
    function copyText(): string { return edit.mixed ? "" : control.currentText; }
    function pasteText(text: string) {
        const i = control.find(text.trim());
        if (i >= 0 && !_locked)
            edit.instant(_valueAt(i));
    }

    // Can't be changed: shows its value but doesn't open.
    readonly property bool _locked: edit.readOnly || edit.driven
    // A JS array of objects (it reaches us as a list, not a true Array).
    readonly property bool _objects: !!model && typeof model === "object" && model.length > 0
                                     && model[0] !== null && typeof model[0] === "object"
    property real _popupWidth: 0                // the open list's width, measured when it opens
    property string _filter                     // what has been typed into the open list
    property int _hi: -1                        // the option highlighted in the open list
    property bool _open: false                  // from the moment it opens until it starts to close
    property bool _chooseOnRelease: false       // Enter/Space was pressed in the list: choose on release
    property bool _pointerMoved: false          // since the list opened

    // The option as the model holds it, when that is an object: { text, icon, … }.
    // `typeof m.get === "function"`: a ListModel (read with get(i)) rather than
    // a JS array (read with m[i]).
    function _raw(index: int): var {
        const m = model;
        if (!m || typeof m !== "object" || index < 0 || index >= count)
            return null;
        const o = typeof m.get === "function" ? m.get(index) : m[index];
        return o !== null && typeof o === "object" ? o : null;
    }

    // Whether option `index` can be chosen (not disabled, not a separator).
    function _selectable(index: int): bool {
        const o = _raw(index);
        return index >= 0 && index < count && !(o && (o.enabled === false || o.separator === true));
    }

    // Whether option `index` passes the filter (case-insensitive substring).
    function _matches(index: int): bool {
        if (_filter === "")
            return true;
        const o = _raw(index);
        return !(o && o.separator === true) && textAt(index).toLowerCase().indexOf(_filter.toLowerCase()) >= 0;
    }

    // The next option after (delta 1) or before (delta -1) `from` that can be chosen, or -1.
    function _next(from: int, delta: int): int {
        for (let i = from + delta; i >= 0 && i < count; i += delta)
            if (_selectable(i) && _matches(i))
                return i;
        return -1;
    }

    // Moves the list's highlight to `index` (ignored for -1: nothing found).
    function _highlight(index: int) {
        if (index >= 0)
            _hi = index;
    }

    // Chooses an option from the open list: close it and announce the choice.
    function _choose(index: int) {
        if (!_selectable(index))
            return;
        popup.close();
        currentIndex = index;
        activated(index);
    }

    // When the filter changes, keep the highlight on a visible option.
    on_FilterChanged: if (!_matches(_hi) || !_selectable(_hi)) _hi = _next(-1, 1)

    // An option's value: from the value role, or its text when there is none.
    function _valueAt(index: int): var {
        return valueRole !== "" ? valueAt(index) : textAt(index);
    }

    // The index of the option with value `v`, or -1.
    function _indexOf(v): int {
        if (v === undefined || v === null)
            return -1;
        return valueRole !== "" ? indexOfValue(v) : find(String(v), Qt.MatchExactly);
    }

    // Keeps the shown option in step with `value`.
    function _follow() {
        if (value === undefined)
            return;                             // the application works with currentIndex
        const i = edit.mixed ? -1 : _indexOf(value);
        if (currentIndex !== i)
            currentIndex = i;
    }

    // Arrays of { text, value } objects work without the app setting textRole
    // and valueRole: Quilt sets them when the options have those members.
    textRole: _objects && model[0].text !== undefined ? "text" : ""
    valueRole: _objects && model[0].value !== undefined ? "value" : ""

    // Re-follow `value` whenever anything it depends on changes.
    onValueChanged: _follow()
    onCountChanged: _follow()
    Component.onCompleted: _follow()
    // `Connections` listens to another object's signals; here, `edit`'s
    // mixedChanged (every property has an xChanged signal).
    Connections {
        target: edit
        function onMixedChanged() { control._follow(); }
    }

    // The template announced a choice (click, key, or wheel).
    onActivated: index => {
        if (control._locked || !control._selectable(index))
            control._follow();
        else
            edit.instant(control._valueAt(index));
        if (control.value !== undefined)
            control._follow();                  // a refused choice snaps back
    }

    // Arrow keys skip what can't be chosen. In the open list, typing filters.
    Keys.onPressed: event => {
        const plain = !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier));
        if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
            const delta = event.key === Qt.Key_Up ? -1 : 1;
            if (control._open) {
                control._highlight(control._next(control._hi, delta));
            } else if (!control._locked) {
                const i = control._next(control.currentIndex, delta);
                if (i >= 0) {
                    control.currentIndex = i;
                    control.activated(i);
                }
            }
        } else if (!control._open) {
            return;
        } else if (event.key === Qt.Key_Home) {
            control._highlight(control._next(-1, 1));
        } else if (event.key === Qt.Key_End) {
            control._highlight(control._next(control.count, -1));
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                   || (event.key === Qt.Key_Space && control._filter === "")) {
            // Enter/Space choose on key *release*, as Qt's template does: choosing on
            // press would let the release reach whatever is under the closing list.
            control._chooseOnRelease = true;    // as the template does: on release
        } else if (event.key === Qt.Key_Escape && control._filter !== "") {
            control._filter = "";               // a second Esc closes the list
        } else if (event.key === Qt.Key_Backspace && control.filterable) {
            control._filter = control._filter.slice(0, -1);
        } else if (control.filterable && plain && event.text.length === 1 && event.text >= " " && event.text !== "\x7f") {
            control._filter += event.text;
        } else {
            return;
        }
        event.accepted = true;
    }
    Keys.onReleased: event => {
        if (!control._open || (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter && event.key !== Qt.Key_Space))
            return;
        if (control._chooseOnRelease)
            control._choose(control._hi);
        control._chooseOnRelease = false;
        event.accepted = true;                  // the template would pick its own highlight
    }

    implicitWidth: 120
    implicitHeight: control.theme.metrics.controlHeight
    leftPadding: control.theme.metrics.controlPadding
    rightPadding: control.theme.metrics.controlPadding + 14
    topPadding: 0
    bottomPadding: 0
    hoverEnabled: true
    // `visualFocus`: focused from the keyboard. The wheel never changes a
    // dropdown that the pointer merely passes over.
    wheelEnabled: visualFocus                   // the wheel only acts on a focused control
    opacity: enabled ? 1 : 0.4

    Accessible.description: [edit.mixed ? "" : displayText, edit.stateText].filter(t => t !== "").join(", ")

    font.family: control.theme.type.fontFamily
    font.pixelSize: control.theme.type.fontSize

    FontMetrics { id: metrics; font: control.font }

    // The closed field: the chosen option's icon or chip, and its text.
    contentItem: Item {
        id: shown
        readonly property var raw: edit.mixed ? null : control._raw(control.currentIndex)

        OptionMark {
            id: shownMark
            anchors.verticalCenter: parent.verticalCenter
            raw: shown.raw
        }
        Text {
            // objectName gives an item a name tests can find it by.
            objectName: "shownText"
            anchors { left: shownMark.right; right: parent.right; verticalCenter: parent.verticalCenter }
            text: edit.mixed ? qsTr("Mixed") : control.displayText
            color: !control.enabled ? control.theme.palette.textTertiary
                 : edit.mixed ? control.theme.palette.textSecondary
                 : edit.driven ? control.theme.palette.driven
                 : edit.invalid ? control.theme.palette.textTertiary : control.theme.palette.text
            font: control.font
            renderType: control.theme.type.textRenderType
            elide: Text.ElideRight
        }
    }

    // An option's icon or colour chip; takes no room when it has neither.
    // (`component X: Item {...}` defines a type used only in this file.)
    component OptionMark: Item {
        id: mark
        property var raw: null
        readonly property string iconName: raw && raw.icon ? String(raw.icon) : ""
        readonly property bool chip: !!raw && raw.color !== undefined && raw.color !== null
        width: iconName !== "" || chip ? 18 : 0
        height: 12
        Icon {
            theme: control.theme
            visible: mark.iconName !== ""
            name: mark.iconName
            color: mark.enabled ? control.theme.palette.textSecondary : control.theme.palette.textTertiary
        }
        Rectangle {
            visible: mark.chip && mark.iconName === ""
            y: 1
            width: 10
            height: 10
            radius: control.theme.metrics.innerRadius
            color: mark.chip ? mark.raw.color : "transparent"
            border.width: 1
            border.color: Theme.alpha(control.theme.palette.text, 0.15)
        }
    }

    // The chevron at the right.
    indicator: Icon {
        theme: control.theme
        x: control.width - width - control.theme.metrics.controlPadding
        y: Math.round((control.height - height) / 2)
        name: "chevron-down"
        size: 10
        visible: !edit.readOnly
        color: control.hovered || control.down ? control.theme.palette.text : control.theme.palette.textSecondary
    }

    background: FieldFrame {
        theme: control.theme
        name: control.styleName
        hovered: control.hovered || control.down
        focused: control.visualFocus
        invalid: edit.invalid
        flat: edit.readOnly
    }

    // How each option of the open list is drawn. The template creates one per
    // option through `delegateModel`; `index` and `model` are handed in.
    delegate: T.ItemDelegate {
        id: option
        required property var model
        required property int index
        readonly property var raw: control._raw(index)
        readonly property bool separator: !!raw && raw.separator === true
        readonly property bool matches: control._matches(index)
        readonly property bool current: control.currentIndex === index

        width: ListView.view ? ListView.view.width : implicitWidth
        // Options hidden by the filter take no height; separators are short.
        height: !matches ? 0 : separator ? 9 : control.theme.metrics.controlHeight + 2
        visible: matches
        enabled: !separator && !(raw && raw.enabled === false)
        leftPadding: 26
        rightPadding: 10
        highlighted: control._hi === index
        hoverEnabled: control.hoverEnabled
        text: control.textAt(index)
        font: control.font

        contentItem: Item {
            visible: !option.separator
            OptionMark {
                id: optionMark
                objectName: "mark"
                anchors.verticalCenter: parent.verticalCenter
                raw: option.raw
                enabled: option.enabled
            }
            Text {
                objectName: "optionText"
                anchors { left: optionMark.right; right: parent.right; verticalCenter: parent.verticalCenter }
                text: option.text
                color: option.enabled ? control.theme.palette.text : control.theme.palette.textTertiary
                font: option.font
                renderType: control.theme.type.textRenderType
                elide: Text.ElideRight
            }
        }
        // The row's background: highlighted when hovered or keyboard-selected, with
        // a tick for the current option, or a line for a separator.
        background: Part {
            kind: Part.Item
            theme: control.theme
            hovered: option.highlighted && option.enabled && !option.separator
            Icon {
                theme: control.theme
                x: 8
                anchors.verticalCenter: parent.verticalCenter
                name: "check"
                size: 10
                color: control.theme.palette.text
                visible: option.current && !option.separator
            }
            Part {
                kind: Part.Rule
                theme: control.theme
                visible: option.separator
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                height: 1
            }
        }
    }

    // The open list: a popup below the field, showing at most 12 rows (more
    // scroll), never taller than the window.
    popup: T.Popup {
        id: list
        y: control.height + 4
        width: Math.max(control.width, control._popupWidth)
        height: Math.min(contentItem.implicitHeight + topPadding + bottomPadding,
                         (control.filterable ? control.theme.metrics.controlHeight + 5 : 0)
                         + 12 * (control.theme.metrics.controlHeight + 2) + topPadding + bottomPadding,
                         control._windowHeight - topMargin - bottomMargin)
        margins: 4
        padding: 4
        // Inside the window, or (if the theme says so) a real window of its own.
        popupType: Theme.popupType

        // `_open` is true from opening until closing starts.
        onAboutToHide: control._open = false
        // Reset everything when the list opens, highlight the current option, and
        // measure the widest option to size the list (at most 360 px).
        onAboutToShow: {
            control._open = true;
            control._chooseOnRelease = false;
            control._pointerMoved = false;
            control._filter = "";
            control._hi = control._selectable(control.currentIndex) ? control.currentIndex : -1;
            // Wide enough for the longest option.
            let w = 0, marks = false;
            for (let i = 0; i < control.count; ++i) {
                w = Math.max(w, metrics.advanceWidth(control.textAt(i)));
                const o = control._raw(i);
                marks = marks || (!!o && (!!o.icon || (o.color !== undefined && o.color !== null)));
            }
            control._popupWidth = Math.min(360, Math.ceil(w) + 26 + 10 + (marks ? 18 : 0) + 2 * padding);
        }

        enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: control.theme.motion.durationFast } }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: control.theme.motion.durationFast } }

        contentItem: Item {
            implicitHeight: (filterBar.visible ? filterBar.height + 5 : 0)
                            + (options.contentHeight > 0 ? options.contentHeight : control.theme.metrics.controlHeight + 2)

            // What has been typed. The keyboard stays with the dropdown, so
            // the arrow keys and Enter work while filtering.
            Item {
                id: filterBar
                objectName: "filterBar"
                visible: control.filterable
                width: parent.width
                height: control.theme.metrics.controlHeight
                Icon {
                    theme: control.theme
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    name: "search"
                    size: 10
                    color: control.theme.palette.textTertiary
                }
                Text {
                    anchors { left: parent.left; leftMargin: 26; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    text: control._filter !== "" ? control._filter : qsTr("Type to filter")
                    color: control._filter !== "" ? control.theme.palette.text : control.theme.palette.textTertiary
                    font: control.font
                    renderType: control.theme.type.textRenderType
                    elide: Text.ElideLeft
                }
                Rectangle {
                    anchors { left: parent.left; right: parent.right; top: parent.bottom; topMargin: 2 }
                    height: 1
                    color: control.theme.palette.border
                }
            }

            // The options themselves. `control.delegateModel` (from the template) is the
            // model with our `delegate` applied to each option.
            ListView {
                id: options
                objectName: "options"
                anchors { fill: parent; topMargin: filterBar.visible ? filterBar.height + 5 : 0 }
                clip: true
                model: control.delegateModel
                currentIndex: control._hi
                highlightMoveDuration: 0
                boundsBehavior: Flickable.StopAtBounds
                T.ScrollBar.vertical: ScrollBar { }

                // Hovering highlights an option, and nothing more. Only once the
                // pointer moves, though: a list that opens under a resting
                // pointer keeps the highlight the keyboard is steering.
                HoverHandler {
                    property point rest: Qt.point(-1, -1)
                    onHoveredChanged: rest = Qt.point(-1, -1)
                    onPointChanged: {
                        if (!hovered)
                            return;
                        const p = point.position;
                        if (rest.x < 0)
                            rest = p;
                        else if (Math.abs(p.x - rest.x) + Math.abs(p.y - rest.y) >= 2)
                            control._pointerMoved = true;
                        if (!control._pointerMoved)
                            return;
                        const i = options.indexAt(p.x + options.contentX, p.y + options.contentY);
                        if (control._selectable(i) && control._matches(i))
                            control._hi = i;
                    }
                }
            }

            // Shown when the filter hides every option.
            Text {
                anchors { left: parent.left; leftMargin: 26; bottom: parent.bottom }
                height: control.theme.metrics.controlHeight + 2
                verticalAlignment: Text.AlignVCenter
                visible: options.contentHeight <= 0 && control.count > 0
                text: qsTr("No matches")
                color: control.theme.palette.textTertiary
                font: control.font
                renderType: control.theme.type.textRenderType
            }
        }

        background: Part { kind: Part.Popup; theme: control.theme }
    }

    // A driven or read-only dropdown shows its value but doesn't open: this
    // invisible MouseArea covers it and takes every click.
    MouseArea {
        anchors.fill: parent
        visible: control._locked
        acceptedButtons: Qt.AllButtons
        hoverEnabled: false
    }

    Tip { text: edit.message; shown: control.hovered && !control.popup.visible }

    // The value plumbing (see ValueEdit.qml).
    ValueEdit { id: edit; owner: control; fallback: null }
}
