// `pragma ComponentBehavior: Bound` tells QML that inline components and
// delegates in this file only see their own context explicitly (ids of the
// enclosing file via `required property` or by id). It makes code faster and
// lets the QML compiler check it.
pragma ComponentBehavior: Bound
import QtQuick
import Quilt.Style
import QtQuick.Templates as T

// A dropdown or context menu. Fill it with Actions, MenuItems,
// MenuSeparators and nested Menus, as with Qt's Menu:
//
//     Menu {
//         Action { text: "Reset"; shortcut: "Ctrl+R"; onTriggered: reset() }
//         MenuSeparator { }
//         Menu { title: "More"; Action { text: "…" } }
//     }
//
// Built on T.Menu, the Qt Quick *template* for menus: the template supplies
// the behaviour (opening, closing, keyboard navigation, sub-menus); this file
// supplies only the look (contentItem, background, delegate, sizing).
T.Menu {
    id: control

    // The theme this control draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    // The width of the widest row, measured each time the menu opens.
    property real _itemWidth: 0

    // Size to the widest row, and line the labels up when any row has a tick.
    // `count` and `itemAt(i)` come from T.Menu: the number of rows and row i.
    function _measure() {
        let widest = 0, ticks = false;
        for (let i = 0; i < count; ++i) {
            // `x as MenuItem` is a type cast: it gives x as a MenuItem, or null if x
            // isn't one (a separator, say).
            const item = itemAt(i) as MenuItem;
            if (item && item.checkable)
                ticks = true;
        }
        for (let i = 0; i < count; ++i) {
            const item = itemAt(i);
            if (!item)
                continue;
            const row = item as MenuItem;
            if (row)
                // Room for the tick, so labels line up whether or not their row is ticked.
                row.leadingWidth = ticks ? 18 : 0;
            widest = Math.max(widest, item.implicitWidth);
        }
        _itemWidth = widest;
    }

    // The standard sizing rule of every Qt Quick template: as big as the
    // background or the content plus padding, whichever is larger. Every control
    // built on a template in Quilt has these two lines.
    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset, contentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset, contentHeight + topPadding + bottomPadding)

    margins: 4   // keep at least 4 px from the window's edges
    padding: 4   // space between the menu's edge and its rows
    overlap: 4   // a sub-menu overlaps its parent menu by 4 px
    popupType: Theme.popupType   // inside the window, or a real window of its own (Theme.popupType)

    // `onAboutToShow` runs just before the menu opens.
    onAboutToShow: _measure()

    // What an Action inside the menu is shown as: one MenuItem per Action.
    delegate: MenuItem { }

    // The rows are shown in a ListView over the template's `contentModel` (the
    // items declared in the menu). It scrolls only when the menu is taller than
    // the window allows.
    contentItem: ListView {
        implicitWidth: control._itemWidth
        implicitHeight: contentHeight
        model: control.contentModel
        interactive: Window.window
                     ? contentHeight + control.topPadding + control.bottomPadding > control.height
                     : false
        clip: true
        currentIndex: control.currentIndex
        boundsBehavior: Flickable.StopAtBounds
    }

    // Fade in and out instead of popping.
    enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: control.theme.motion.durationFast } }
    exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: control.theme.motion.durationFast } }

    background: Part {
        kind: Part.Popup
        theme: control.theme
        implicitWidth: 160
        implicitHeight: 8
    }

    // Behind a modal menu, the rest of the window is dimmed with the theme's
    // scrim; behind an ordinary one, nothing is drawn. (T.Overlay is the layer
    // popups are shown in.)
    T.Overlay.modal: Rectangle { color: control.theme.palette.scrim }
    T.Overlay.modeless: Item { }
}
