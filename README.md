# Quilt

Quilt is a Qt Quick UI kit for desktop editors. It provides dockable panels,
property inspectors and themes. Use the docking system and controls together
or add either to an existing QML application.

[Explore the examples](examples/README.md) · [Add Quilt to your app](docs/getting-started.md) · [API reference](docs/README.md) · [Contribute](CONTRIBUTING.md)

![Quilt sandbox editor with a viewport, outliner and property inspector](docs/img/sandbox.png)

- **Docking** lets users split, tab, resize and detach panels across windows.
  Save a workspace as JSON or enable automatic layout persistence.
- **Inspectors** let users drag values, type arithmetic and edit multiple
  objects. Your app owns the data and can group each gesture into one undo step.
- **Themes** control colours, typography, spacing, motion and how controls
  are drawn. Apply a theme to the whole application or an individual panel.

## Try it

Build from the repository root with CMake 3.21+, a C++17 compiler and Qt 6.8+
with Qt Quick, Quick Controls, Quick Shapes, Shader Tools and the QML runtime.

```sh
cmake -S . -B build/quilt
cmake --build build/quilt
qml -I build/quilt/qml examples/minimal.qml
```

Drag **Size** to resize the square. Drag the **Inspector** tab outside the
window to detach it. If your Qt installation calls the runtime `qml6`, use
that name in the last command. See [setup help](docs/getting-started.md#troubleshooting).
