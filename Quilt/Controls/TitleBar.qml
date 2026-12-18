pragma ComponentBehavior: Bound
import QtQuick
import Quilt.Style

// A window's top bar: dropdown menus, the title, and the window buttons.
//
//     ApplicationWindow {
//         frameless: true                 // TitleBar replaces the system's title bar
//         menuBar: TitleBar {
//             Menu { title: "File"; Action { text: "Open…"; onTriggered: … } }
//             Menu { title: "Edit"; … }
//         }
//     }
//
// It works in any window, as its `menuBar` or `header`. Drag it to move the
// window and double-click it to maximize. In a frameless window it also
// draws minimize, maximize and close, and lets the window be resized from
// its edges. With the system's title bar left on, it is simply a menu bar
// (and shows no title, unless you give it one).
//
// Layout:  [icon][menus][leading]  ····· title ·····  [trailing][– □ ×]
// (the window buttons move to the left on macOS). Moving, maximizing and
// resizing are handed to the window system (startSystemMove/Resize), which
// works on every platform, Wayland included.
Item {
    id: bar

    // The theme this control draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    // Menus declared inside the TitleBar go into the MenuBar below.
    default property alias menus: menuBar.contentData
    property string title: frameless ? window.title : ""    // with the system's title bar, that shows it
    property url icon                           // a small image at the far left
    property alias leading: leadingSlot.data    // your items after the menus
    property alias trailing: trailingSlot.data  // your items before the window buttons
    property color color: barFace.fill   // the bar's background: the theme's (Part.TitleBar) unless set
    property bool windowButtons: frameless      // show minimize/maximize/close (defaults to: the window is frameless)
    property bool buttonsOnLeft: Qt.platform.os === "osx"   // the buttons' side; macOS puts them on the left
    property real resizeMargin: 5               // how far in from the edge a frameless window resizes

    // The window this bar is in (`Window.window` is an attached property).
    readonly property var window: Window.window
    // `window.flags & Qt.FramelessWindowHint`: tests one bit of the flags.
    readonly property bool frameless: !!window && (window.flags & Qt.FramelessWindowHint) !== 0
    readonly property bool maximized: !!window && (window.visibility === Window.Maximized
                                                   || window.visibility === Window.FullScreen)

    function toggleMaximized() {
        if (!window)
            return;
        if (maximized)
            window.showNormal();
        else
            window.showMaximized();
    }

    implicitWidth: leftSide.width + rightSide.width + 120
    implicitHeight: bar.theme.metrics.titleBarHeight

    // The bar's background (Part.TitleBar); focused while its window is active.
    Part {
        id: barFace
        anchors.fill: parent
        kind: Part.TitleBar
        theme: bar.theme
        color: bar.color
        focused: !!bar.window && bar.window.active
    }

    // The bar itself: drag to move, double-click to maximize.
    Item {
        anchors.fill: parent
        TapHandler {
            onDoubleTapped: bar.toggleMaximized()
        }
        DragHandler {
            target: null
            // Starting a drag hands the window to the system to move.
            onActiveChanged: if (active && bar.window) bar.window.startSystemMove()
        }
    }

    Text {
        id: titleText
        // Centred in the window when there is room, otherwise between the two sides.
        // `room`: the space between the left and right groups.
        readonly property real room: rightSide.x - leftSide.width - 24
        readonly property real centred: (bar.width - width) / 2
        x: Math.round(Math.max(leftSide.width + 12, Math.min(centred, rightSide.x - width - 12)))
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, Math.min(implicitWidth, room))
        visible: room > 40
        text: bar.title
        elide: Text.ElideRight
        color: bar.window && bar.window.active ? bar.theme.palette.textSecondary : bar.theme.palette.textTertiary
        font.family: bar.theme.type.fontFamilyTitle
        font.pixelSize: bar.theme.type.fontSize
        font.capitalization: bar.theme.type.titleCapitalization
        font.letterSpacing: bar.theme.type.titleLetterSpacing
        renderType: bar.theme.type.textRenderType
    }

    // The left group: icon, menus, then the app's leading items.
    Row {
        id: leftSide
        anchors.verticalCenter: parent.verticalCenter
        x: bar.buttonsOnLeft && buttons.visible ? buttons.width + 4 : iconSlot.visible ? 0 : 6
        spacing: 2

        // The icon sits in the middle of a square as tall as the bar, so the gap
        // to the window's edge matches the gaps above and below it.
        Item {
            id: iconSlot
            anchors.verticalCenter: parent.verticalCenter
            visible: bar.icon.toString() !== ""
            width: bar.height - leftSide.spacing    // the Row's spacing completes the square
            height: 16
            Image {
                objectName: "titleBarIcon"
                x: Math.round((bar.height - width) / 2)
                source: bar.icon
                width: 16
                height: 16
                sourceSize: Qt.size(32, 32)
                fillMode: Image.PreserveAspectFit
            }
        }
        MenuBar {
            id: menuBar
            anchors.verticalCenter: parent.verticalCenter
        }
        Row {
            id: leadingSlot
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
        }
    }

    // The right group: the app's trailing items.
    Row {
        id: rightSide
        anchors.verticalCenter: parent.verticalCenter
        x: bar.width - width - (!bar.buttonsOnLeft && buttons.visible ? buttons.width : 6)
        Row {
            id: trailingSlot
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            rightPadding: 6
        }
    }

    // Minimize, maximize, close. Each fills the bar's height and the last
    // reaches the window's corner, so they are easy to hit.
    Row {
        id: buttons
        objectName: "windowButtons"
        visible: bar.windowButtons
        height: parent.height
        x: bar.buttonsOnLeft ? 0 : bar.width - width
        layoutDirection: bar.buttonsOnLeft ? Qt.RightToLeft : Qt.LeftToRight

        WindowButton {
            glyph: "minimize"
            tip: qsTr("Minimize")
            onClicked: bar.window.showMinimized()
        }
        WindowButton {
            glyph: bar.maximized ? "restore" : "maximize"
            tip: bar.maximized ? qsTr("Restore") : qsTr("Maximize")
            onClicked: bar.toggleMaximized()
        }
        WindowButton {
            glyph: "close"
            tip: qsTr("Close")
            danger: true
            onClicked: bar.window.close()
        }
    }

    // One window button: fills the bar's height; close turns red on hover.
    component WindowButton: Item {
        id: button
        property string glyph
        property string tip
        property bool danger: false
        signal clicked()

        width: 44
        height: parent.height

        Accessible.role: Accessible.Button
        Accessible.name: tip
        Accessible.onPressAction: clicked()

        Part {
            anchors.fill: parent
            kind: Part.ToolButton
            theme: bar.theme
            radius: 0
            hovered: buttonHover.hovered
            pressed: tap.pressed
            danger: button.danger
            opacity: tap.pressed ? 0.8 : 1
        }
        Icon {
            theme: bar.theme
            anchors.centerIn: parent
            name: button.glyph
            size: 10
            strokeWidth: 1.2
            color: buttonHover.hovered ? (button.danger ? bar.theme.palette.dangerInk : bar.theme.palette.text) : bar.theme.palette.textSecondary
        }
        HoverHandler { id: buttonHover }
        TapHandler {
            id: tap
            // The click counts only if released over the button.
            gesturePolicy: TapHandler.ReleaseWithinBounds
            onTapped: button.clicked()
        }
        Tip { text: button.tip; shown: buttonHover.hovered; pressed: tap.pressed }
    }

    // A frameless window has no system border to resize by. These sit over
    // the window's edges and hand the drag to the system.
    Item {
        id: frame
        objectName: "resizeFrame"
        // Lives in the window's content item (not in the bar), on top, covering the
        // whole window. Only the thin Grips along the edges take presses.
        parent: bar.Window.contentItem
        anchors.fill: parent
        z: 100000
        visible: bar.frameless && !bar.maximized

        // The window's corner radius: the theme's, if the window is see-through
        // behind its content (its `color`); in an opaque one, cut-off corners
        // would be black.
        readonly property real radius: !!bar.window && bar.window.color.a === 0 ? bar.theme.metrics.windowRadius : 0

        // The frameless window's 1 px outline.
        Rectangle {
            anchors.fill: parent
            radius: frame.radius
            color: "transparent"
            border.width: 1
            border.color: bar.theme.palette.border
        }

        // One resize grip: an edge or a corner. `edges` combines Qt.LeftEdge,
        // Qt.TopEdge, ... with `|` for a corner. The cursor shows the direction.
        component Grip: MouseArea {
            required property int edges
            acceptedButtons: Qt.LeftButton
            cursorShape: edges === (Qt.LeftEdge | Qt.TopEdge) || edges === (Qt.RightEdge | Qt.BottomEdge) ? Qt.SizeFDiagCursor
                       : edges === (Qt.RightEdge | Qt.TopEdge) || edges === (Qt.LeftEdge | Qt.BottomEdge) ? Qt.SizeBDiagCursor
                       : edges === Qt.LeftEdge || edges === Qt.RightEdge ? Qt.SizeHorCursor : Qt.SizeVerCursor
            onPressed: bar.window.startSystemResize(edges)
        }

        readonly property real m: bar.resizeMargin
        readonly property real c: bar.resizeMargin * 2.4   // corners reach further along each edge

        // Four edges, then four corners (corners are 2.4 times as long, so easier
        // to hit).
        Grip { edges: Qt.TopEdge; x: frame.c; width: frame.width - 2 * frame.c; height: frame.m }
        Grip { edges: Qt.BottomEdge; x: frame.c; y: frame.height - frame.m; width: frame.width - 2 * frame.c; height: frame.m }
        Grip { edges: Qt.LeftEdge; y: frame.c; width: frame.m; height: frame.height - 2 * frame.c }
        Grip { edges: Qt.RightEdge; x: frame.width - frame.m; y: frame.c; width: frame.m; height: frame.height - 2 * frame.c }
        Grip { edges: Qt.LeftEdge | Qt.TopEdge; width: frame.c; height: frame.c }
        Grip { edges: Qt.RightEdge | Qt.TopEdge; x: frame.width - frame.c; width: frame.c; height: frame.c }
        Grip { edges: Qt.LeftEdge | Qt.BottomEdge; y: frame.height - frame.c; width: frame.c; height: frame.c }
        Grip { edges: Qt.RightEdge | Qt.BottomEdge; x: frame.width - frame.c; y: frame.height - frame.c; width: frame.c; height: frame.c }
    }

    // Rounds the window off, popups included: Qt's popup layer is at z 1000001.
    WindowCorners {
        objectName: "windowCorners"
        parent: bar.Window.contentItem
        anchors.fill: parent
        z: 2000000
        visible: frame.visible
        radius: frame.radius
    }
}
