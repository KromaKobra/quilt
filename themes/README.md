# Quilt themes

The bundled themes for [Quilt](../README.md), as QML modules. Optional: Quilt
works without them, in its own look.

| Theme | Module | |
|---|---|---|
| Soft | `Quilt.Themes.Soft` | One matte off-white material; everything extruded or pressed in with paired light and dark shadows; one restrained accent for state. Pressing feels like soft rubber. Light and dark |

`Quilt.Themes` (`Catalog.qml`) lists them all; `Theme.available` reads it, so
an application's theme menu needs no list of its own.

## Using them

Built by Quilt's top-level `CMakeLists.txt` when this folder is present, into
`build/quilt/qml`. In an application:

```cmake
add_subdirectory(path/to/Quilt)
add_subdirectory(path/to/Quilt/themes)
target_link_libraries(myapp PRIVATE Quilt::Quilt Quilt::Themes)
```

```qml
import Quilt.Themes.Soft

Soft { id: soft }
Component.onCompleted: Theme.spec = soft
```

## Adding a theme

A folder with a `ThemeSpec` and its `Look` (copy `Soft/`), a
`qt_add_qml_module` for `Quilt.Themes.<Name>` in its `CMakeLists.txt`, its
`add_subdirectory` and dependency in this folder's `CMakeLists.txt`, and an
entry in `Catalog.qml`. [docs/theming.md](../docs/theming.md) explains
palettes, materials, part styles and painters; `examples/box-lab.qml` tunes a
material live. Every installed theme is checked for contrast by Quilt's tests.

## Licences

Soft bundles Nunito (`Soft/fonts/`) under the SIL Open Font License 1.1
(`Soft/fonts/OFL.txt`).
