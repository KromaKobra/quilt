# Glossary

Quilt's own words, in plain language. Each entry says what the thing is, and where to find it in the code (`File.qml`) or the docs. For QML terms (property, binding, signal, Component…), see the [QML primer](qml-primer.md).

Jump to: [Docking](#docking) · [Controls and values](#controls-and-values) · [The property grid](#the-property-grid) · [Parameters and expressions](#parameters-and-expressions) · [Theme and drawing](#theme-and-drawing)

## Docking

**Panel** — One dockable piece of an app's window, such as "Inspector" or "Timeline". Declared by the app as a `DockPanel`; its children are its content. Identified by its **panel id** (`panelId`), which must stay the same across versions because saved layouts use it. `DockPanel.qml`

**Dock area** — The surface panels are arranged on: a `DockArea`. The one in the app's own window is the **main area**; it owns the panels and the settings. Every pop-out window contains a **secondary area**. `DockArea.qml`

**Manager** — The single object behind all dock areas of an app (`DockManager`). It knows every panel, area and pop-out window, runs drag and drop, and saves and restores layouts. Created by the main area; apps rarely touch it. `DockManager.qml`

**Layout** — How an area's panels are arranged right now: which panels are in which tab groups, and how big each part is. Stored as a **layout tree**.

**Layout tree** — The layout as plain JavaScript data: a tree whose leaves are stacks and whose inner nodes are splits. `LayoutTree.js`; [architecture](architecture.md#the-layout-model)

```
row                              ┌────────┬──────────┐
├── tabs [outliner]              │outliner│ viewport │
└── column                       │        ├──────────┤
    ├── tabs [viewport]          │        │ timeline │
    └── tabs [timeline]          └────────┴──────────┘
```

**Node** — One element of the layout tree: a stack or a split. Each has a runtime **id** (`stack12`, `split7`) that isn't saved.

**Stack** (or **tab group**) — A leaf of the tree: one or more panels sharing a space, shown as tabs. One of them is the **current** panel, the visible tab. Drawn on screen by a `DockStack`. `DockStack.qml`

**Split** — An inner node of the tree that lays its children side by side: a **row** (left to right) or a **column** (top to bottom).

**Weight** (`size` in the tree) — A node's share of its parent split, from 0 to 1. Siblings' weights add up to 1. Weights, not pixels, so layouts scale with the window.

**Normalize** — Tidying the tree after every change so it follows three rules: no empty stacks, no split with one child, no split directly inside a split of the same direction. `LayoutTree.normalize()`

**Handle** — The gap between two neighbouring children of a split. Dragging it resizes them. Each has a key `"splitId:i"` (the gap after child `i`). Drawn and dragged by `SplitHandles.qml`.

**Line** / **segment** — What the user sees as one straight divider may be several handles end to end (a **line**). A normal drag moves the whole line; a **Ctrl-drag** moves only the **segment** under the pointer. **Snapping** pulls a dragged line into alignment with a segment it is about to continue. [Docking guide §5b](integration.md#5b-resizing-and-split-lines)

**Shared cut** — A place along a long handle where the panels on *both* sides are divided at the same height (or width). A Ctrl-drag breaks the handle there (`isolateSegment`).

**Limits** / **constraints** — A panel's minimum and maximum width and height. A stack takes the strictest limits of its panels; a split adds its children's up. **Distribute** shares space among children by weight without breaking anyone's limits ("water-filling"). `LayoutTree.limits()`, `distribute()`

**Hint** (or **placement hint**) — Where a panel goes when no saved or default layout says: its `area` (`Dock.Center`, `Dock.Left`, …) and `areaSize`. Panels with the same `area` share a tab group. `LayoutTree.placeByHint()`

**Default layout** — An explicit starting arrangement an app can give (`DockArea.defaultLayout`), in the same JSON form as a saved layout.

**Restrictions** — Per-panel switches that are all on by default: `movable` (can be dragged), `floatable` (can be popped out), `closable`, and `tabbable` (can share a tab group).

**Solo** (non-tabbable) panel — A panel with `tabbable: false`. It always has a stack to itself and shows a plain title bar instead of a tab. `canShare()` / `canJoin()` enforce the rule.

**Active panel** — The panel the user last clicked in or switched to. Its tab's underline is drawn in the accent colour. `DockArea.activePanel`

**Maximize** — Showing one tab group over the whole area, temporarily (double-click a tab).

**Pop out** / **pop-out window** — Moving a panel into its own top-level window (a `DockWindow`), which is a full dock area itself. **Tearing off** is popping out by dropping a tab outside every window. `DockWindow.qml`

**Re-parenting** — How panels move: Quilt changes the panel item's `parent` to its new tab group (even in another window) instead of destroying and recreating it, so its content keeps all its state. [Architecture](architecture.md#panels-are-re-parented-never-recreated)

**Parking** — What happens to a closed panel: it is taken out of every layout (`parent = null`, hidden) but kept alive, remembering where it was so `open()` can put it back. `DockManager.parkPanel()`

**Drop target** — What a drop at the pointer would do: join a tab group (`tab`), split a group (`split`), dock along a whole window edge (`edge`), or fill an empty area (`empty`). Worked out by **hit-testing** the pointer position. `LayoutTree.hitTest()`, `applyDrop()`

**Drop preview** — The translucent rectangle showing where a dragged panel will land. **Edge indicators** are the four squares that dock along a whole side.

**Drag proxy** — The invisible item that runs the platform drag for an area. It lives as long as the area so a drag can't lose its owner. `DockArea.qml`

**Autosave** — Saving the layout automatically under `DockArea.autoSaveKey`, and restoring it at the next start.

## Controls and values

**Control** — A Quilt UI element for viewing or editing something: `NumberField`, `CheckBox`, `Button`… A **value control** edits a value; a **supporting control** (`Button`, `Menu`, `ScrollBar`, …) doesn't. `Quilt/Controls/`

**The app owns the value** — Quilt's first rule: controls show the application's value and report edits, and the app decides what to store. After every edit a control re-reads the app's value, so a clamped or refused edit shows what the app really holds. [Controls guide §2](controls-guide.md#2-the-edit-contract)

**Value plumbing** — `ValueEdit`, the one object inside every value control through which every change goes. It runs transactions, reads parameter state, and writes and restores the control's value. `ValueEdit.qml`; [architecture](architecture.md#the-value-plumbing-valueedit)

**Transaction** (or **edit transaction**) — One user gesture from start to end, such as a whole drag. Marked by three signals on every value control: `editStarted()`, `edited(value)` (one or more times), and `editFinished(committed)`. Apps turn one transaction into one undo step.

**Commit** / **cancel** — How a transaction ends: kept (`committed` true: Enter, release, click away) or abandoned (`false`: Esc), in which case the value from before is put back.

**Live** — Whether a control reports every change during a gesture (`live: true`, the default) or only the final value (`live: false`, for values that are expensive to apply). While not live, the control shows a **preview**.

**Interaction grammar** — The set of gestures and keys that mean the same thing on every control: drag to change, click to type, Up/Down to step, Shift ×10, Ctrl ×0.1, Esc to cancel, the wheel only when focused. [Controls design](controls.md#the-interaction-grammar)

**Scrub** — Changing a number by dragging sideways on it (or on its row label). `NumberField.scrubBegin/By/End()`

**Step** — One increment from an arrow key, the wheel or a stepper button. A run of steps is one transaction, closed after a pause.

**Drag threshold** — How far (3 px) the pointer must move before a press counts as a drag rather than a click. `Theme.dragThreshold`

**Soft range** / **hard limits** — On a `NumberField`, `from`/`to` are the soft range (what the slider fill shows and a drag covers; typing can go beyond), and `minimum`/`maximum` are hard limits (what the value can ever be).

**Ranged** field — A `NumberField` with both `from` and `to`: it draws a slider fill. A **stepper** field has − and + buttons (`steppers: true`).

**Flash** — The brief accent flash when Quilt corrected what the user typed (rounded it, clamped it). `Quilt/Style/Flash.qml`

**Rebind** — Making a property re-read its binding after a control changed it, so it shows the app's value again. `Quilt/Style/Rebind.qml`

## The property grid

**Property grid** / **inspector** — The scrolling list of labelled values, usually in a side panel. Made of an `Inspector` holding `Section`s and `PropertyRow`s.

**Row** — A `PropertyRow`: one label and one control. Its **label column** has the same width in every row (the **divider** between labels and values can be dragged), and the **gutter** left of the label holds the modified dot.

**Section** — A collapsible heading over a group of rows. Can remember open/closed between runs (`key`), and can carry an **accessory** (a `Switch`, say) in its header.

**Row menu** — The right-click menu of a row: Reset to Default, Copy / Paste Value, and the linking items (Copy Reference, Paste as Link, Edit / Remove Expression).

**Stacked** — A narrow inspector (under 200 px) puts each label above its control instead of beside it.

**Generated inspector** — An `Inspector` given a `model` (a list of parameter objects) builds its rows itself, choosing a control for each parameter from its `type`. Selecting another object of the same kind keeps the rows (**row reuse**) and only re-points them. [Controls guide §7](controls-guide.md#7-a-generated-inspector)

**Hints** — Extra settings a parameter carries for its control (`from`, `to`, `suffix`, `options`, …). A generated inspector copies each onto the control's property of the same name.

**Delegates** (of an inspector) — The app's own controls for its own value types: `delegates: { "curve": myCurveComponent }`.

## Parameters and expressions

**Parameter object** — Any object describing one value with members controls know about: at least `value` and `setValue(v)`, and optionally `defaultValue`, `state`, `expression`, `message`, `reference`, `beginEdit()`, `endEdit()`, … Passed to a control as `param`. It can be a QML object, a C++ object or a Python object: Quilt only checks which members exist (**duck typing**; also called **the adapter**). [Controls guide §6](controls-guide.md#6-parameter-objects)

**Parameter state** — How a value is shown: **Normal**, **Driven**, **Mixed** or **Invalid** (`Param.Normal`, …). Plus **modified** and **read-only**, which can combine with them. `Quilt/Controls/Param.qml`; [controls guide §5](controls-guide.md#5-parameter-states)

**Modified** — The value differs from its `defaultValue`. Shown as an accent dot left of the label; clicking it resets.

**Driven** — The value is computed by something else (an expression, an animation). Shown in violet with an `ƒ`; it can't be dragged by accident.

**Mixed** — Several objects are selected and their values differ. Shown as the word "Mixed"; typing a value sets it on all of them.

**Invalid** — The last entered text or expression failed. Shown with a red ring; the tooltip says why.

**Message** — A parameter's tooltip text: what drives it, or why it is invalid.

**Expression** — A formula that computes a value, like `width / 2` or `cube.rotation * 2`. Typed into a field after `=`. Quilt parses it with its own small language, never with JavaScript's `eval`. `Quilt/Controls/Expr.js`

**Reference** — The name other expressions use for a parameter (`cube.width`). Copy Reference copies it; **Paste as Link** makes another parameter's expression that name, so it follows.

**AST** (abstract syntax tree) — A parsed expression as nested arrays, ready to evaluate many times: `["bin", "+", ["ref", "width"], ["num", 1]]`. `Expr.js`

**Tokens** — The pieces typed text is first split into (numbers, names, operators) before parsing.

**Units** — Names after a number that multiply it: `5cm` with a unit table `{ cm: 0.01 }`.

**`Quilt.Params`** — The optional module with a ready-made parameter engine: `Parameter` (one value), `ParameterSet` (a group whose expressions can refer to each other) and `MergedParameter` (several parameters shown as one, for a multiple selection). `Quilt/Params/`

**Dependants** / **readers** — The parameters whose expressions read a given one. When a value changes, its dependants are re-evaluated in **dependency order** (each after everything it reads). **Propagation** is that re-evaluation. `ParameterSet._propagate()`

**Cycle** (circular reference) — Expressions that end up reading themselves (`a = b + 1`, `b = a * 2`). Refused: the parameter that closes the cycle becomes Invalid and keeps its last good value.

## Theme and drawing

**Theme** — The one shared set of design values that all of Quilt draws with. `Theme` is a singleton: `Theme.accent`, `Theme.controlHeight`. `Quilt/Style/Theme.qml`

**Token** — One named design value on `Theme`: a colour (`surface`, `accent`), a size (`rowHeight`), a duration (`duration`). An app restyles Quilt by setting tokens. [Visual design](visual-design.md#tokens)

**Theme spec** — A complete theme as data (`ThemeSpec`): every token's value, plus painters. `Theme.spec` is the current one; its tokens follow it. `Quilt/Style/ThemeSpec.qml`

**Look** / **feel** — A theme's colours, shapes and painters (its look) versus its sizes, motion and small behaviours (its feel). `Theme.feel` can borrow the feel from another spec, to tell the two apart.

**Dark** / **light** — The two modes of a theme, switched by `Theme.dark`. A spec's colours are usually written `dark ? darkValue : lightValue`.

**Accent** — The one highlight colour, reserved for what is the user's: focus, selection, "on", the active panel.

**Host** — A small type in `Quilt/Style` that draws one kind of part: `Face` (a control's body), `Surface` (a panel, popup or window background), `FocusRing`, `CheckIndicator`, `Track`, … Controls and docking draw through hosts. `Quilt/Style/Paint.js` explains the pattern.

**Painter** (or **skin**) — A Component a theme supplies to draw one kind of part its own way. The theme puts it in a slot of `Theme.skins` (`skins.field`, `skins.button`, …); the host for that part then creates it and stops drawing its own look. `Quilt/Style/Skins.qml`; [trying themes](try-themes-and-layouts.md#redrawing-a-part-painters)

**Face** — The host behind anything you press or type into. Its **role** (`Face.Field`, `Face.Button`, …) says what it is, and its states (hovered, pressed, focused, …) say how it looks right now. `Quilt/Style/Face.qml`

**Fill** / **ink** / **edge** — A host's resolved colours for its background, for what is drawn on it (text, glyphs), and for its outline. Painters draw with them so app overrides still apply.

**Focus ring** — The outline around the control that has keyboard focus (or an invalid field). Created only when first needed. `Quilt/Style/FocusRing.qml`

**Glyph** / **icon** — Quilt's small line drawings (close, chevron, link…), drawn from SVG path data on a 12-unit grid. `Quilt/Style/Icon.qml`, `Icons.js`

**DockStyle** — Docking's own colours and sizes, which default to the theme's tokens but can be overridden per docking system (`DockArea.style`). `Quilt/DockStyle.qml`

**Seamless** — A docking look with no gaps or rounded corners: panels divided by hairlines (`style.gap: 1; style.radius: 0`).
</content>
</invoke>
