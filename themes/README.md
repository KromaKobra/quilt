# Quilt themes

Quilt's themes, one QML module each. Quilt has no theme of its own and none
of these is a default: an application imports and links the one it uses (or
writes a `ThemeSpec` of its own), and only that one is built into it.

| Theme | Module | Target | |
|---|---|---|---|
| Quilt | `Quilt.Themes.Quilt` | `Quilt::Themes::Quilt` | Quiet chrome: flat fills, hairlines, one accent. The interface is the quietest thing on screen, and the user's values are the brightest. Dark and light |
| Soft | `Quilt.Themes.Soft` | `Quilt::Themes::Soft` | One matte off-white material; everything extruded or pressed in with paired light and dark shadows; one restrained accent for state. Pressing feels like soft rubber. Light and dark |
| Bauhaus | `Quilt.Themes.Bauhaus` | `Quilt::Themes::Bauhaus` | Cream paper and four inks (red, yellow, blue, black); built only from circles, half-circles, squares and triangles on a strict grid. Shapes turn by quarter turns and assemble on entry. Light and dark |

`Quilt.Themes` (`Catalog.qml`, target `Quilt::Themes`) is all of them, with
`Catalog.themes` listing them: for a picker that offers every theme, like
Quilt's own examples, tests and benchmarks. An application that uses one
theme never needs it.

## Using one

Built by Quilt's top-level `CMakeLists.txt`, into `build/quilt/qml`. In an
application:

```cmake
add_subdirectory(path/to/Quilt Quilt)
add_subdirectory(path/to/Quilt/themes Quilt/Themes)
target_link_libraries(myapp PRIVATE Quilt::Quilt Quilt::Themes::Soft)
```

```qml
import Quilt.Themes.Soft

Soft { id: soft }
Component.onCompleted: Theme.spec = soft
```

## Adding a theme

A folder with a `ThemeSpec` and its `Look` (copy `Soft/`), a
`qt_add_qml_module` for `Quilt.Themes.<Name>` in its `CMakeLists.txt`, its
`add_subdirectory` and `Quilt::Themes::<Name>` target in this folder's
`CMakeLists.txt`, and an entry and dependency for the catalog.
[docs/theming.md](../docs/theming.md) explains palettes, materials, part
styles and painters; `examples/box-lab.qml` tunes a material live. Every
theme here is checked for contrast by Quilt's tests.

## Licences

Soft bundles Nunito (`Soft/fonts/`) under the SIL Open Font License 1.1
(`Soft/fonts/OFL.txt`). Bauhaus bundles Jost (`Bauhaus/fonts/`) under the
same licence (`Bauhaus/fonts/OFL.txt`).
