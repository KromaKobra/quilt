import QtQuick
import Quilt.Style

// Sizes, timings and behaviour for every DockArea in one docking system.
// The defaults come from the area's theme, so they follow the theme and
// ThemeScope. Override individual values on the main area, e.g.
// `style.gap: 1`, or assign a whole DockStyle { }. Pop-out windows share
// the main area's style.
//
// Colours and fonts are not here: docking draws with the theme's parts
// (Part.Panel, PanelDivider, Tab, TabStrip, Canvas, DropIndicator,
// SplitHandle). To change them, put a ThemeScope on the area or on one panel.
QtObject {
    // The theme the defaults come from; the DockArea sets it to its own.
    property ThemeInstance theme: Theme.instance

    // Metrics
    property real gap: theme.metrics.gap            // space between panels; at 0 they touch, and the theme's panelDivider parts those of the same colour
    property real margin: theme.metrics.dockMargin  // space between the panels and the area's edges
    property real radius: -1                        // corner radius of each panel; negative: the theme's
    property real tabHeight: theme.metrics.tabHeight    // height of the tab strip
    property bool hideSingleTabs: false            // reclaim the strip in one-panel groups
    property bool allowMaximize: true              // allow a group to cover its neighbours
    property real handleGrabSize: 8                 // grab width of split handles, even when gap is 0
    property real snapDistance: 10                  // a dragged split line snaps onto one this close
    property bool pullToClose: false                // pulling a split line well past a panel's minimum closes the panel
    property real dropIndicatorSize: 36             // the "dock at full edge" squares shown while dragging
    property int animationDuration: theme.motion.durationLayout    // 0 disables layout animations
    property int easing: theme.motion.easing        // the animation curve (an Easing type)

    // Pop-out, maximize and close buttons appear when the pointer is over
    // their tab strip. Set false to show them all the time. The theme
    // decides by default.
    property bool buttonsOnHover: theme.motion.hoverReveal
}
