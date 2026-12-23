# Docking API

[Documentation](../README.md) · [Guide](../docking.md)

[DockArea (Item)](#dockarea-item) · [DockPanel (Item)](#dockpanel-item) · [DockWindow (ApplicationWindow)](#dockwindow-applicationwindow) · [Dock (enums)](#dock-enums) · [DockStyle](#dockstyle)

## DockArea (Item)

Configuration. Set these on the main area:

| Property | Type | Default | |
|---|---|---|---|
| *(default)* `panels` | `list<DockPanel>` | | The panels |
| `defaultLayout` | `var` | `null` | Starting layout (JSON tree, see [initial layout](../docking.md#initial-layout)) |
| `style` | `DockStyle` | `DockStyle {}` | [Layout metrics and behaviour](#dockstyle) |
| `windowComponent` | `Component` | `null` (uses `DockWindow`) | Creates pop-out windows |
| `allowPopOut` | `bool` | `true` | Pop-out windows allowed at all |
| `windowClosePolicy` | `int` | `Dock.ReturnPanels` | Or `Dock.ClosePanels` |
| `autoSaveKey` | `string` | `""` | Enables autosave under this key |

Read-only:

| Property | Type | |
|---|---|---|
| `resizing` | `bool` | True during an active split drag. Release or cancellation clears it. |
| `settling` | `bool` | True while panels spring back after they were pulled past their minimum and let go |
| `isMain` | `bool` | This is the main area |
| `activePanel` | `DockPanel` | Last panel the user interacted with |
| `minimumWidth`, `minimumHeight` | `real` | Smallest size that fits the docked panels |
| `title` | `string` | Titles of the visible tabs, joined with " · " |
| `panelCount`, `stackCount` | `int` | Open panels / tab groups in this area |
| `manager` | `var` | The shared manager (advanced use) |

Methods (on any area; they act on the whole docking system):

| Method | |
|---|---|
| `panel(id)` | The `DockPanel` with that id, or `null` |
| `openPanel(id)` | Open and raise |
| `closePanel(id[, side])` | Close. The neighbour on `side` (`"left"`, `"right"`, `"top"` or `"bottom"`) gets the space, if there is one |
| `closePanels(ids[, side])` | Close several as one change to the layout |
| `popOut(id[, geometry])` | Move into a new window. Returns its `DockArea`, or `null` if not allowed. `geometry` has any of `x`, `y`, `width`, `height`, `maximized` and `id`, a `windowId` for the window to have if no other has it |
| `raiseWindow()` | Bring the window this area is in to the front, also when it is minimized |
| `toggleMaximized(id)` | Maximize the panel's tab group within its window, or restore it |
| `saveLayout()` | Returns the layout object |
| `restoreLayout(objOrJson[, options])` | Returns `true` on success. Pop-out windows in it that are open stay open. With `options.keepGeometry` they also stay where they are |
| `resetLayout()` | Back to `defaultLayout` plus hints |
| `addPanel(panel[, open])` | Register a runtime-created panel. Opens it unless `open` is false (default: `openOnStart`) |
| `removePanel(id[, side])` | Close and unregister. Doesn't destroy the panel |

Signals, emitted on the main area for every window:

| Signal | |
|---|---|
| `layoutChanged()` | After any change |
| `panelsPulledShut(event)` | A split line was let go with panels [pulled shut](../docking.md#closing-a-panel-by-its-edge). `event` has `panelIds`, `side` (who gets the space) and `accepted`. Set `accepted` to false to keep the panels or close them yourself |
| `popOutClosing(event)` | The user is closing a [pop-out window](../docking.md#pop-out-windows). `event` has `window`, `panelIds` and `accepted`. Set `accepted` to false to keep it open, or to close or move its panels yourself |

Multi-tab strips are a single keyboard stop. Use Left and Right to cycle or Home and End to select the first or last tab.

## DockPanel (Item)

| Property | Type | Default | |
|---|---|---|---|
| `panelId` | `string` | required | Unique, stable id |
| `title` | `string` | `panelId` | Tab text |
| `icon` | `url` | | Tab icon |
| `area` | `int` | `Dock.Center` | Placement hint |
| `areaSize` | `real` | `0.25` | Fraction of the window for edge hints |
| `openOnStart` | `bool` | `true` | |
| `movable`, `floatable`, `closable`, `tabbable` | `bool` | `true` | Restrictions |
| `minimumWidth`, `minimumHeight` | `real` | `120`, `80` | |
| `maximumWidth`, `maximumHeight` | `real` | infinite | |
| `background` | `color` | `theme.palette.surface` | `"transparent"` to show what's behind |
| `isOpen` | `bool` | read-only | In some window's layout |
| `isCurrent` | `bool` | read-only | The visible tab of its group |
| `isPoppedOut` | `bool` | read-only | In a pop-out window |
| `dockArea` | `DockArea` | read-only | The area showing it, or `null` |

Methods: `open()`, `close()`, `popOut()`, `raise()`.

## DockWindow (ApplicationWindow)

| Property | |
|---|---|
| `manager` | required. Passed in by Quilt |
| `dockArea` | read-only. The window's `DockArea`. It has the main area's theme, whatever the window's own is |
| `windowId` | Names the window in a saved layout. Given by Quilt |
| `mainWindow` | read-only. The main window (its palette and font are copied) |

## Dock (enums)

- `Dock.Center`, `Dock.Left`, `Dock.Right`, `Dock.Top`, `Dock.Bottom`: values for `DockPanel.area`.
- `Dock.ReturnPanels`, `Dock.ClosePanels`: values for `DockArea.windowClosePolicy`.

## DockStyle

Set `style.gap`, `style.buttonsOnHover` and other properties on the main
`DockArea`. Pop-outs share its style. Use [ThemeScope](../theming.md) for colours.

| Property | Default |
| --- | --- |
| `hideSingleTabs` | False by default. Hide single-panel strips including plain titles. Content, minimum sizes and drop targets use the whole stack. Supply your own way to reopen closed panels. |
| `allowMaximize` | True by default. False prevents maximizing a group by button, menu, double-click or method. An already maximized group can still be restored. |
| `gap`, `margin`, `tabHeight` | Theme metrics `gap`, `dockMargin`, `tabHeight`. At `gap: 0` panels touch, and the theme's `panelDivider` line parts those of the same colour |
| `radius` | −1 uses the theme radius |
| `handleGrabSize`, `snapDistance`, `dropIndicatorSize` | 8, 10, 36 px |
| `pullToClose` | False by default. True lets people close the panels along a split line by pulling it past their minimum. |
| `animationDuration`, `easing` | Theme motion `durationLayout`, `easing` |
| `buttonsOnHover` | Theme motion `hoverReveal` |
