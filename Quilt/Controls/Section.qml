pragma ComponentBehavior: Bound
import QtQuick
// QtCore provides Settings, used to remember open/closed between runs.
import QtCore
import Quilt.Style

// An expandable heading that groups rows.
//
//     Section {
//         title: "Transform"
//         PropertyRow { label: "Position"; VectorField { … } }
//         PropertyRow { label: "Rotation"; NumberField { … } }
//     }
//
// The whole header toggles it (Ctrl+click toggles every section alongside
// it). Collapsed, it shows a dot if a row inside differs from its default.
// Give it a `key` and it remembers open or closed between runs.
//
// Layout: a header row (chevron, title, the modified dot, the accessory
// slot), then `clipper`, which shows the rows (`body`) and slides its height
// between 0 and the rows' height when the section opens or closes.
Item {
    id: section

    // The theme this control draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    property string title
    property bool expanded: true
    property string key                     // remember `expanded` under this name (uses QtCore Settings)
    // Rows declared inside the Section go into the Column `body` below.
    default property alias content: body.data
    property alias accessory: accessorySlot.data   // items at the right of the header, e.g. a Switch
    property bool contentEnabled: true      // false dims the rows and blocks input (a switched-off feature)
    property bool divider: true             // the hairline beneath

    readonly property bool hasModified: _modifiedRows > 0
    readonly property bool isQuiltSection: true   // lets rows recognise their Section (see PropertyRow.qml)

    // Counts kept by the rows themselves (PropertyRow._tally): how many rows
    // inside are modified, and how many match the inspector's filter. Counting
    // on change avoids scanning every row.
    property int _modifiedRows: 0
    property int _matchingRows: 0
    property var _inspector: null   // the Inspector this section is in, or null
    property var _settings: null   // the Settings object, created only when `key` is used
    property bool _animate: false
    // While the inspector is filtered, every section with a match is shown open.
    readonly property bool _filtering: !!_inspector && _inspector.filter !== ""
    readonly property bool _open: expanded || _filtering

    function toggle() {
        _animate = true;                        // only a toggle slides; rows arriving at start-up don't
        expanded = !expanded;
        _animate = false;
    }

    // Finds the Inspector by walking up the parents, looking for the marker
    // property `isQuiltInspector`. `p["name"]` reads a property by name, so this
    // works on items of any type.
    function _findInspector() {
        let found = null;
        for (let p = section.parent; p; p = p.parent) {
            if (p["isQuiltInspector"] === true) {
                found = p;
                break;
            }
        }
        _inspector = found;
    }

    // Opens or closes every section next to this one, to match it.
    function _toggleAll() {
        const to = !expanded;
        const siblings = parent ? parent.children : [];
        for (let i = 0; i < siblings.length; ++i)
            if (siblings[i]["isQuiltSection"] === true)
                siblings[i]["expanded"] = to;
    }

    function _store() {
        if (!_settings)
            _settings = settingsComponent.createObject(section);
        return _settings;
    }

    // Hidden when filtering finds nothing in it; a hidden section takes no room.
    visible: !_filtering || _matchingRows > 0
    implicitWidth: 240
    implicitHeight: header.height + clipper.height + (divider ? 13 : 0)
    width: parent ? parent.width : implicitWidth
    height: visible ? implicitHeight : 0

    onParentChanged: _findInspector()
    // Restore the saved open/closed state (Settings may give back a string).
    Component.onCompleted: {
        _findInspector();
        if (key !== "") {
            const saved = _store().value(key);
            if (saved !== undefined)
                expanded = saved === true || saved === "true";
        }
    }
    // Save it whenever it changes.
    onExpandedChanged: if (key !== "") _store().setValue(key, expanded)

    Component {
        id: settingsComponent
        Settings { category: "QuiltSections" }
    }

    // The header row: Tab-focusable; Space/Enter toggle, Right opens, Left closes.
    Item {
        id: header
        objectName: "header"
        width: parent.width
        height: section.theme.metrics.rowHeight
        activeFocusOnTab: true

        Accessible.role: Accessible.Button
        Accessible.name: section.title
        Accessible.description: section._open ? qsTr("expanded") : qsTr("collapsed")
        Accessible.onPressAction: section.toggle()

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                section.toggle();
            else if (event.key === Qt.Key_Right)
                section.expanded = true;
            else if (event.key === Qt.Key_Left)
                section.expanded = false;
            else
                return;
            event.accepted = true;
        }

        // The header's highlight (Part.Section), ringed while it has the
        // focus (only Tab gives the header focus).
        Part {
            anchors.fill: parent
            kind: Part.Section
            theme: section.theme
            hovered: headerHover.hovered
            focused: header.activeFocus
            focusRing: true
            ringOffset: -2
        }

        HoverHandler { id: headerHover }
        // A plain click toggles this section; Ctrl+click toggles all of them.
        TapHandler {
            acceptedModifiers: Qt.NoModifier
            onTapped: section.toggle()
        }
        TapHandler {
            acceptedModifiers: Qt.ControlModifier
            onTapped: section._toggleAll()
        }

        // The chevron: points down when open, right when closed.
        Icon {
            theme: section.theme
            x: section.theme.metrics.gutter - 4
            anchors.verticalCenter: parent.verticalCenter
            name: "chevron-down"
            size: 10
            rotation: section._open ? 0 : -90
            Behavior on rotation { NumberAnimation { duration: section.theme.motion.duration; easing.type: section.theme.motion.easing } }
        }

        Text {
            id: titleText
            x: section.theme.metrics.gutter + 14
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, parent.width - x - accessorySlot.width - section.theme.metrics.panelPadding - 16)
            text: section.title
            elide: Text.ElideRight
            color: section.theme.palette.text
            font.family: section.theme.type.fontFamilyTitle
            font.pixelSize: section.theme.type.fontSizeTitle
            font.weight: section.theme.type.fontWeightStrong
            font.capitalization: section.theme.type.titleCapitalization
            font.letterSpacing: section.theme.type.titleLetterSpacing
            renderType: section.theme.type.textRenderType
        }

        // Something in here was changed, even though it can't be seen.
        Rectangle {
            anchors { left: titleText.right; leftMargin: 8; verticalCenter: parent.verticalCenter }
            width: 5
            height: 5
            radius: width / 2
            color: section.theme.palette.accent
            visible: section.hasModified && !section._open
        }

        Row {
            id: accessorySlot
            anchors { right: parent.right; rightMargin: section.theme.metrics.panelPadding; verticalCenter: parent.verticalCenter }
            spacing: 4
        }
    }

    // The rows, clipped to a height that is 0 when closed.
    Item {
        id: clipper
        y: header.height
        width: parent.width
        height: section._open ? body.implicitHeight : 0
        clip: true

        // Small sections slide; a long one sliding open costs more than it explains.
        Behavior on height {
            enabled: section._animate && body.implicitHeight < 420 && section.theme.motion.duration > 0
            NumberAnimation { duration: section.theme.motion.duration; easing.type: section.theme.motion.easing }
        }

        Column {
            id: body
            width: parent.width
            visible: section._open || clipper.height > 0    // still drawn while sliding shut
            enabled: section.contentEnabled
            opacity: section.contentEnabled ? 1 : 0.45
        }
    }

    Part {
        kind: Part.Rule
        theme: section.theme
        visible: section.divider
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 6 }
        height: 1
    }
}
