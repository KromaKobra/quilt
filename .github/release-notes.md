Quilt @VERSION@ is the first stable release of a Qt Quick framework for editor interfaces.
Build dockable workspaces, edit values in property inspectors, and switch between
Quilt, Soft and Bauhaus in light or dark mode.

![Docking, editing and theme switching](https://raw.githubusercontent.com/KromaKobra/quilt/v@VERSION@/docs/img/demo.gif)

### Add Quilt to your app

For Qt 6.8+ and CMake 3.21+, use the [CMake setup](https://github.com/KromaKobra/quilt/blob/v@VERSION@/docs/getting-started.md)
with tag `v@VERSION@`. Link `Quilt::Quilt` and a theme such as `Quilt::Themes::Quilt`.

### Download an SDK

| Qt kit | Archive |
| --- | --- |
| Qt 6.12.1 MSVC 2022 x64 | `quilt-@VERSION@-qt6.12.1-windows-x64.zip` |
| Qt 6.12.1 GCC x86-64, built on Ubuntu 22.04 | `quilt-@VERSION@-qt6.12.1-linux-x86_64.zip` |

Each SDK includes static libraries and QML plugins. Install Qt separately.
Windows debug applications should link the bundled debug libraries.
Check your download against `SHA256SUMS` using the [SDK guide](https://github.com/KromaKobra/quilt/blob/v@VERSION@/docs/prebuilt.md).

[Examples](https://github.com/KromaKobra/quilt/tree/v@VERSION@/examples) · [Documentation](https://github.com/KromaKobra/quilt/blob/v@VERSION@/docs/README.md) · [MIT licence](https://github.com/KromaKobra/quilt/blob/v@VERSION@/LICENSE) · [Font licences](https://github.com/KromaKobra/quilt/blob/v@VERSION@/themes/README.md#licences)
