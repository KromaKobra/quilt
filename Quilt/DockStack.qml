pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quilt.Style

// One tab group of a DockArea: a tab bar plus the content host that the
// group's panels are parented into (only the current one is visible). A
// panel that can't share a group (tabbable: false) gets a plain title bar
// instead of tabs.
//
// DockArea's Repeater creates one DockStack per stack in its layout tree and
// hands it two things: `stackId` (which stack of the tree it shows) and
// `area` (the DockArea). Everything else it works out from those: its
// rectangle from area.geometry, its tabs from area.stackInfo().
//
// Layout of one DockStack:
//
//     ┌─ strip (style.tabHeight tall) ──────────────────────────────┐
//     │ [Tab A] [Tab B]  ← tabScroll/tabRow     ⧉ □   ← buttons      │
//     │                 ^^^^^^^^^^ groupGrip: drags all the tabs     │
//     ├──────────────────────────────────────────────────────────────┤
//     │ host: the current panel is parented in here                  │
//     └──────────────────────────────────────────────────────────────┘
Item {
    id: stack

    // The theme this stack draws in: its current panel's, so a ThemeScope on
    // a DockPanel themes its tab group too; else its area's.
    readonly property ThemeInstance theme: currentPanel ? currentPanel.theme : area.theme

    // `required property`: the Repeater (in DockArea) sets these on creation.
    required property string stackId
    required property var area

    // Short names for things read often below.
    readonly property DockStyle style: area.style
    readonly property var manager: area.manager
    // This stack's panels and current tab, re-read whenever the area's layout
    // changes (passing area.revision makes the binding depend on it).
    readonly property var info: area.stackInfo(stackId, area.revision)
    readonly property string currentId: info ? info.current : ""
    readonly property var currentPanel: manager ? manager.panel(currentId) : null
    readonly property int currentIndex: panelIds.indexOf(currentId)
    readonly property real stripHeight: style.hideSingleTabs && panelIds.length === 1 ? 0 : style.tabHeight
    readonly property bool maximized: area.maximizedStackId === stackId
    // A "solo" stack shows a non-tabbable panel: a plain title bar, no tabs.
    readonly property bool solo: !!currentPanel && !currentPanel.tabbable && panelIds.length === 1
    // This stack's rectangle in the area (undefined while maximized elsewhere).
    // One that is no longer in the layout stays as it was until its panels have moved.
    readonly property var rect: area.geometry.rects[stackId] ?? area._held[stackId]
    // `property alias` exposes the inner `host` item under the name contentHost,
    // so DockArea can parent panels into it.
    property alias contentHost: host

    // Only reassigned when the set or order of tabs changes, so switching
    // tabs never rebuilds them (and never kills a press in progress).
    property var panelIds: info ? info.panels : []
    // Only replace panelIds when the list really differs (compared as one
    // string), so switching tabs (which changes `info`) doesn't rebuild the tabs.
    onInfoChanged: {
        const ids = info ? info.panels : [];
        if (ids.join("\n") !== panelIds.join("\n"))
            panelIds = ids;
    }
    // After the current tab changes, scroll the tab strip to show it.
    onCurrentIndexChanged: Qt.callLater(revealCurrent)

    // Position and size come straight from the area's layout. The Behaviors
    // animate moves, but only during the short window after a layout change
    // (area._animate), never while a split line is being dragged.
    visible: rect !== undefined
    x: rect ? rect.x : 0
    y: rect ? rect.y : 0
    width: rect ? rect.width : 0
    height: rect ? rect.height : 0
    Behavior on x { enabled: stack.area._animate; NumberAnimation { duration: stack.style.animationDuration; easing.type: stack.style.easing } }
    Behavior on y { enabled: stack.area._animate; NumberAnimation { duration: stack.style.animationDuration; easing.type: stack.style.easing } }
    Behavior on width { enabled: stack.area._animate; NumberAnimation { duration: stack.style.animationDuration; easing.type: stack.style.easing } }
    Behavior on height { enabled: stack.area._animate; NumberAnimation { duration: stack.style.animationDuration; easing.type: stack.style.easing } }

    // Makes a tab current (and its panel the active one).
    function select(panelId) {
        area.setCurrent(panelId);
    }

    // Insertion index for a drop at x (stack coordinates) over the tab bar:
    // before the first tab whose middle is right of x. Used by Tree.hitTest.
    function tabIndexAt(x) {
        // Convert to the tab row's coordinates (it may be scrolled).
        const cx = x - tabScroll.x + tabScroll.contentX;
        for (let i = 0; i < tabs.count; ++i) {
            const t = tabs.itemAt(i);
            if (t && cx < t.x + t.width / 2)
                return i;
        }
        return tabs.count;
    }

    // x (stack coordinates) of the insertion marker for `index`.
    function tabInsertX(index) {
        if (tabs.count === 0)
            return tabScroll.x;
        const last = index >= tabs.count;
        const t = tabs.itemAt(last ? tabs.count - 1 : Math.max(0, index));
        if (!t)
            return tabScroll.x;
        return tabScroll.x - tabScroll.contentX + (last ? t.x + t.width : t.x);
    }

    // Scrolls the tab strip so the current tab is fully visible.
    function revealCurrent() {
        const t = tabs.itemAt(currentIndex);
        if (!t)
            return;
        if (t.x < tabScroll.contentX)
            tabScroll.contentX = t.x;
        else if (t.x + t.width > tabScroll.contentX + tabScroll.width)
            tabScroll.contentX = t.x + t.width - tabScroll.width;
    }

    // Dragging the header moves the group, unless the tab in view is locked
    // (DockPanel.movable: false).
    readonly property bool canDragGroup: !!currentPanel && currentPanel.movable

    // The tabs that move then: all but the locked ones, which stay behind.
    function groupIds() {
        return panelIds.filter(id => {
            const p = manager.panel(id);
            return !!p && p.movable;
        });
    }

    // Snapshot the content as the drag image, then run the platform drag.
    // `handler` is the DragHandler that started it; `ids` are the panels to
    // move, when that is more than `p`. The snapshot is taken
    // asynchronously (grabToImage calls back when ready); if the user let go in
    // the meantime (handler no longer active), no drag is started.
    function beginTabDrag(p, handler, ids) {
        if (!p || !p.movable || !manager || manager.dragPanel)
            return;
        // Scale the snapshot down to at most 240 x 180 (KWin refuses drag images
        // over 250 x 250), never up.
        const scale = Math.min(1, 240 / Math.max(1, host.width), 180 / Math.max(1, host.height));
        const size = Qt.size(Math.max(1, Math.round(host.width * scale)),
                             Math.max(1, Math.round(host.height * scale)));
        const started = host.grabToImage(result => {
            if (handler.active)
                runDrag(p, result.url, ids);
        }, size);
        if (!started)
            runDrag(p, "", ids);
    }

    // Starts the platform drag; area.startDrag() returns when it is over.
    function runDrag(p, imageUrl, ids) {
        area.startDrag(p, imageUrl, Qt.point(12, 12), ids);
        // The platform drag consumed the release; briefly disable the tab
        // drag handlers so they don't stay stuck in the active state.
        // Setting this true then false disables and re-enables every tab's
        // DragHandler (their `enabled` reads _resetDrag), which resets them.
        _resetDrag = true;
        _resetDrag = false;
    }

    property bool _resetDrag: false

    // ---------------------------------------------------------------------
    //  Background: the panel (Part.Panel, focused while its panel holds the
    //  focus) and its tab strip over it (Part.TabStrip).

    Part {
        id: chrome
        anchors.fill: parent
        kind: Part.Panel
        theme: stack.theme
        radius: stack.style.radius
        focused: !!stack.manager && !!stack.currentPanel && stack.manager.activePanel === stack.currentPanel

        // A panel's own background, where it has one, under its content only.
        Box {
            anchors { fill: parent; topMargin: stack.stripHeight }
            visible: !!stack.currentPanel && !Qt.colorEqual(stack.currentPanel.background, stack.theme.palette.surface)
            radius: 0
            bottomLeftRadius: chrome.effectiveRadius
            bottomRightRadius: chrome.effectiveRadius
            color: stack.currentPanel ? stack.currentPanel.background : "transparent"
        }
        Part {
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: stack.stripHeight
            visible: height > 0
            kind: Part.TabStrip
            theme: stack.theme
            focused: chrome.focused
        }
    }

    // ---------------------------------------------------------------------
    //  Tab strip: the tabs (or a solo panel's title bar) and the panel buttons

    Item {
        id: strip
        visible: height > 0
        // One stop per group. Keep focus here while the visible content changes.
        activeFocusOnTab: activeFocus || (visible && stack.panelIds.length > 1)
        Accessible.role: Accessible.PageTabList
        Accessible.name: stack.currentPanel ? stack.currentPanel.title : ""
        onVisibleChanged: {
            if (!visible && stack._tabMenu)
                stack._tabMenu.close();
            if (!visible && activeFocus && stack.currentPanel)
                stack.currentPanel.forceActiveFocus();
        }
        Keys.onPressed: event => {
            const ids = stack.panelIds;
            if (ids.length < 2 || event.modifiers !== Qt.NoModifier)
                return;
            let index = stack.currentIndex;
            switch (event.key) {
            case Qt.Key_Left: index = (index + ids.length - 1) % ids.length; break;
            case Qt.Key_Right: index = (index + 1) % ids.length; break;
            case Qt.Key_Home: index = 0; break;
            case Qt.Key_End: index = ids.length - 1; break;
            default: return;
            }
            stack.select(ids[index]);
            event.accepted = true;
        }
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: stack.stripHeight

        // A HoverHandler reports whether the pointer is over its parent (`hovered`);
        // it never takes clicks. Here it reveals the panel buttons.
        HoverHandler { id: stripHover }

        // A Flickable is a scrollable view of a larger content item. Tabs that don't
        // fit scroll sideways (by wheel only: `interactive: false` turns off
        // dragging, because dragging a tab must move the tab).
        Flickable {
            id: tabScroll
            anchors { left: parent.left; right: buttons.visible ? buttons.left : parent.right; top: parent.top; leftMargin: 2 }
            height: stack.stripHeight       // not anchored: the Row needs it before its first layout
            visible: !stack.solo
            contentWidth: tabRow.width
            contentHeight: height
            interactive: false
            // Only when the tabs overflow: a theme's tab may cast a shadow.
            clip: contentWidth > width
            boundsBehavior: Flickable.StopAtBounds

            // Wheel over the tabs scrolls them sideways. angleDelta is in eighths of a
            // degree; a normal wheel notch is 120. Clamped to the content's ends.
            WheelHandler {
                onWheel: event => {
                    const d = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                    tabScroll.contentX = Math.max(0, Math.min(tabScroll.contentWidth - tabScroll.width,
                                                              tabScroll.contentX - d / 2));
                }
            }

            // A Row lays its children out left to right.
            Row {
                id: tabRow
                height: tabScroll.height

                // One tab per panel id. With a list of strings as the model, each delegate
                // gets its string as `modelData`.
                Repeater {
                    id: tabs
                    model: stack.panelIds

                    delegate: Item {
                        id: tab
                        required property string modelData
                        // The DockPanel this tab stands for.
                        readonly property var panel: stack.manager ? stack.manager.panel(modelData) : null
                        readonly property bool current: stack.currentId === modelData
                        readonly property bool active: current && !!stack.manager && stack.manager.activePanel === panel   // current, and its panel holds the focus
                        readonly property bool hasIcon: !!panel && panel.icon.toString() !== ""   // the panel has an icon url set
                        readonly property real inset: 10
                        readonly property bool closable: !!panel && panel.closable
                        readonly property real rightInset: inset + (closable ? closeButton.width : 0)

                        // Sized for the heavier weight, so selecting a tab never
                        // moves its neighbours.
                        width: Math.min(220, Math.max(40, Math.ceil(measure.implicitWidth) + (hasIcon ? 20 : 0) + inset + rightInset))
                        height: tabRow.height

                        // Accessibility: screen readers announce this item as a tab with this name.
                        Accessible.role: Accessible.PageTab
                        Accessible.name: label.text
                        Accessible.selected: current
                        Accessible.onPressAction: stack.select(modelData)

                        // The tab's face (Part.Tab): checked when current, focused when
                        // its panel is active.
                        Part {
                            id: tabFace
                            readonly property color panelBackground: tab.panel ? tab.panel.background : "transparent"
                            anchors.fill: parent
                            z: -1
                            kind: Part.Tab
                            theme: stack.theme
                            checked: tab.current
                            focused: tab.active || (tab.current && strip.activeFocus)
                            focusRing: tab.current && strip.activeFocus
                            hovered: tabHover.hovered
                        }

                        // An invisible copy of the title in the heavier weight, only for measuring.
                        Text {
                            id: measure
                            visible: false
                            text: label.text
                            font.family: stack.theme.type.fontFamilyTitle
                            font.pixelSize: stack.theme.type.fontSize
                            font.weight: stack.theme.type.fontWeightStrong
                            font.capitalization: stack.theme.type.titleCapitalization
                            font.letterSpacing: stack.theme.type.titleLetterSpacing
                            renderType: stack.theme.type.textRenderType
                        }

                        // The panel's icon. sourceSize: decode it at 28 px (sharp on 2x screens).
                        Image {
                            id: icon
                            visible: tab.hasIcon
                            source: tab.panel ? tab.panel.icon : ""
                            anchors { left: parent.left; leftMargin: tab.inset; verticalCenter: parent.verticalCenter }
                            width: 14
                            height: 14
                            sourceSize: Qt.size(28, 28)
                            fillMode: Image.PreserveAspectFit
                            opacity: tab.current || tabHover.hovered ? 1 : 0.7
                        }

                        // The title.
                        Text {
                            id: label
                            anchors {
                                left: tab.hasIcon ? icon.right : parent.left
                                leftMargin: tab.hasIcon ? 6 : tab.inset
                                right: parent.right
                                rightMargin: tab.rightInset
                                verticalCenter: parent.verticalCenter
                            }
                            text: tab.panel ? tab.panel.title : tab.modelData
                            elide: Text.ElideRight
                            color: tabFace.ink
                            font.family: stack.theme.type.fontFamilyTitle
                            font.pixelSize: stack.theme.type.fontSize
                            font.weight: tab.current ? stack.theme.type.fontWeightStrong : stack.theme.type.fontWeight
                            font.capitalization: stack.theme.type.titleCapitalization
                            font.letterSpacing: stack.theme.type.titleLetterSpacing
                            renderType: stack.theme.type.textRenderType
                        }

                        // Reserve the button's space even while it is hidden.
                        IconButton {
                            id: closeButton
                            theme: stack.theme
                            glyph: "close"
                            tip: qsTr("Close")
                            size: 16
                            visible: tab.closable && tabHover.hovered
                            anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                            onClicked: tab.panel.close()
                        }

                        // The pointer handlers below each react to one gesture on the tab. Several
                        // handlers can sit on one item; each picks its own buttons and gestures.
                        HoverHandler { id: tabHover }

                        // Left button: a press selects the tab; a double-click maximizes. With
                        // gesturePolicy DragThreshold, the tap is abandoned once the pointer moves
                        // past the drag threshold, so the DragHandler below takes over.
                        TapHandler {
                            gesturePolicy: TapHandler.DragThreshold
                            onPressedChanged: if (pressed) stack.select(tab.modelData)
                            onDoubleTapped: stack.manager.toggleMaximized(tab.modelData)
                        }

                        // Middle-click closes.
                        TapHandler {
                            acceptedButtons: Qt.MiddleButton
                            onTapped: if (tab.panel && tab.panel.closable) tab.panel.close()
                        }

                        // Right-click opens the tab menu at the pointer.
                        TapHandler {
                            acceptedButtons: Qt.RightButton
                            onTapped: (eventPoint) => {
                                stack.select(tab.modelData);
                                stack.openTabMenu(tab.modelData, tab, eventPoint.position);
                            }
                        }

                        // Dragging the tab starts a panel drag. `target: null` means the handler
                        // doesn't move anything itself; it only reports that a drag started.
                        DragHandler {
                            id: tabDrag
                            target: null
                            enabled: !!tab.panel && tab.panel.movable && !stack._resetDrag
                            onActiveChanged: if (active) stack.beginTabDrag(tab.panel, tabDrag)
                        }
                    }
                }
            }
        }

        // The empty header to the right of the tabs: dragging it moves the whole
        // group (see canDragGroup and groupIds).
        Item {
            id: groupGrip
            objectName: "groupGrip"
            anchors {
                left: tabScroll.left
                leftMargin: Math.min(tabRow.width, tabScroll.width)
                right: tabScroll.right
                top: parent.top
                bottom: parent.bottom
            }
            visible: !stack.solo

            DragHandler {
                id: groupDrag
                target: null
                enabled: stack.canDragGroup && !stack._resetDrag
                onActiveChanged: if (active) stack.beginTabDrag(stack.currentPanel, groupDrag, stack.groupIds())
            }
        }

        // Title bar of a solo (non-tabbable) panel: same gestures as a tab,
        // but there is nothing to select, so no selection indicator.
        Item {
            id: titleBar
            anchors { left: parent.left; right: buttons.visible ? buttons.left : parent.right; top: parent.top; bottom: parent.bottom }
            visible: stack.solo
            readonly property bool hasIcon: !!stack.currentPanel && stack.currentPanel.icon.toString() !== ""

            Image {
                id: titleIcon
                visible: titleBar.hasIcon
                source: stack.currentPanel ? stack.currentPanel.icon : ""
                anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                width: 14
                height: 14
                sourceSize: Qt.size(28, 28)
                fillMode: Image.PreserveAspectFit
            }

            Text {
                anchors {
                    left: titleBar.hasIcon ? titleIcon.right : parent.left
                    leftMargin: titleBar.hasIcon ? 6 : 12
                    right: parent.right
                    rightMargin: 6
                    verticalCenter: parent.verticalCenter
                }
                text: stack.currentPanel ? stack.currentPanel.title : ""
                elide: Text.ElideRight
                color: stack.theme.palette.textSecondary
                font.family: stack.theme.type.fontFamilyTitle
                font.pixelSize: stack.theme.type.fontSize
                renderType: stack.theme.type.textRenderType
            }

            // The same gestures as a tab (see above).
            TapHandler {
                gesturePolicy: TapHandler.DragThreshold
                onPressedChanged: if (pressed) stack.select(stack.currentId)
                onDoubleTapped: stack.manager.toggleMaximized(stack.currentId)
            }

            TapHandler {
                acceptedButtons: Qt.MiddleButton
                onTapped: if (stack.currentPanel.closable) stack.currentPanel.close()
            }

            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: (eventPoint) => {
                    stack.openTabMenu(stack.currentId, titleBar, eventPoint.position);
                }
            }

            DragHandler {
                id: titleDrag
                target: null
                enabled: stack.solo && stack.currentPanel.movable && !stack._resetDrag
                onActiveChanged: if (active) stack.beginTabDrag(stack.currentPanel, titleDrag)
            }
        }

        // Rare actions: shown while the pointer is over this strip (or always,
        // with style.buttonsOnHover off). The tab menu and double-click do the
        // same things without them. Their room is always kept, so tabs don't
        // move when they appear.
        Row {
            id: buttons
            anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
            spacing: 2
            visible: stack.width >= 150         // narrow stacks give the room to their tabs
            // Fades in and out with the hover, instead of `visible`, so their room
            // stays reserved.
            opacity: !stack.style.buttonsOnHover || stripHover.hovered || stack.maximized ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: stack.theme.motion.durationFast } }

            // Pop out: only for a floatable panel, and not for the only panel of a
            // pop-out (it is already in its own window).
            IconButton {
                theme: stack.theme
                glyph: "popout"
                tip: qsTr("Pop out into a new window")
                visible: !!stack.currentPanel && !!stack.manager && stack.manager.canFloat(stack.currentPanel)
                         && (stack.area.isMain || stack.area.panelCount > 1)
                onClicked: stack.manager.popOut(stack.currentId)
            }
            // Maximize / restore: only useful when there is more than one group.
            IconButton {
                theme: stack.theme
                glyph: stack.maximized ? "restore" : "maximize"
                tip: stack.maximized ? qsTr("Restore") : qsTr("Maximize")
                visible: stack.maximized || (stack.style.allowMaximize && stack.area.stackCount > 1)
                onClicked: stack.manager.toggleMaximized(stack.currentId)
            }
            // Close: a tabbed panel has a close button on its tab; a solo one here.
            IconButton {
                theme: stack.theme
                glyph: "close"
                tip: qsTr("Close")
                visible: stack.solo && stack.currentPanel.closable
                onClicked: stack.currentPanel.close()
            }
        }
    }

    // ---------------------------------------------------------------------
    //  Content: the item panels are parented into (see DockArea._placePanels)

    Item {
        id: host
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; top: strip.bottom }
        // `clip: true`: content can't draw outside the panel.
        clip: true
        // Shapes still would once there is no room at all, where Qt draws without a
        // graphics card. (Not `visible`, which the content would notice.)
        opacity: width < 1 || height < 1 ? 0 : 1
    }

    // While the panel is pulled shut (SplitPull.qml) it keeps the size it has at
    // its minimum, and is covered from the side of the line. No panel has to work
    // at less than its minimum. It hangs over the edge of `host` that is moving.
    readonly property SplitPull pull: area._pull
    readonly property bool pulled: pull.stackIds.includes(stackId)
    Binding {
        when: stack.pulled
        target: stack.currentPanel
        property: stack.pull.horizontal ? (stack.pull.afterLine ? "anchors.leftMargin" : "anchors.rightMargin")
                                        : (stack.pull.afterLine ? "anchors.topMargin" : "anchors.bottomMargin")
        value: Math.min(0, (stack.pull.horizontal ? stack.width : stack.height) - stack.pull.minimum)
    }

    // Panel content is clipped to a rectangle. These two pieces, in the
    // colour behind the panels, round off its bottom corners. They are not
    // drawn when that colour is see-through, nor round a panel with a shadow
    // (they would cover it).
    // `a === 1` checks the colour is fully opaque.
    Repeater {
        model: chrome.effectiveRadius > 0 && chrome.overflow === 0 && stack.theme.palette.canvas.a === 1 ? 2 : 0
        // A Shape drawing a quarter-circle "corner cap" in the background colour.
        // The second copy is mirrored (xScale: -1) for the right-hand corner.
        delegate: Shape {
            id: cap
            required property int index
            readonly property real r: chrome.effectiveRadius
            x: index === 0 ? 0 : stack.width - r
            y: stack.height - r
            width: r
            height: r
            preferredRendererType: Shape.CurveRenderer
            transform: Scale { origin.x: cap.r / 2; xScale: cap.index === 0 ? 1 : -1 }
            ShapePath {
                strokeWidth: -1
                fillColor: stack.theme.palette.canvas
                startX: 0
                startY: 0
                PathArc { x: cap.r; y: cap.r; radiusX: cap.r; radiusY: cap.r; direction: PathArc.Counterclockwise }
                PathLine { x: 0; y: cap.r }
                PathLine { x: 0; y: 0 }
            }
        }
    }

    // Where this stack touches the one to its left or above (a theme with no
    // gap) and both are the same colour, a line parts them (Part.PanelDivider).
    // It is drawn over the panel, so it takes no room; a theme that doesn't
    // style the part has no line.
    readonly property var dividers: area.dividers(stackId, area.revision)
    Repeater {
        // The number of lines, not the lines themselves: dragging a split line
        // moves them, and this way they aren't created again at every step.
        model: stack.dividers.length
        delegate: Part {
            required property int index
            // (Empty for a moment when there are fewer lines than before.)
            readonly property var line: stack.dividers[index] || ({ x: 0, y: 0, width: 0, height: 0 })
            x: line.x
            y: line.y
            width: line.width
            height: line.height
            kind: Part.PanelDivider
            theme: stack.area.theme
        }
    }

    // Observes presses on the content to track the active panel. A
    // PointHandler only takes passive grabs, so the content still gets every
    // event (a TapHandler here would swallow clicks).
    Item {
        anchors.fill: host
        PointHandler {
            acceptedButtons: Qt.AllButtons
            onActiveChanged: {
                if (active && stack.currentPanel && stack.manager)
                    stack.manager.activePanel = stack.currentPanel;
            }
        }
    }

    // The tab's context menu, made the first time it is asked for: most tab
    // groups never need one. One menu per stack, re-pointed at the right panel
    // each time it opens.
    property Menu _tabMenu: null
    function openTabMenu(panelId: string, item: Item, at: point) {
        if (!_tabMenu)
            // `x as Menu` is a cast: x typed as a Menu (or null if it isn't one).
            _tabMenu = tabMenuComponent.createObject(stack) as Menu;
        (_tabMenu as TabMenu).panelId = panelId;
        _tabMenu.popup(item, at.x, at.y);
    }

    Component { id: tabMenuComponent; TabMenu { } }

    // `component TabMenu: Menu { ... }` defines an *inline component*: a small
    // type that exists only inside this file, used like any other type.
    component TabMenu: Menu {
        id: tabMenu
        property string panelId
        readonly property var panel: stack.manager ? stack.manager.panel(panelId) : null

        MenuItem {
            text: qsTr("Pop Out")
            enabled: !!tabMenu.panel && !!stack.manager && stack.manager.canFloat(tabMenu.panel)
                     && (stack.area.isMain || stack.area.panelCount > 1)
            onTriggered: stack.manager.popOut(tabMenu.panelId)
        }
        MenuItem {
            text: stack.maximized ? qsTr("Restore") : qsTr("Maximize")
            enabled: stack.maximized || (stack.style.allowMaximize && stack.area.stackCount > 1)
            onTriggered: stack.manager.toggleMaximized(tabMenu.panelId)
        }
        MenuSeparator { }
        MenuItem {
            text: qsTr("Close")
            enabled: !!tabMenu.panel && tabMenu.panel.closable
            onTriggered: stack.manager.closePanel(tabMenu.panelId)
        }
    }

    // A small square button for the tab strip (pop out, maximize, close). Also
    // an inline component; it reads colours from the docking `style`.
    component IconButton: Item {
        id: button
        required property ThemeInstance theme
        property string glyph                  // an Icon name: close | popout | maximize | restore
        property string tip
        property real size: 20
        // A signal: whoever uses the button reacts with `onClicked: ...`.
        signal clicked()

        width: size
        height: size

        Accessible.role: Accessible.Button
        Accessible.name: tip
        Accessible.onPressAction: clicked()

        // The button's face (Part.ToolButton).
        Part {
            id: face
            anchors.fill: parent
            kind: Part.ToolButton
            theme: button.theme
            hovered: hover.hovered
            pressed: tap.pressed
        }

        Icon {
            anchors.centerIn: parent
            theme: button.theme
            scale: face.squish
            name: button.glyph
            size: 12
            color: hover.hovered ? button.theme.palette.text : button.theme.palette.textSecondary
        }

        HoverHandler { id: hover }
        TapHandler { id: tap; onTapped: button.clicked() }
        Tip { text: button.tip; shown: hover.hovered; pressed: tap.pressed }
    }
}
