# Trying themes and layouts

A hands-on guide: what to run, what to click, and what to edit to see Quilt in another look or another arrangement of panels. For how theming works, see [theming.md](theming.md); for docking's API, [integration.md](integration.md). For tests and screenshots, see [testing.md](testing.md).

> **Words used here:** a *theme* (a `ThemeSpec`) is a whole look as data; a *palette* is the colours of one mode; a *part* is one themed surface of a control (a button's face, a panel); a *material* is what a part is made of, shadows included. The [glossary](glossary.md#theme-and-drawing) has the rest.

Quilt's theme engine is C++, so build Quilt once; then everything runs from the repository root with the built modules on the import path:

```sh
cmake -S . -B build/quilt -G Ninja && cmake --build build/quilt    # (./run-tests.sh does this too)
qml6 -I build/quilt/qml examples/gallery.qml       # every control in every state, no docking
qml6 -I build/quilt/qml examples/sandbox.qml       # a small editor: docked panels to rearrange
qml6 -I build/quilt/qml examples/try-theme.qml     # the gallery under a theme you edit
qml6 -I build/quilt/qml examples/box-lab.qml       # tune a material: shadows, elevation, the press spring
```

Editing QML in `Quilt/` or `themes/` needs a rebuild (`cmake --build build/quilt`) to show; the examples themselves load from the source folder.

## Themes

### What there is

| Theme | Where | Modes |
|---|---|---|
| Quilt | `themes/Quilt` (`Quilt.Themes.Quilt`) | Dark and light |
| Soft | `themes/Soft` (`Quilt.Themes.Soft`) | Light and dark |
| Bauhaus | `themes/Bauhaus` (`Quilt.Themes.Bauhaus`) | Light and dark |

None is a default: an application imports the one it uses. The gallery and the sandbox import them all (`Catalog.themes`, from `Quilt.Themes`), list them in **View › Theme** and start in the first.

### In the examples

| Where | Menu item | What it shows |
|---|---|---|
| Gallery, sandbox | View › Theme | Every theme in `themes/` |
| Gallery, sandbox | View › Dark theme | The theme's other mode |
| Gallery | View › High contrast | An outline round every control: the palette's `controlBorder`, as an override (`Theme.overrides`) |
| Gallery | View › No motion | Every duration 0, no spring (`Theme.reduceMotion`) |
| Sandbox | View › Inspector in Other Mode | One panel, tab group included, in the other mode: `ThemeScope.dark` on that DockPanel |
| Sandbox | View › Seamless Panels | 1 px gaps, no corners: `style.gap`, `style.radius` and a scoped `canvas` override on the dock area |
| Sandbox | View › Always Show Panel Buttons | Pop-out, maximize and close stay visible instead of appearing on hover |

Under Soft, press and hold a button, a segment or a switch: the part springs into the surface and bounces back when let go.

Under Bauhaus, toggle a switch (its half-disc turns to face the way it went), grab a slider's diamond (it turns a quarter), or switch to the theme and watch the shapes assemble. With View › No motion they appear in place.

The gallery's States section, at the bottom left, shows what every theme must keep readable: driven (violet, with ƒ), mixed, invalid and read-only.

### Your own theme: `examples/try-theme.qml`

This file sets up a theme called "Paper" and opens the gallery under it. Paper is warm and light-only, with square corners and slower motion, and its fields are a single underline instead of a box. Edit it and run it again:

```sh
qml6 -I build/quilt/qml examples/try-theme.qml
```

What's in it, top to bottom:

- **`light: Colors { … }`**: the palette. Paper gives no `dark`, so it is light-only.
- **`metrics { … }` and `motion { … }`**: corner radii and timing.
- **`look: Component { QuiltLook { … } }`**: the Quilt theme's part styles (`import Quilt.Themes.Quilt`), with `field` and `fieldLevel` replaced. The field draws nothing itself and has a *painter* for its underline.

[theming.md](theming.md) lists every palette role, metric, part and state. The quickest experiments:

```qml
light: Colors { surface: "#faf7f0"; accent: "#c2410c"; /* … */ }    // colours: keep `look: Component { QuiltLook { } }` for the rest
metrics { radius: 0; controlHeight: 30 }                             // shape and size
motion { springFrequency: 5; springDamping: 0.4 }                    // a press that bounces
button: PartStyle { radius: 999; pressed.scale: 0.95 }               // in the look: pill buttons that squeeze
```

### A look with another feel

`Theme.feel` takes metrics and motion from a second spec, while the colours and look stay with `Theme.spec`. This lets you tell whether a reaction comes from how a theme looks or from how it moves:

```qml
QuiltSpec { id: quilt }         // import Quilt.Themes.Quilt
Component.onCompleted: {
    Theme.spec = paper;         // Paper's colours and look…
    Theme.feel = quilt;         // …with the Quilt theme's sizes, motion and hover behaviour
}
```

Set `Theme.feel = null` to go back to the look's own feel.

### Small changes without a theme

For a quick experiment you don't need a spec. `Theme.overrides` replaces palette roles over whatever theme is applied, and survives a change of theme:

```qml
Component.onCompleted: {
    Theme.overrides = ({ accent: "#ff8a3d" });
    Theme.reduceMotion = true;
}
```

A `Binding { target: Theme; property: "overrides"; … }` applies them only while it is on. `ThemeScope.overrides` does the same for part of the window.

## Layouts

### The sandbox

`qml6 -I build/quilt/qml examples/sandbox.qml` starts with this arrangement:

```
┌───────┬──────────────┬─────────────────────┬────────────────────┐
│ Tools │ [Outliner]   │ [Viewport] Glass    │ [Inspector] Notes  │
│       │  Layout JSON │                     │                    │
│       │              ├─────────────────────┼────────────────────┤
│       │              │ [Timeline] Console  │ [Status]           │
└───────┴──────────────┴─────────────────────┴────────────────────┘
```

Each box is a tab group; the tab in brackets is the one showing.

Every panel keeps its state while it moves: the viewport keeps animating, typed text stays, and the timeline keeps its frame. So you can rearrange freely and check that nothing resets.

| Try | How |
|---|---|
| Rearrange | Drag a tab onto the edge of a panel (split it), its middle (join it as a tab), a tab strip (insert at that place), or the markers along the window's edges (dock along a whole side) |
| Pop out | Drop a tab outside the window, or right-click the tab › Pop Out. Drag tabs into the new window and back again |
| Resize | Drag a gap between panels; the whole straight line moves. Ctrl-drag moves only the segment under the pointer |
| Maximize | Double-click a tab. Double-click it again to restore |
| A grid | View › 2×2 Grid puts four panels in quadrants, for trying split lines |
| Seamless | View › Seamless Panels: no gaps, no rounded corners |
| Open and close | View › Panels lists every panel. File › New Document adds panels at runtime |
| Restricted panels | Tools has a fixed width and can't share a tab group. Status can't be moved, popped out or closed |
| Save and restore | File › Save Layout, rearrange, then File › Restore Layout. File › Reset Layout goes back to the start |
| Watch the layout | The Layout JSON panel shows the current layout as JSON, updated with every change; the Console panel logs each change |

Esc cancels a drag in progress. Help › Gestures and Shortcuts lists the rest.

### Your own starting layout

The arrangement a `DockArea` starts with is its `defaultLayout`. Rows lay tab groups side by side; columns stack them; `size` is the share of the parent that a group takes:

```qml
DockArea {
    defaultLayout: ({
        row: [
            { tabs: ["outliner"], size: 0.2 },
            { column: [
                { tabs: ["viewport"], size: 0.75 },
                { tabs: ["timeline", "console"] }
            ] },
            { tabs: ["inspector"], size: 0.25 }
        ]
    })
}
```

The quickest way to try one is to edit `defaultLayout` in `examples/sandbox.qml` (panel ids: `tools`, `outliner`, `layout`, `viewport`, `glass`, `timeline`, `console`, `inspector`, `notes`, `status`, `palette`, `help`). Or arrange the panels by hand and copy the JSON from the Layout JSON panel: the `main` part of what it shows is a `defaultLayout`. A panel the layout leaves out is placed by its `area` hint (`Dock.Left`, `Dock.Bottom`, …) when it opens. `examples/minimal.qml` shows hints alone, without a `defaultLayout`.

To keep the arrangement between runs, set `autoSaveKey` on the area; [integration.md §7](integration.md#7-saving-and-restoring-layouts) explains saving, restoring and the JSON format.

## Seeing a change without a window

To check a theme or layout over SSH or in CI, render it headlessly. The commands are in [testing.md](testing.md):

- the `qml6` one-liner smoke-loads a file;
- `quiltshot` takes screenshots, clicks and keys from a script.

Use `QT_QUICK_BACKEND=software` for screenshots that match on every machine.
