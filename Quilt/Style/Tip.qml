pragma ComponentBehavior: Bound
import QtQuick
import Quilt.Style

// A tooltip for its parent that only exists while it is wanted:
//
//     HoverHandler { id: hover }
//     Tip { text: "Pop out"; shown: hover.hovered; pressed: tap.pressed }
//
// A press puts it away, and it stays away until the pointer has left and
// come back: a tooltip never covers what the click just opened.
//
// Why a Loader: a ToolTip is a popup, and creating one for every row of a
// long inspector would be costly. A Loader creates its `sourceComponent`
// only while `active` is true, and destroys it when it goes false.
Loader {
    id: tip

    property string text                // the tooltip's text; an empty text shows nothing
    property bool shown: false          // whether the tooltip is wanted now (typically: the parent is hovered)
    property bool pressed: false        // the parent is being pressed
    property bool immediate: false      // skip the delay (an error the user must see now)
    property string styleName           // a tooltip style of the theme's own (see ToolTip)

    // True from a press until the pointer leaves: the tooltip stays away.
    property bool _dismissed: false
    onPressedChanged: if (pressed) _dismissed = true
    onShownChanged: if (!shown) _dismissed = false

    // The tooltip exists only while all three hold.
    active: shown && text !== "" && !_dismissed
    sourceComponent: ToolTip {
        // Shown next to the Tip's parent (the item it describes), not the Loader.
        parent: tip.parent
        text: tip.text
        styleName: tip.styleName
        visible: true
        // "Warm" tooltips: once one has shown, the next comes without the wait.
        // `Theme._toolTipSeen` records when any tooltip last opened or closed, so
        // every Tip in the app shares the "warm" state.
        delay: tip.immediate || Date.now() - Theme._toolTipSeen < 1500 ? 0 : Theme.toolTipDelay
        onOpened: Theme._toolTipSeen = Date.now()
        onClosed: Theme._toolTipSeen = Date.now()
    }
}
