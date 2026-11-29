# A QML primer for reading Quilt

Quilt is written in **QML** (Qt's language for user interfaces) with **JavaScript** inside it. This page explains every piece of syntax the codebase uses, with examples taken from Quilt itself, so you can read any file in `Quilt/` without guessing.

It is not a full QML course. Each section covers what you need to read Quilt, and links to Qt's own documentation for more. You don't need to read it in one go: skim the headings, then come back when a file uses something unfamiliar.

- [1. What QML is](#1-what-qml-is)
- [2. The shape of a QML file](#2-the-shape-of-a-qml-file)
- [3. Objects, children and ids](#3-objects-children-and-ids)
- [4. Properties](#4-properties)
- [5. Bindings: the central idea](#5-bindings-the-central-idea)
- [6. Signals and handlers](#6-signals-and-handlers)
- [7. Functions and the JavaScript in them](#7-functions-and-the-javascript-in-them)
- [8. Attached properties](#8-attached-properties)
- [9. Size and position](#9-size-and-position)
- [10. Making objects at run time](#10-making-objects-at-run-time)
- [11. Mouse, keyboard and focus](#11-mouse-keyboard-and-focus)
- [12. Animation and timing](#12-animation-and-timing)
- [13. The Binding element](#13-the-binding-element)
- [14. Qt Quick Templates](#14-qt-quick-templates)
- [15. Modules, singletons and JavaScript files](#15-modules-singletons-and-javascript-files)
- [16. Quilt's own conventions](#16-quilts-own-conventions)
- [17. Learning more](#17-learning-more)

## 1. What QML is

QML describes a user interface as a **tree of objects**, each with **properties**. Instead of writing step-by-step code that builds the interface ("create a rectangle, set its width, add it to the window"), you *declare* what should exist:

```qml
Rectangle {
    width: 100
    height: 100
    color: "red"
}
```

The big difference from most languages is that property values can be **live formulas** (bindings, [section 5](#5-bindings-the-central-idea)): `width: parent.width / 2` stays true forever, not just when the line runs. Most of Quilt's behaviour comes from that one feature.

Where step-by-step logic is needed (react to a click, compute a layout), QML embeds **JavaScript**: in functions, in signal handlers, and in separate `.js` files.

## 2. The shape of a QML file

**Every `.qml` file defines one new type**, named after the file. `Quilt/Style/CheckPart.qml` defines the type `CheckPart`, which any file importing `Quilt.Style` can then use as `CheckPart { }`.

Here is `CheckPart.qml` (comments trimmed), with its parts labelled:

```qml
import QtQuick                       // ① imports: which types this file can use
import Quilt.Style

// A checkbox's box and its tick…    // ② a header comment saying what the type is
Part {                               // ③ the root object: a CheckPart IS a Part, plus…
    id: box                          // ④ a name for this object inside the file

    property bool on: false          // ⑤ new properties
    property bool mixed: false
    property bool readOnly: false

    kind: Part.CheckBox              // ⑥ settings of inherited properties
    checked: on
    opacity: readOnly ? 0.6 : 1

    Icon {                           // ⑦ child objects
        anchors.centerIn: parent
        visible: box.on
        name: box.mixed ? "dash" : "check"
    }
    onOnChanged: console.log("ticked:", on)     // ⑧ signal handlers (not in the real file)
}
```

A file may also contain:

- **`signal name(args)`** declarations ([section 6](#6-signals-and-handlers)),
- **`function name(args) { … }`** ([section 7](#7-functions-and-the-javascript-in-them)),
- **child objects** ([section 3](#3-objects-children-and-ids)),
- **`enum Name { A, B, C }`**: named number constants, used as `TypeName.A` (see `Dock.qml`, `Param.qml`),
- **inline components**: `component Name: BaseType { … }` defines a small extra type that exists only inside this file. `DockStack.qml` uses one for its tab menu (`component TabMenu: Menu { … }`).

Lines at the very top starting with `pragma` are instructions to the QML engine ([section 15](#15-modules-singletons-and-javascript-files)).

## 3. Objects, children and ids

Objects declared inside another object become its **children**. For visual items, a child is drawn inside its parent and moves with it:

```qml
Item {                              // the parent
    Rectangle { … }                 // drawn first (underneath)
    Text { … }                      // drawn on top
}
```

Later children are drawn on top of earlier ones. The `z` property overrides that order: `z: 10` lifts an item above siblings with a lower `z`.

**`id`** names an object so other code in the same file can refer to it: `dock.minimumWidth`, `edit.set(v)`. An id is not a property and isn't visible outside the file.

**`parent`** is the object an item sits in. It can be changed at run time, which *moves* the item. Docking is built on this: a panel moves between tab groups and windows by changing its `parent` ([architecture](architecture.md#panels-are-re-parented-never-recreated)).

The basic types you will meet everywhere:

| Type | What it is |
|---|---|
| `Item` | An invisible rectangle area: the base of everything visual. Used to group and position children |
| `Rectangle` | An `Item` that paints a colour, a border and rounded corners |
| `Text` | Shows text |
| `Image` | Shows a picture |
| `QtObject` | A plain object with properties but nothing visual: used for data and helpers (`DockManager`, `ValueEdit`, `Theme`) |
| `Window`, `ApplicationWindow` | A top-level window |

## 4. Properties

A property is a named value on an object. You **set** existing ones and **declare** new ones:

```qml
width: 200                                   // set an existing property
property real size: 160                      // declare a new one: type, name, value
property string title: panelId               // its value may be a binding
property var model: null                     // `var` holds anything: arrays, objects, null
```

Common types: `bool`, `int`, `real` (a decimal number), `double`, `string`, `color`, `url`, `date`, `point`, `size`, `rect`, `vector2d`/`vector3d`, `var` (anything), `list<Type>`, and any object type (`property DockStyle style`, `property Item _painted`).

Modifiers you will see:

| Modifier | Meaning | Example in Quilt |
|---|---|---|
| `readonly property` | Others can read it but not set it. Usually a computed value | `readonly property bool isOpen: _area !== null` (`DockPanel.qml`) |
| `required property` | Whoever creates the object **must** set it | `required property string panelId` (`DockPanel.qml`) |
| `default property` | Objects declared inside this one go into this property | `default property list<DockPanel> panels` (`DockArea.qml`): the panels you write inside a `DockArea` land here |
| `property alias` | A second name for a property of a child | `property alias contentHost: host` (`DockStack.qml`) |

**Grouped properties** are set with a dot: `font.pixelSize: 12`, `border.width: 1`, `anchors.fill: parent`. Several at once: `anchors { left: parent.left; right: parent.right }`.

Every property `x` automatically gets a **signal** `xChanged` and a handler slot `onXChanged` ([section 6](#6-signals-and-handlers)).

## 5. Bindings: the central idea

When a property's value is an expression that reads other properties, QML **remembers what it read** and **re-runs the expression whenever any of those change**. That is a *binding*.

```qml
Rectangle {
    width: box.size          // whenever box.size changes, width follows
    height: width / 2        // whenever width changes, height follows
}
```

You never write "when the size changes, update the rectangle": the binding *is* that rule. In Quilt this is how the theme works: every control's colours are bindings such as `color: control.theme.palette.text`, so assigning a new theme to `Theme.spec` (which gives every control a new `theme`) repaints the whole app without a single update call.

A binding can be a **block** of JavaScript; whatever it `return`s is the value:

```qml
readonly property string title: {
    return Tree.stacks(_tree(revision)).map(s => …).join(" · ");
}
```

Three things to know:

1. **Assigning from JavaScript replaces the binding.** `width = 50` in a function sets a fixed value, and `width` stops following `box.size`. To put a live formula back from JavaScript, use `width = Qt.binding(() => box.size)`. Quilt does this in `Inspector.qml` (double-clicking the divider goes back to the automatic width) and in the "Panels" menu examples.
2. **Bindings only see QML properties change.** If a plain JavaScript object changes *inside* (an array gets a new element, a field of an object changes), nothing notices. Two Quilt idioms come from this:
   - **Reassign, don't mutate.** `DockManager` never does `panels[id] = p`; it copies the map, changes the copy and assigns it: `panels = next`. The assignment is a property change, so bindings update.
   - **A revision counter.** A docking area's layout tree is plain JS data. Every change bumps `revision`, and bindings read the tree through `_tree(revision)`. The function ignores its argument, but *reading* `revision` makes the binding depend on it, so it re-runs after every change (`DockArea.qml`).
3. **A binding loop** (a value that depends on itself) is an error that Qt reports in the console.

## 6. Signals and handlers

A **signal** is an event an object announces. A **handler** is code that runs when it does. The handler for signal `edited` is named `onEdited`:

```qml
// In NumberField.qml: the field declares its signals
signal editStarted()
signal edited(real value)
signal editFinished(bool committed)

// In your app: you handle them
NumberField {
    onEdited: v => box.size = v                    // an arrow function: `v` receives the value
    onEditFinished: committed => console.log(committed)
}
```

`v => box.size = v` is a JavaScript **arrow function**: "take `v`, then run `box.size = v`". With several parameters: `(parameter, committed) => history.end(committed)`.

An object emits its own signal by calling it like a function: `owner.editStarted()`, `clicked()`.

Signals you will see often:

| Handler | Runs when |
|---|---|
| `onXChanged` | Property `x` changed (`onPainterChanged`, `onValueChanged`, `on_FilterChanged` for `_filter`) |
| `Component.onCompleted` | The object has been created and all its properties set: one-time setup |
| `Component.onDestruction` | The object is about to be destroyed |
| `onClicked`, `onPressed`, `onTapped` | Mouse and touch input ([section 11](#11-mouse-keyboard-and-focus)) |

**`Connections`** handles signals of *another* object:

```qml
Connections {
    target: area.isMain ? area.manager : null      // whose signals (null: none)
    function onLayoutChanged() { area.layoutChanged(); }
}
```

## 7. Functions and the JavaScript in them

```qml
function stepBy(n: int, modifiers: int) { … }      // parameters with types
function copyText(): string { return … }           // a return type
function panel(panelId) { return … }               // types are optional
```

Type annotations (`: int`, `: string`) are optional documentation that also lets Qt's compiler check and speed up the code.

The JavaScript features Quilt uses, in rough order of how often:

| Syntax | Meaning |
|---|---|
| `const x = 1;` `let y = 2;` `var z = 3;` | Variables. `const` can't be reassigned; `let` and `var` can (`LayoutTree.js` uses the older `var` throughout) |
| `a === b`, `a !== b` | Equal / not equal, without type conversion (`1 === "1"` is false) |
| `cond ? a : b` | "If cond then a, else b". Chained: `a ? x : b ? y : z` |
| `a ?? b` | `a`, unless it is `null` or `undefined`; then `b`. Theme: `spec ?? quilt` |
| `a \|\| b` | `a`, unless it is "falsy" (`false`, `0`, `""`, `null`, `undefined`); then `b` |
| `a && b` | `b` if `a` is truthy, else `a`. Often a guard: `p && p.isOpen` |
| `!!x` | `x` turned into `true`/`false` |
| `obj?.prop` | `obj.prop`, or `undefined` (instead of an error) when `obj` is null |
| `x => x * 2`, `(a, b) => { … }` | Arrow functions: small functions passed to other functions |
| `function (n) { … }` | An anonymous function (the older form of an arrow function) |
| `typeof x === "function"` | Whether `x` is a function. Quilt checks optional methods this way ([section 16](#16-quilts-own-conventions)) |
| `x !== undefined` | Whether a member exists / was given |
| `x instanceof Date` | Whether `x` is a `Date` (or other class) |
| `x as Type` | (QML) `x` treated as `Type`, or `null` if it isn't one: `itemAt(i) as MenuItem` |
| `{ a: 1, b: 2 }` | An object literal. In a property value, wrap it in parentheses: `({ cm: 0.01 })` |
| `obj[name]` | The member whose name is in the variable `name`: `owner[name]` |
| `for (const x of list)` | Loop over a list's **elements** |
| `for (const k in obj)` | Loop over an object's **keys** |
| `list.map(f)`, `.filter(f)`, `.forEach(f)`, `.some(f)`, `.every(f)`, `.find(f)`, `.findIndex(f)` | Array methods taking a function: transform, keep matching, run for each, any match, all match, first match, index of first match |
| `list.concat([x])`, `.slice()`, `.slice(a, b)` | A *new* array with `x` added; a copy; a part. (Used instead of `push` so that assignments notify bindings) |
| `list.splice(i, n, …)`, `.push(x)`, `.indexOf(x)` | Change an array in place; add to the end; position of `x` (or -1) |
| `Object.create(null)` | An empty object with no inherited members, so a key like `"toString"` finds nothing. Used for name tables in `ParameterSet.qml` |
| `Object.prototype.hasOwnProperty.call(t, k)` | Whether `t` itself has key `k` (ignoring inherited ones). Keeps user text from reaching JavaScript built-ins (`Expr.js`) |
| `Object.keys(obj)`, `Object.assign({}, obj)` | An object's keys; a shallow copy |
| `try { … } catch (e) { … }`, `throw x` | Error handling. `JSON.parse` throws on bad text; `Expr.js` throws its own errors to stop parsing |
| `/^#?([0-9a-f]{3,8})$/.exec(t)` | Regular expressions (text patterns). Each pattern in the code has a comment saying what it matches |
| `JSON.stringify(x)`, `JSON.parse(s)` | Object to text and back. Used for saved layouts and for comparing structures |

QML adds a few global helpers, all on the `Qt` object:

| Helper | What it does |
|---|---|
| `Qt.callLater(f)` | Runs `f` once the current event has been handled. Used to act *after* everything else reacting to the same event, or to avoid destroying an object while one of its own handlers runs |
| `Qt.binding(f)` | Makes a property a live binding again from JavaScript ([section 5](#5-bindings-the-central-idea)) |
| `Qt.createComponent(url)` | Loads a `.qml` file as a Component ([section 10](#10-making-objects-at-run-time)) |
| `Qt.rgba(r, g, b, a)`, `Qt.hsva(…)`, `Qt.color(name)` | Make colours (channels are 0..1) |
| `Qt.point`, `Qt.size`, `Qt.rect`, `Qt.vector2d/3d/4d` | Make value types |
| `Qt.platform.os`, `Qt.platform.pluginName` | Which OS / window system (`"wayland"`, `"xcb"`, …) |
| `qsTr("text")` | Marks text for translation |

## 8. Attached properties

Some properties belong to a *service* rather than the object's own type. They are written `Service.property` and are called **attached properties**:

| Written | What it is |
|---|---|
| `Keys.onPressed: event => { … }` | Keyboard events for this item |
| `Accessible.name: "Close"`, `Accessible.role: Accessible.Button` | What screen readers announce |
| `Drag.active: true`, `Drag.onDragFinished` | Makes the item the source of a drag (`DockArea.qml`'s `dragProxy`) |
| `area.Window.window`, `Window.contentItem` | The window an item is in, and that window's root item |
| `ListView.view` | Inside a ListView's delegate: the ListView |
| `T.Overlay.modal`, `T.ScrollBar.vertical` | Settings that Qt Quick Controls attach: the dimming behind a popup; the scroll bar of a Flickable |

## 9. Size and position

- **`x`, `y`, `width`, `height`**: relative to the parent's top-left corner.
- **`implicitWidth`, `implicitHeight`**: the size an item *would like* to be. Layouts and controls use it when nobody sets `width`/`height`.
- **Anchors** attach edges to other items' edges: `anchors.fill: parent` (cover the parent), `anchors.centerIn: parent`, `anchors { left: parent.left; leftMargin: 8 }`, `anchors.verticalCenter: parent.verticalCenter`. Negative margins grow an item past its parent (`FocusRing.qml` sits outside its control this way).
- **Positioners** arrange children automatically: `Row` (left to right), `Column` (top to bottom), `Grid`, `Flow` (wraps lines). Each has a `spacing`.
- **`clip: true`** hides whatever children draw outside the item.
- **`visible: false`** hides an item and its children. **`opacity`** fades them. **`enabled: false`** stops input.

## 10. Making objects at run time

Most objects are declared in the file. Some are made later, on demand.

**`Component`** is a *template*: it describes an object but creates nothing until asked.

```qml
Component { id: managerComponent; DockManager { } }
…
manager = managerComponent.createObject(area, { mainArea: area });   // parent, initial properties
```

`Qt.createComponent("DockWindow.qml")` loads a file as a Component (`DockManager.qml` does this to make pop-out windows). `object.destroy()` deletes an object.

**`Loader`** creates its `sourceComponent` while `active` is true and destroys it when it turns false. Quilt uses it to create things only while needed: tooltips (`Tip.qml`), the type-in field of a `Knob`, a theme's overlay.

**`Repeater`** creates one copy of its `delegate` per entry of its `model`:

```qml
Repeater {
    model: ["left", "right", "top", "bottom"]       // a list…
    delegate: Rectangle {
        required property string modelData           // …each copy gets its entry
        required property int index                  // …and its position
    }
}
```

The model may also be a number (`model: 4` makes four copies), or a **`ListModel`** (a list of records that can be changed: `append`, `remove`, `get`). `required property` declares which of these the delegate wants. `DockArea.qml` renders one `DockStack` per tab group this way.

**`Instantiator`** is like a Repeater for objects that aren't drawn (menu items, parameter adapters): it creates them and reports each with `onObjectAdded`.

## 11. Mouse, keyboard and focus

**`MouseArea`** fills an area and reports `onPressed`, `onPositionChanged`, `onReleased`, `onClicked`, `onDoubleClicked`, with `containsMouse` while hovered (`hoverEnabled: true`). `preventStealing: true` stops a scrolling parent from taking over a drag. Quilt's number fields use one to tell a click from a drag.

**Pointer handlers** are smaller, combinable objects placed inside an item; each handles one gesture:

| Handler | Handles |
|---|---|
| `TapHandler` | Taps and clicks (`onTapped`, `onDoubleTapped`; `acceptedButtons: Qt.RightButton` for right-clicks) |
| `DragHandler` | Drags. With `target: null` it moves nothing itself and only reports (`active`, `centroid`) |
| `HoverHandler` | `hovered`, and the mouse cursor shape |
| `PointHandler` | Just observes presses. It takes a *passive* grab, so the press still reaches whatever is underneath. Quilt uses it to notice clicks without stealing them (`PressOutside.qml`, active-panel tracking in `DockStack.qml`) |
| `WheelHandler` | The scroll wheel (`event.angleDelta.y`: 120 per notch) |

**Focus** decides which item receives key presses. `activeFocus` is true for the item that has it; `forceActiveFocus()` takes it; `activeFocusOnTab: true` makes the Tab key stop there. `visualFocus` (on controls) is true only for keyboard focus, which is when Quilt draws a focus ring. Keys arrive in `Keys.onPressed: event => { … }`; setting `event.accepted = true` stops them going any further.

## 12. Animation and timing

```qml
Behavior on x { NumberAnimation { duration: 160 } }   // every change of x slides instead of jumping
```

A **`Behavior`** animates every change of one property; `enabled: false` turns it off (Quilt turns layout animations on only briefly after a change). **`NumberAnimation`**, **`ColorAnimation`** and **`SequentialAnimation`** animate explicitly. **Animators** (`XAnimator`, `RotationAnimator`) run on Qt's render thread, so they keep moving while the app is busy: Quilt's spinner and indeterminate progress bar use them.

**`Timer`** runs `onTriggered` after `interval` milliseconds (`repeat: true` for every interval). Quilt uses timers for autosave (500 ms after the last change) and for ending a run of key presses.

## 13. The Binding element

`Binding` (an object, not the concept from [section 5](#5-bindings-the-central-idea)) sets a property of *another* object while a condition holds:

```qml
Binding {
    target: edit.owner           // whose property
    property: edit.name          // which property (a name in a string)
    value: …                     // what to set it to
    when: …                      // only while this is true
    restoreMode: Binding.RestoreBinding
}
```

When `when` turns false, `restoreMode: Binding.RestoreBinding` puts back whatever binding the property had before, and evaluates it. This is the trick behind every Quilt control: during an edit the control shows the new value, then the app's own binding comes back and shows what the app actually holds. `ValueEdit.qml` and `Rebind.qml` are built on it; [architecture](architecture.md#the-value-plumbing-valueedit) explains it in full.

`Binding on palette { when: …; value: … }` is a short form that targets a property of the enclosing object.

## 14. Qt Quick Templates

Qt's controls come in two layers: **templates** (`import QtQuick.Templates as T`) supply *behaviour* only (clicking, keyboard, focus, accessibility), and *styles* supply the look. Quilt's controls are built on templates, so the behaviour is Qt's well-tested one and the look is Quilt's:

```qml
T.Button {                             // the template: behaviour
    background: Part { kind: Part.Button }   // Quilt: what's drawn behind
    contentItem: Item { … }            // Quilt: what's drawn inside (the label)
}
```

`T.Control` is the plainest template (padding, focus, `background` and `contentItem` slots); controls whose behaviour differs from Qt's (`NumberField`, `Slider`, `Knob`) start from it.

Every template-based file contains these two lines; they are Qt's standard sizing rule ("as big as the background or the content plus padding, whichever is larger"):

```qml
implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset, implicitContentWidth + leftPadding + rightPadding)
implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset, implicitContentHeight + topPadding + bottomPadding)
```

## 15. Modules, singletons and JavaScript files

**`qmldir`** is a module's table of contents. QML reads it when someone writes `import Quilt.Controls`. Each line maps a type name to a file:

```
module Quilt.Controls
import Quilt.Style                       # importing Quilt.Controls also gives Quilt.Style's types
NumberField 1.0 NumberField.qml          # public type NumberField, defined in NumberField.qml
singleton Expression 1.0 Expression.qml  # a singleton (see below)
internal ValueEdit ValueEdit.qml         # usable only by files in this module
```

**Singletons.** A file starting with `pragma Singleton` (and marked `singleton` in qmldir) has exactly **one shared instance**, used by its type name without declaring it: `Theme.dark`, `Expression.evaluate(…)`, `Clipboard.copy(…)`. (`Theme` is a singleton written in C++ rather than in a file.)

**JavaScript files.** `import "LayoutTree.js" as Tree` loads a `.js` file; its functions are then called as `Tree.computeLayout(…)`. A `.js` file starting with `.pragma library` is shared by the whole app (one copy of its variables) instead of one copy per importing file. Quilt's `.js` files (`LayoutTree.js`, `Expr.js`, `Icons.js`, `ColorUtil.js`) are all libraries of plain functions.

**`pragma ComponentBehavior: Bound`** at the top of a file makes delegates and inline components stricter about what they can see from the surrounding file. It lets Qt's compiler check and optimise them. You can ignore it when reading.

**`CMakeLists.txt`** files build Quilt: into a C++ program, or as plugins in `build/quilt/qml` for `qml` and the tests ([docking guide §1](integration.md#1-add-quilt-to-your-project)). The theme engine in `Quilt/Style/native/` is C++, so Quilt is always built before it runs. **Attached properties** such as `ThemeScope.dark: true` or `Layout.fillWidth` set something about an object that its own type doesn't have; QML attaches a helper object to it.

## 16. Quilt's own conventions

| Convention | Meaning |
|---|---|
| A leading underscore: `_tree`, `_edit`, `_placePanels` | Internal: not part of the public API, may change. Everything else on a public type is API |
| `id: control` / `id: area` / `id: edit` | The root object of a control is `control`; the `ValueEdit` inside it is `edit`. Code refers to them, not to `parent`, so it doesn't break when items are nested |
| Checking `x !== undefined` or `typeof x.f === "function"` | **Duck typing**: an object is used for whatever members it happens to have. A parameter object needs only `value` and `setValue`; every other member switches a feature on when present. No base class is required |
| Marker properties: `isQuiltInspector`, `isQuiltSection` | A row finds its section and inspector by walking up its parents until it meets an object with that property set to true |
| Assigning a new array instead of changing one: `windows = windows.concat([win])` | So that bindings notice ([section 5](#5-bindings-the-central-idea)) |
| `revision` counters and `_tree(revision)` | Making bindings re-run when plain JavaScript data changes ([section 5](#5-bindings-the-central-idea)) |
| `readonly property ThemeInstance theme: ThemeScope.instance` at a control's root | The control reads its theme once, there, and passes it to its parts (`Part { theme: control.theme }`) and icons. [theming.md](theming.md) explains parts and themes |
| Comments | Each file starts with what it is and how it works; properties carry a short note; non-obvious code says *why* |

## 17. Learning more

- [QML Reference](https://doc.qt.io/qt-6/qmlreference.html): the language itself.
- [Qt Quick](https://doc.qt.io/qt-6/qtquick-index.html): the visual types (`Item`, `Rectangle`, `Text`, positioners, anchors, pointer handlers).
- [Qt Quick Templates](https://doc.qt.io/qt-6/qtquicktemplates2-index.html): what each `T.` type provides.
- [JavaScript in QML](https://doc.qt.io/qt-6/qtqml-javascript-topic.html): how the two fit together.
- [MDN JavaScript Guide](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Guide): JavaScript itself.

Next: the [glossary](glossary.md) explains Quilt's own vocabulary, and the [code tour](code-tour.md) shows where everything lives.
</content>
</invoke>
