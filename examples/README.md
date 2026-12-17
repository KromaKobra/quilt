# Explore Quilt

Start with [minimal.qml](minimal.qml) for the smallest complete application.
It combines a viewport, outliner, inspector and timeline in one QML file.
The application stores the shape's size. The inspector needs just this field
to display and edit it.

```qml
NumberField {
    value: box.size
    from: 10
    to: 400
    suffix: " px"
    onEdited: v => box.size = v
}
```

[Build the modules once](../README.md#try-it), then run any example from the
repository root with `qml -I build/quilt/qml examples/gallery.qml`, substituting
the filename below. You can edit these examples and restart them without rebuilding.

| Example | What to try |
| --- | --- |
| [minimal.qml](minimal.qml) | Drop Inspector onto Viewport to group the tabs. Double-click a tab to maximise it. |
| [gallery.qml](gallery.qml) | Compare controls in light and dark modes. Try typing `2*pi` into a number field. |
| [sandbox.qml](sandbox.qml) | Edit a selection, undo a drag and move panels between windows. |
| [try-theme.qml](try-theme.qml) | Change a palette colour in the file and restart the gallery. |
| [box-lab.qml](box-lab.qml) | Adjust shadows, elevation and the press animation. |

| Dark | Light |
| --- | --- |
| ![Control gallery in dark mode](../docs/img/gallery-dark.png) | ![Control gallery in light mode](../docs/img/gallery-light.png) |

## What your app supplies

Wrap your existing views in `DockPanel` items and give them stable IDs for
layout persistence. Bind fields to your own model or use `Quilt.Params` for
linked values. Your application supplies document storage and undo history.

Quilt includes a native theme engine. A QML host can load the built plugins.
For a compiled application, the [C++ example](cpp-host/) embeds the modules
and edits a C++ object. See [integration options](../docs/getting-started.md).
