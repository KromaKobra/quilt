# Quilt documentation

Start here. This page explains what Quilt is in plain words, suggests a reading order for what you want to do, and lists every document.

## Quilt in thirty seconds

Quilt is a set of building blocks for **desktop tool applications** made with Qt Quick (QML): editors, design tools, IDE-like apps. Anything whose window is divided into panels such as a viewport, an outliner, an inspector and a timeline.

It solves two problems such apps all share:

```
 ┌─ Your application's window ───────────────────────────────────────┐
 │ ┌──────────┐ ┌───────────────────────────┐ ┌───────────────────┐  │
 │ │ Outliner │ │ Viewport                  │ │ Inspector         │  │
 │ │          │ │                           │ │ ⌄ Transform       │  │
 │ │          │ │                           │ │   Position  X 120 │  │  ← 2. editing values
 │ │          │ │                           │ │   Rotation  45°   │  │     (Quilt.Controls)
 │ │          │ ├───────────────────────────┤ │ ⌄ Appearance      │  │
 │ │          │ │ Timeline                  │ │   Opacity  ▓▓░ 62%│  │
 │ └──────────┘ └───────────────────────────┘ └───────────────────┘  │
 └───────────────────────────────────────────────────────────────────┘
     ↑ 1. arranging panels: drag, tab, resize, pop out (Quilt "docking")
```

1. **Where the panels go.** The user can drag panels around, stack them as tabs, resize them, maximize one, or pop one out into its own window. This is *docking*.
2. **How the user changes a value.** Number fields you can drag, type maths into or step with the arrow keys, plus colour pickers, dropdowns, checkboxes and more. They are laid out in a tidy *property grid* (the "Inspector" above). These are the *controls*.

Quilt never stores your application's data. Its controls show the values your app holds and tell your app when the user edits one. Your app decides what to do.

## The four parts

Quilt is one folder, `Quilt/`, containing four modules. Each is a group of QML types you load with an `import` line:

| Module | Folder | What it gives you | Needs |
|---|---|---|---|
| `Quilt.Style` | `Quilt/Style/` | The **theme**: colours, sizes and timings, plus icons, menus and tooltips | — |
| `Quilt` | `Quilt/` | **Docking**: `DockArea`, `DockPanel` | Style |
| `Quilt.Controls` | `Quilt/Controls/` | **Controls** and the **property grid**: `NumberField`, `Inspector`, … | Style |
| `Quilt.Params` | `Quilt/Params/` | Optional **parameter engine**: values that follow formulas (`=width / 2`) | Controls |

```
Quilt.Style  ◄──  Quilt            (docking)
     ▲
     └────────  Quilt.Controls  ◄──  Quilt.Params   (optional)

(an arrow points at what a module uses)
```

Docking and the controls don't depend on each other: you can use either one without the other.

## Where to start

Pick the row that matches what you want to do, and read its documents in order.

| I want to… | Read |
|---|---|
| **See it working** | Run the examples ([Try it](../README.md#try-it) in the main README), then [Trying themes and layouts](try-themes-and-layouts.md) |
| **Build an app with Quilt** | [Getting started](getting-started.md) → [Docking guide](integration.md) → [Controls guide](controls-guide.md) |
| **Understand the code** (new to QML) | [QML primer](qml-primer.md) → [Glossary](glossary.md) → [Code tour](code-tour.md) → [Architecture](architecture.md) |
| **Understand the code** (know QML) | [Glossary](glossary.md) → [Code tour](code-tour.md) → [Architecture](architecture.md) |
| **Change Quilt itself** | The "understand the code" path, then [Testing](testing.md) |
| **Make my own theme** | [Trying themes and layouts](try-themes-and-layouts.md) → [Visual design](visual-design.md) |
| **Decide whether a feature belongs in Quilt** | [Scope](scope.md) |

Every source file also has comments: a header at the top saying what the file is for and how it works, and notes on each property and function. Read the code alongside the [code tour](code-tour.md).

## All documents

**Learning**

| Document | What it covers | Who it's for |
|---|---|---|
| [Getting started](getting-started.md) | A walk through `examples/minimal.qml`, line by line: your first window, panels and inspector | Anyone building with Quilt |
| [QML primer](qml-primer.md) | Every piece of QML and JavaScript syntax this codebase uses, with examples from Quilt itself | Anyone reading the code who is new to QML |
| [Glossary](glossary.md) | Every Quilt word (stack, handle, weight, transaction, driven, painter, …) in plain language | Everyone |
| [Code tour](code-tour.md) | A map of every source file, and five gestures followed through the code from mouse to screen | Anyone reading or changing the code |

**Using Quilt (guides and API reference)**

| Document | What it covers |
|---|---|
| [Docking guide](integration.md) | Adding Quilt to your project; panels, layouts, restrictions, saving layouts, pop-out windows, styling; the full docking API |
| [Controls guide](controls-guide.md) | The controls, the property grid, undo, parameter states and objects, the generated inspector, `Quilt.Params`, menus and the title bar, theming; the full controls API |
| [Trying themes and layouts](try-themes-and-layouts.md) | What to run, click and edit to see other looks and panel arrangements |
| [Theming](theming.md) | How themes are made: palettes, materials and depth, part styles and states, every part, scopes, shipping themes, performance |
| [Testing](testing.md) | Running the examples and the automated tests, headless screenshots, debugging drags, the manual checklist, writing tests |

**How and why it works (design documents)**

| Document | What it covers |
|---|---|
| [Architecture](architecture.md) | How each part is built and why: the layout tree, moving panels, drag and drop, windows, saving, the value plumbing, the parameter engine |
| [Controls design](controls.md) | How each control behaves and the reasoning behind it: the shared "interaction grammar", focus rules, parameter states |
| [Visual design](visual-design.md) | The look: its rules, every colour and size token, and the contrast figures |
| [Scope](scope.md) | What Quilt is and will never be, and the three agreements between a control and your app |
</content>
</invoke>
