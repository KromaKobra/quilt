# Getting started

This page walks through `examples/minimal.qml`, the smallest useful Quilt app, one piece at a time. By the end you will know how a Quilt window is put together and where to go next.

**Before you start:** you need Qt 6.8 or newer. If QML syntax is new to you, keep the [QML primer](qml-primer.md) open alongside; the words *property*, *binding* and *signal* below are explained there.

- [1. Run it](#1-run-it)
- [2. The imports](#2-the-imports)
- [3. The window](#3-the-window)
- [4. Your data](#4-your-data)
- [5. Panels](#5-panels)
- [6. The inspector](#6-the-inspector)
- [7. What you got for free](#7-what-you-got-for-free)
- [8. Try changing it](#8-try-changing-it)
- [9. Where to go next](#9-where-to-go-next)

## 1. Run it

From the repository root, build Quilt's modules once (its theme engine is C++), then run the example:

```sh
cmake -S . -B build/quilt -G Ninja && cmake --build build/quilt
qml6 -I build/quilt/qml examples/minimal.qml
```

`qml6` is Qt's QML runtime: it loads a `.qml` file and runs it, with no compiling. (It may be called `qml` on your system; [Testing](testing.md#finding-the-qt-tools) explains where to find it.) `-I build/quilt/qml` adds the built modules to the places QML looks for them, so `import Quilt` finds Quilt. The example itself is read from the source folder: edit it and run it again.

You should see a window with four panels: a blue square in the middle (the "Viewport"), a list on the left (the "Outliner"), an inspector on the right and an empty "Timeline" along the bottom.

Things to try right away:

- Drag the "Inspector" tab onto the middle of the Viewport: it becomes a second tab there.
- Drag it to the very edge of the window and let go outside: it pops out into its own window.
- Drag the gap between two panels: they resize.
- In the inspector, drag the "Size" number sideways: the square grows and shrinks. Click it and type `200`, or `2*80`, then press Enter.

## 2. The imports

```qml
import QtQuick
import Quilt
import Quilt.Controls
import Quilt.Themes.Quilt
```

Each `import` makes a module's types available in this file:

| Line | Gives you |
|---|---|
| `import QtQuick` | Qt's basic types: `Item`, `Rectangle`, `Text`, `ListView`, … |
| `import Quilt` | Docking: `DockArea`, `DockPanel`, `Dock` |
| `import Quilt.Controls` | Controls and the grid: `NumberField`, `Inspector`, `PropertyRow`, a themed `ApplicationWindow`, and (brought along) the `Theme` |
| `import Quilt.Themes.Quilt` | One theme, `QuiltSpec`: the look the window draws in |

Quilt has no theme of its own, and no theme is a default: an app imports the one it uses, and only that one is loaded. `themes/` has three (Quilt, Soft and Bauhaus), and a theme of your own is a `ThemeSpec` ([theming](theming.md)).

## 3. The window

```qml
ApplicationWindow {
    width: 1200
    height: 760
    minimumWidth: dock.minimumWidth
    minimumHeight: dock.minimumHeight
    visible: true
    title: "Quilt — minimal"

    QuiltSpec { id: quilt }
    Component.onCompleted: Theme.spec = quilt
    …
}
```

`ApplicationWindow` here is Quilt's version of Qt's window: it paints the theme's background colour and gives Qt's own controls a matching palette. Everything declared inside it is the window's content.

`QuiltSpec { id: quilt }` makes the theme, and `Theme.spec = quilt` applies it once the window is complete (`Component.onCompleted`). Without it nothing is styled, and Quilt says so in a warning.

`minimumWidth: dock.minimumWidth` is a **binding**: the window's minimum width always equals the docking area's, which Quilt works out from the panels' own minimum sizes. If panels move or change, the window's minimum follows. `dock` is the `id` of the docking area further down.

## 4. Your data

```qml
QtObject {
    id: box
    property string name: "Box"
    property real size: 160
    property real angle: 15
    property color fill: "#4c8dff"
    property bool visible: true
}
```

A `QtObject` is a plain object with properties: here it stands in for your application's real data (a document, a C++ object, a database row). **Quilt never copies this.** Every control below shows a value from `box`, and writes an edited value back to `box` itself.

## 5. Panels

```qml
DockArea {
    id: dock
    anchors.fill: parent

    DockPanel {
        panelId: "viewport"
        title: "Viewport"
        Rectangle {
            anchors.centerIn: parent
            width: box.size
            height: box.size
            rotation: box.angle
            radius: 12
            color: box.fill
            visible: box.visible
        }
    }

    DockPanel {
        panelId: "outliner"
        title: "Outliner"
        area: Dock.Left
        areaSize: 0.2
        ListView { … }
    }
    …
}
```

- A **`DockArea`** is the surface panels live on. `anchors.fill: parent` makes it fill the window.
- Each **`DockPanel`** is one panel. Whatever you put inside it (here a `Rectangle`, or a `ListView`) is the panel's content.
- **`panelId`** is the panel's permanent name. Saved layouts refer to panels by it, so keep it the same across versions of your app.
- **`title`** is the text on the panel's tab.
- **`area`** and **`areaSize`** say where the panel starts: `Dock.Left` with `0.2` means "docked on the left, a fifth of the window wide". A panel with no `area` goes in the centre. Panels with the same `area` share one tab group.

The viewport's square is drawn straight from the data: `width: box.size` is a binding, so when `box.size` changes (because you dragged the Size field), the square resizes by itself. Nothing tells it to.

## 6. The inspector

```qml
DockPanel {
    panelId: "inspector"
    title: "Inspector"
    area: Dock.Right
    minimumWidth: 220
    Inspector {
        anchors.fill: parent
        PropertyRow { label: "Name"; TextField { text: box.name; onEdited: v => box.name = v } }
        Section {
            title: "Shape"
            PropertyRow {
                label: "Size"
                NumberField { value: box.size; defaultValue: 160; from: 10; to: 400; suffix: " px"; onEdited: v => box.size = v }
            }
            …
        }
    }
}
```

- **`Inspector`** is the property grid: a scrolling column that keeps labels and values aligned.
- **`Section`** is a heading you can click to collapse.
- **`PropertyRow`** is one line: a `label` and one control.

Every control follows the same two-part pattern:

```qml
NumberField {
    value: box.size                 // 1. show the app's value (a binding)
    onEdited: v => box.size = v     // 2. when the user edits it, write it back
}
```

`onEdited` is a **signal handler**: the field emits its `edited` signal with the new value, and `v => box.size = v` is a small function that receives that value as `v` and stores it. The field then re-reads `box.size`, so if your app had refused or changed the value, the field would show what your app really holds. ([Controls guide §2](controls-guide.md#2-the-edit-contract) explains why this matters.)

The other settings on the Size field:

| Setting | Effect |
|---|---|
| `defaultValue: 160` | When the value differs, a dot appears left of the label; clicking it resets to 160 |
| `from: 10; to: 400` | A range: the field shows a fill bar, like a slider |
| `suffix: " px"` | Shown after the number, dimmed; not part of what you type |

## 7. What you got for free

The file is under eighty lines of code (not counting comments). Without any more code, the app has:

- **Docking:** drag tabs to rearrange, split, tab, resize, maximize (double-click a tab), pop panels out into windows and drag them back, close and reopen panels (right-click a tab).
- **Number fields** that can be dragged (Shift for ×10, Ctrl for ×0.1, Esc to cancel), typed into with arithmetic (`2*pi`, `+=10`), stepped with the arrow keys, and reset with the dot.
- **A colour picker**, a text field, a checkbox, all in the same theme.
- **Panel state that survives moves:** content is moved, never recreated, so the outliner's scroll position stays put when you pop it out.
- **Keyboard access and screen-reader names** for every control.

## 8. Try changing it

Edit `examples/minimal.qml` and run it again after each change.

| Try | Change |
|---|---|
| Put the outliner at the bottom | `area: Dock.Left` → `area: Dock.Bottom` |
| A light theme | Add `Theme.dark = false` to the window's `Component.onCompleted`: `{ Theme.spec = quilt; Theme.dark = false }` |
| Another theme | `import Quilt.Themes.Soft` instead, and `Soft { id: quilt }` in place of `QuiltSpec { id: quilt }` |
| Remember the layout between runs | Add `autoSaveKey: "main"` to the `DockArea` |
| A new value | Add `property real opacity: 1` to `box`, `opacity: box.opacity` to the `Rectangle`, and a row: `PropertyRow { label: "Opacity"; NumberField { value: box.opacity; from: 0; to: 1; displayScale: 100; suffix: "%"; onEdited: v => box.opacity = v } }` |
| A panel that can't be closed | Add `closable: false` to a `DockPanel` |

## 9. Where to go next

- [`examples/gallery.qml`](../examples/gallery.qml) shows every control in every state; [`examples/sandbox.qml`](../examples/sandbox.qml) is a small editor using every part of Quilt, including undo and linked values.
- The [docking guide](integration.md) covers everything about panels: starting layouts, restrictions, saving, pop-out windows, runtime panels.
- The [controls guide](controls-guide.md) covers every control, undo, parameter objects, the generated inspector and theming.
- To read Quilt's own code, start with the [code tour](code-tour.md).
</content>
</invoke>
<invoke name="Bash">
<parameter name="command">cd /home/kroma/Projects/code/quilt && git show HEAD:examples/minimal.qml | wc -l; grep -n "Opacity" docs/README.md