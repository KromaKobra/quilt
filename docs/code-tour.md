# A tour of the code

This page is a map for reading Quilt's source. It lists every file and what it does, then follows five things a user does (open the app, drag a tab, resize a split line, drag a number, type a formula, switch theme) through the code, step by step, naming the file and function at each step.

Read the [glossary](glossary.md) first if words like *stack*, *handle* or *transaction* are unfamiliar, and the [QML primer](qml-primer.md) if the syntax is. For the reasoning behind the design, see [architecture](architecture.md).

Every source file starts with a header comment explaining what it is and how it works, so the best way to use this page is with the code open beside it.

- [The repository](#the-repository)
- [The files of each module](#the-files-of-each-module)
- [Walkthrough 1: the app starts](#walkthrough-1-the-app-starts)
- [Walkthrough 2: dragging a tab to split a panel](#walkthrough-2-dragging-a-tab-to-split-a-panel)
- [Walkthrough 3: dragging a split line](#walkthrough-3-dragging-a-split-line)
- [Walkthrough 4: dragging a number](#walkthrough-4-dragging-a-number)
- [Walkthrough 5: typing a formula](#walkthrough-5-typing-a-formula)
- [Walkthrough 6: switching to the light theme](#walkthrough-6-switching-to-the-light-theme)
- [Where to look when…](#where-to-look-when)

## The repository

```
Quilt/                  the library: four QML modules (copy this folder into an app)
  *.qml, LayoutTree.js    Quilt           docking
  Style/                  Quilt.Style     the theme, and the pieces everything draws with
  Controls/               Quilt.Controls  value controls, the property grid, window chrome
  Params/                 Quilt.Params    the optional parameter engine
  qmldir (in each)        each module's list of types (see the QML primer §15)
  CMakeLists.txt (each)   only for compiling Quilt into a C++ app
examples/               apps to run and read: minimal, gallery, sandbox, try-theme, cpp-host/
tests/                  automated tests (Qt Quick Test), one file per area
bench/                  timing benchmarks
tools/quiltshot/        a C++ helper that takes scripted screenshots
docs/                   this documentation
run-tests.sh            lint + tests          run-bench.sh   benchmarks
```

How the modules use each other (an arrow points at what is used):

```
                 ┌──────────────┐
                 │ Quilt.Style  │  Theme, Face, Surface, Icon, Menu, ToolTip, …
                 └──────▲───────┘
            ┌───────────┴────────────┐
   ┌────────┴────────┐     ┌─────────┴────────┐     ┌──────────────┐
   │ Quilt (docking) │     │ Quilt.Controls   │◄────│ Quilt.Params │
   └─────────────────┘     └──────────────────┘     └──────────────┘
```

Docking and the controls never import each other. That is why an app can use one without the other.

## The files of each module

Sizes are approximate lines of code, not counting comments and blank lines. ★ marks the files to read first in each module.

### `Quilt/`: docking

| File | Lines | What it does |
|---|---|---|
| ★ `LayoutTree.js` | 750 | **The layout engine.** The layout tree as plain JS objects, and pure functions over it: parse and save, insert, split, remove, place by hint, lay out into rectangles, resize, find lines of handles, hit-test drops. No Qt types, so it is unit-tested alone |
| ★ `DockArea.qml` | 470 | **One docking surface** (one per window). Owns that window's tree, turns it into a `DockStack` per tab group, moves panels into them, handles drops and split-line drags. The first area created makes the `DockManager` and becomes the main area |
| `DockManager.qml` | 400 | **State shared by all areas**: every panel, area and pop-out window; opening, closing and moving panels between areas; the drag session; save, restore, autosave |
| `DockStack.qml` | 440 | **One tab group on screen**: the tab strip (tabs, or a plain title bar for a solo panel), the pop-out/maximize/close buttons, the tab menu, and `host`, the item panels are parented into |
| `SplitHandles.qml` | 75 | **Every split line of an area**, as one item: hover highlight, cursor and dragging. Calls `DockArea.beginResize()`/`resize()`/`endResize()` |
| `DockPanel.qml` | 35 | **The app's panel**: configuration (id, title, hints, restrictions, size limits) plus its content |
| `DockWindow.qml` | 25 | **The pop-out window**: an `ApplicationWindow` holding a secondary `DockArea` |
| `DockStyle.qml` | 30 | Docking's colours and sizes, defaulting to theme tokens |
| `Dock.qml` | 5 | Enums: `Dock.Left`, `Dock.ReturnPanels`, … |

### `Quilt/Style/`: the theme and drawing

| File | What it does |
|---|---|
| ★ `Theme.qml` | **The singleton every file reads**: colour, size, timing and behaviour tokens, each bound to the current `ThemeSpec`. Also the helpers `alpha()`, `mix()`, `stepFactor()` |
| `ThemeSpec.qml` | **A theme as data**: every token's value (Quilt's own look by default) and a `Skins` of painters |
| `Skins.qml` | The painter slots a theme may fill: `field`, `button`, `panel`, `popup`, `check`, … |
| ★ `Paint.js` | **How hosts get painters**: `apply()` creates a theme's painter inside a host; `ring()` and `flash()` create the focus ring and the correction flash on first use. Its header explains hosts and painters |
| `Face.qml` | **Host** for the body of anything pressed or typed into: fields, buttons, segments, menu rows. Its `fill` is every control's background colour |
| `Surface.qml` | **Host** for large backgrounds: the window canvas, a docked panel, a popup, the title bar |
| `FocusRing.qml`, `CheckIndicator.qml`, `SwitchIndicator.qml`, `Track.qml`, `Thumb.qml`, `DialFace.qml`, `Spinner.qml`, `TabFace.qml`, `Rule.qml` | **Hosts** for one part each: the focus ring, a checkbox's box, a switch, a slider/progress track, a slider handle, a knob's dial, a busy wheel, a tab's underline, a separator line |
| `WindowOverlay.qml` | A theme's optional layer over a whole window (scanlines, grain) |
| `Flash.qml` | The brief accent flash when Quilt corrected an entry (internal) |
| `Icon.qml`, `Icons.js` | Line glyphs drawn from SVG paths on a 12-unit grid, and the table of paths |
| `Menu.qml`, `MenuItem.qml`, `MenuSeparator.qml`, `Action.qml` | Qt's menu types in Quilt's look; checkable ones always show the app's state |
| `ToolTip.qml`, `Tip.qml` | A themed tooltip, and `Tip`, which creates one only while it is wanted |
| `PopupBackground.qml` | The surface of anything that floats, with an optional soft shadow |
| `Rebind.qml` | Makes a property re-read its binding (fixes stale stock checkboxes) |

### `Quilt/Controls/`: controls and the property grid

| File | What it does |
|---|---|
| ★ `ValueEdit.qml` | **The value plumbing inside every value control**: the edit transaction (`begin`/`set`/`end`/`instant`/`step`), reading state from a parameter object, and writing the control's value through a `Binding` so the app's own binding comes back after each edit |
| ★ `NumberField.qml` | **The keystone control**: drag, type (with arithmetic) or step a number; also the slider and stepper of the inspector |
| `Expr.js` | **The expression language**: tokenizer, parser and evaluator for typed arithmetic and formulas. Never uses `eval` |
| `Expression.qml` | A singleton exposing `Expr.js` to apps (`Expression.evaluate(…)`) |
| `TextField.qml`, `TextArea.qml` | One and several lines of text, with commit on Enter / focus loss and revert on Esc |
| `CheckBox.qml`, `Switch.qml`, `SegmentedButton.qml`, `ComboBox.qml` | Choices: a yes/no property, a feature on/off, one of a few, one of many |
| `Slider.qml`, `Knob.qml` | Continuous values outside the grid: track-and-thumb, and rotary |
| `VectorField.qml` | 2–4 numbers (a position, a size) as a row of `NumberField`s sharing one transaction |
| `ColorField.qml`, `ColorPicker.qml`, `ColorUtil.js`, `ColorHistory.qml` | A colour: swatch, hex and opacity in the row; the HSV picker popup; hex parsing; the shared recent-colours list |
| `DateField.qml` | A date and/or time as editable segments, with a month popup |
| ★ `Inspector.qml` | **The property grid**: a scrolling column, the shared label column and its divider, filtering, and *generated rows* from a model of parameter objects |
| `Section.qml` | A collapsible heading; keeps counts of modified and matching rows |
| `PropertyRow.qml` | One row: the label (click = activate, drag = scrub), the modified dot, the control's slot, the row menu |
| `Param.qml` | The parameter-state enum: `Param.Normal`, `Driven`, `Mixed`, `Invalid` |
| `FieldFrame.qml` | A field's background: a `Face` in the Field role with a focus ring |
| `PressOutside.qml` | While a field is being typed into, notices a press anywhere else in the window so the text is applied first |
| `Caret.qml` | A theme's custom text cursor |
| `Clipboard.qml` | Plain-text clipboard access from QML |
| `Button.qml`, `IconButton.qml`, `Label.qml`, `ScrollBar.qml`, `ProgressBar.qml`, `BusyIndicator.qml` | Supporting controls, themed |
| `ApplicationWindow.qml`, `TitleBar.qml`, `MenuBar.qml`, `MenuBarItem.qml` | Window chrome: a themed window; a title bar with menus, window buttons, and moving/resizing for frameless windows |

### `Quilt/Params/`: the optional parameter engine

| File | What it does |
|---|---|
| `Parameter.qml` | One value: name, value, default, expression, hints for its control. Implements everything a control looks for in a parameter object |
| ★ `ParameterSet.qml` | **The engine**: finds parameters by name, resolves the names in expressions, re-evaluates dependants in order, refuses cycles, saves and restores everything for undo |
| `MergedParameter.qml` | Several parameters shown as one, for a multiple selection (`Mixed` when they differ) |

## Walkthrough 1: the app starts

*An app declares a `DockArea` with three `DockPanel`s inside. What happens when it loads?*

```
DockArea created
  └─ Component.onCompleted                              DockArea.qml
       ├─ no manager yet → create a DockManager         (this area becomes the main area)
       ├─ manager.addPanel(p) for each declared panel   DockManager.qml: registry
       └─ manager.loadSaved() || manager.resetLayout()
            └─ resetLayout()                            DockManager.qml
                 ├─ Tree.parse(defaultLayout)           LayoutTree.js (if the app gave one)
                 ├─ Tree.placeByHint(root, id, hint)    LayoutTree.js, once per remaining panel
                 └─ mainArea.mutate(() => root)         DockArea.qml
                      ├─ root = the new tree; revision += 1
                      └─ _sync()
                           ├─ stackModel.append({stackId}) for each new stack
                           │    └─ the Repeater creates a DockStack for it      DockStack.qml
                           ├─ _placePanels(): panel.parent = stack.contentHost  (re-parenting)
                           └─ stackModel.remove(…) for stacks that are gone
```

1. **The area starts up.** `DockArea`'s `Component.onCompleted` runs once it exists. A DockArea in the app's own window is created without a `manager`, so it makes one from its `managerComponent` and becomes the main area.
2. **Panels are registered.** The panels declared inside the area are in its `panels` list (the default property). `DockManager.addPanel()` records each by id, in declaration order.
3. **A layout is chosen.** If autosave is on and something was saved, `loadSaved()` → `restoreLayout()` rebuilds it. Otherwise `resetLayout()` parses `defaultLayout` (if any) and places every remaining panel with `Tree.placeByHint()`: centre panels first, then edge panels around them.
4. **The tree is installed.** `mutate()` is the only way a tree changes. It stores the new root and bumps `revision`, which re-runs every binding that reads the tree (`geometry`, `title`, the stacks' `info`, …), then calls `_sync()`.
5. **Tab groups appear.** `_sync()` adds one `stackModel` entry per new stack. The `Repeater` creates a `DockStack` for each, and the stack positions itself from `area.geometry.rects[stackId]` (computed by `Tree.computeLayout()`).
6. **Panels move in.** `_placePanels()` sets each panel's `parent` to its stack's `contentHost` and shows only the current tab.

## Walkthrough 2: dragging a tab to split a panel

*The user drags the "Timeline" tab onto the right edge of the "Viewport" panel and lets go.*

```
DockStack: DragHandler on the tab becomes active
  └─ beginTabDrag(panel)                     DockStack.qml: snapshot the content (grabToImage)
       └─ runDrag() → area.startDrag()       DockArea.qml
            ├─ manager.beginDrag(panel)      DockManager.qml: dragPanel = Timeline
            └─ dragProxy.Drag.active = true  the platform drag loop starts
                                                    ┊ while the pointer moves:
DropArea.onPositionChanged ──► area.dragMoved(x, y)          DockArea.qml
                                 ├─ manager.trackDrag(...)    remember where the pointer was
                                 ├─ Tree.hitTest(...)         LayoutTree.js → { kind: "split", side: "right", … }
                                 └─ _target = t  ──► _previewRect ──► the preview Rectangle moves there
                                                    ┊ the user releases:
DropArea.onDropped ──► area.dropped() ──► manager.proposeDrop(area, target)
dragProxy Drag.onDragFinished ──► manager.finishDrag(action)  DockManager.qml
                                    └─ Qt.callLater(movePanel(...))
                                         ├─ source area: mutate(Tree.removePanel)
                                         └─ target area: mutate(Tree.applyDrop)   → splitAt(...)
                                              └─ _sync() → a new DockStack; the panel is re-parented into it
```

1. **The drag starts.** Each tab in `DockStack.qml` has a `DragHandler`. Once the pointer passes the drag threshold it becomes active and calls `beginTabDrag()`, which takes a small snapshot of the panel's content for the drag image.
2. **The platform drag runs.** `DockArea.startDrag()` records the panel in `manager.dragPanel` and sets `Drag.active` on the area's invisible `dragProxy`. With `Drag.Automatic`, that hands control to the operating system's drag-and-drop, the only mechanism that can cross windows on Wayland.
3. **The drop target follows the pointer.** Each area's `DropArea` reports every move to `dragMoved()`. That asks `Tree.hitTest()` what a drop at that point would do. Over the outer quarter of the Viewport's right side the answer is "split that stack, panel on the right". The area stores it as `_target`, and the preview rectangle (bound to `_previewRect`) glides to the half the panel will take.
4. **The user lets go.** The `DropArea`'s `onDropped` calls `dropped()`, which hands the target to `manager.proposeDrop()`. Then the platform reports the drag finished, and `manager.finishDrag()` runs.
5. **The layout changes, after the drag loop.** `finishDrag()` schedules `movePanel()` with `Qt.callLater`, so nothing is rebuilt while the system's drag loop is still unwinding. `movePanel()` removes the panel from its old area's tree and calls `Tree.applyDrop()` on the target area's tree, which calls `splitAt()`. `mutate()` → `_sync()` creates the new tab group and re-parents the Timeline into it; its content never notices.

If the user had released outside every window instead, no area would have proposed a drop. `finishDrag()` then checks where the pointer was last seen (`_leftWindow()`): near a window border means "torn off", so it calls `popOut()`. Otherwise (Esc, say) it does nothing.

## Walkthrough 3: dragging a split line

*In a 2×2 grid, the user drags the middle vertical line to the right.*

```
SplitHandles: HoverHandler → area.handleAt(x, y) → hoverKey → `lines` highlighted
SplitHandles: DragHandler active
  └─ area.beginResize(x, y, ctrl)                   DockArea.qml
       ├─ (Ctrl) Tree.isolateSegment(...)            re-shape the tree so the segment is its own handle
       ├─ Tree.linkedHandles(geometry, key)          every handle on the same straight line
       ├─ Tree.beginResize(...) per handle           sizes and limits at the start
       └─ Tree.snapCandidates(...)                   lines it could snap onto
  every move: area.resize(pointer − press)
       ├─ Tree.lineRange(states)                     how far the whole line may go
       ├─ snap to a candidate within snapDistance
       ├─ Tree.applyLineResize(states, d)            new weights for each handle's two neighbours
       └─ _geometryRevision += 1  ──► `geometry` recomputed ──► every DockStack moves to its new rect
  release: area.endResize() → manager.layoutChanged() (autosave)
```

The one `SplitHandles` item covers the whole area, but its `containmentMask` only claims points over a handle, so every other click goes through to the panels. Only weights change during the drag; the stacks (and panels) are never recreated, which is why the move is smooth.

## Walkthrough 4: dragging a number

*The app has `NumberField { value: box.size; onEdited: v => box.size = v }`. The user drags it sideways, then releases.*

```
NumberField MouseArea.onPressed            remember where (pressX)
MouseArea.onPositionChanged                moved ≥ Theme.dragThreshold, more sideways than vertical?
  └─ scrubBegin()                          NumberField.qml
       └─ edit.begin()                     ValueEdit.qml: startValue = current; param?.beginEdit(); emit editStarted()
  each move: scrubBy(dx)
       ├─ travel → new value, clamped, rounded to the step
       └─ edit.set(v)                      ValueEdit.qml
            └─ _commit(v)
                 ├─ no param: _write(v)    a Binding sets the control's `value` (the app's binding set aside)
                 ├─ owner.edited(v)  ──►   the app's onEdited: box.size = v
                 └─ _resync()              the Binding switches off: the app's `value: box.size` returns,
                                           and the field shows what box.size now holds
MouseArea.onReleased → scrubEnd(true) → edit.end(true)
                                           param?.endEdit(true); emit editFinished(true)
```

1. **Click or drag?** `NumberField`'s `MouseArea` waits until the pointer has moved `Theme.dragThreshold` (3 px). Mostly sideways is a scrub; mostly vertical is neither (so scrolling past is safe). A press and release with no drag starts typing instead.
2. **The transaction opens.** `scrubBegin()` calls `edit.begin()` in `ValueEdit`. That remembers the value as `startValue` (for Esc) and emits `editStarted()`. The app could open an undo step here.
3. **Each move reports a value.** `scrubBy()` converts pointer travel into a value (one field width covers the range of a slider; 2 px is one step otherwise), clamps it, and rounds it to the step. `edit.set(v)` then writes and reports it:
   - `_write(v)` switches on a `Binding` that sets the control's `value`, temporarily overriding the app's `value: box.size` binding, so the field shows the new number this frame.
   - `owner.edited(v)` emits the signal; the app's handler stores `box.size = v`.
   - `_resync()` switches the `Binding` off again. Because of `restoreMode: Binding.RestoreBinding`, Qt puts the app's `value: box.size` binding back and evaluates it. If the app clamped the size to 400, the field now shows 400.
4. **The transaction closes.** Releasing calls `scrubEnd(true)` → `edit.end(true)`, which emits `editFinished(true)`. Pressing Esc during the drag instead calls `edit.end(false)`, which writes `startValue` back (as one more `edited`) before `editFinished(false)`.

With a parameter object (`param: someParameter`) the same steps call `param.beginEdit()`, `param.setValue(v)` and `param.endEdit(committed)` instead, and a second `Binding` (`_follow`) keeps the control's value bound to `param.value`.

## Walkthrough 5: typing a formula

*In `examples/sandbox.qml`, the user selects the card, clicks its Rotation field, types `=cube.rotation * 2` and presses Enter. The field is bound to a `Quilt.Params` parameter.*

```
NumberField: click → beginEdit() → the TextInput appears
Enter → commitEdit()                                   NumberField.qml
  └─ text starts with "=" → edit.setExpression("cube.rotation * 2")     ValueEdit.qml
       └─ param.setExpression(text)                    MergedParameter → Parameter.qml (card.rotation)
            └─ expression changes → onExpressionChanged
                 └─ parameterSet._expressionChanged(p)                  ParameterSet.qml
                      ├─ _parse(p) → Expression.parse → Expr.js: tokenize → parseTokens → AST
                      ├─ _cyclic(p)  (does it read itself?)
                      ├─ _propagate([p]) → _evaluate(p)
                      │    └─ Expression.run(ast, { resolve: name → _number(p, name) })
                      │         └─ _lookup("cube.rotation") → the cube's Parameter → its value
                      │    p.value = result
                      └─ _retryInvalid()  (anything that failed before gets another try)
NumberField's `_follow` Binding: value follows param.value → shows the result
param.state is now Param.Driven → violet text and the ƒ badge
```

From then on, whenever the cube's rotation changes, `ParameterSet._valueChanged()` → `_propagate()` finds every parameter that reads it (through `_readers`, built by `_index()`) and re-evaluates them in dependency order, so the card follows.

## Walkthrough 6: switching to the light theme

*A menu item runs `Theme.dark = false`.*

```
Theme.dark = false                          Theme.qml
  └─ onDarkChanged → _syncMode()
       └─ _look().dark = false              the current ThemeSpec learns the mode
            └─ every ThemeSpec colour `dark ? "#…" : "#…"` re-evaluates      ThemeSpec.qml
                 └─ every Theme token `_look().surface`, … re-evaluates      Theme.qml
                      ├─ Face.fill, Surface.fill, Text colours, …            (bindings in every control)
                      └─ DockStyle.panel: Theme.surface, …                   (docking)
```

No code walks the interface to repaint it: every colour in Quilt is a binding that ends at a `Theme` token, so changing one value at the top updates everything that depends on it. Switching to another theme (`Theme.spec = paper`) works the same way, one level higher.

## Where to look when…

| Symptom | Start in |
|---|---|
| A panel starts in the wrong place | `DockManager.resetLayout()`, `LayoutTree.placeByHint()` |
| A drop lands somewhere unexpected, or shows the wrong preview | `LayoutTree.hitTest()`, `applyDrop()`, `DockArea.dragMoved()` |
| A drag cancels instead of popping out (or the reverse) | `DockManager.finishDrag()`, `_leftWindow()`; run with `QT_LOGGING_RULES="quilt.drag.debug=true"` |
| Panels end up the wrong size | `LayoutTree.limits()`, `distribute()`, `computeLayout()` |
| A split line moves the wrong panels | `LayoutTree.linkedHandles()`, `sharedCuts()`, `isolateSegment()` |
| A saved layout doesn't come back right | `DockManager.saveLayout()`, `restoreLayout()`, `LayoutTree.parse()` |
| A control shows a stale or wrong value | `ValueEdit.qml` (`_write`, `_resync`, `_follow`) |
| Undo steps are split or merged wrongly | `ValueEdit.begin()`/`end()`/`step()`, and the control's calls to them |
| Typed text is read wrongly | `NumberField._parse()`, `Expr.js` (`compute`, `tokenize`, `parseTokens`) |
| A linked value doesn't update | `ParameterSet._lookup()`, `_index()`, `_propagate()` |
| Generated inspector rows are wrong | `Inspector._kind()`, `_component()`, `_readHints()`, `_applyHints()` |
| A colour or size is wrong | `Theme.qml`, `ThemeSpec.qml`, then the host (`Face.qml`, `Surface.qml`, …) |
| A theme's painter misbehaves | `Paint.js`, the host type, `Skins.qml` |
</content>
</invoke>
