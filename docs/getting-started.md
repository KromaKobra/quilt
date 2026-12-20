# Add Quilt to your application

[Documentation](README.md) · [Complete QML example](../examples/minimal.qml) · [C++ host](../examples/cpp-host/)

For a C++ application, build Quilt with the same Qt and compiler as your app.
Install the [build dependencies](../README.md#try-it). If your kit matches a
[prebuilt SDK](prebuilt.md), you can skip compiling Quilt entirely.

## Embed with CMake

With CMake 3.21+ and Qt 6.8+, add this to your project after `project()`.
Keep your existing Qt setup and executable declaration if you already have them.

```cmake
find_package(Qt6 6.8 REQUIRED COMPONENTS Quick QuickControls2 ShaderTools)
qt_standard_project_setup(REQUIRES 6.8)

include(FetchContent)
FetchContent_Declare(Quilt
    GIT_REPOSITORY https://github.com/KromaKobra/quilt.git
    GIT_TAG v1.0.0
    GIT_SHALLOW TRUE
)
FetchContent_MakeAvailable(Quilt)

qt_add_executable(myapp main.cpp)
target_link_libraries(myapp PRIVATE Qt6::Quick Quilt::Quilt Quilt::Themes::Quilt)
```

The first configure downloads the tagged source. For an offline checkout,
replace the FetchContent block with `add_subdirectory(third_party/quilt)`.
Use only one integration method. The [first window](#first-window) below shows
the corresponding QML imports.

### Adding the modules individually

Place the repository at `third_party/quilt/`. In your existing Qt project's
`CMakeLists.txt`, add the two directories after Qt setup and link the targets
after creating your executable. Replace `myapp` with its target name.

```cmake
find_package(Qt6 6.8 REQUIRED COMPONENTS Quick QuickControls2 ShaderTools)
qt_standard_project_setup(REQUIRES 6.8)

add_subdirectory(third_party/quilt/Quilt Quilt)
add_subdirectory(third_party/quilt/themes Quilt/Themes)

# After qt_add_executable(myapp ...) and your QML module declaration
target_link_libraries(myapp PRIVATE Qt6::Quick Quilt::Quilt Quilt::Themes::Quilt)
```

`Quilt::Quilt` links all four library modules. For a smaller selection, use
`Quilt::Docking`, `Quilt::Controls`, `Quilt::Params` or `Quilt::Style`.
Keep the theme target that matches your QML import. The [C++ host build](../examples/cpp-host/CMakeLists.txt)
shows how to select Soft instead.

## Load plugins

[Build Quilt](../README.md#try-it) from the repository root. Run your application's
QML entry point with the resulting import path.

```sh
qml -I build/quilt/qml /path/to/Main.qml
```

In a C++ host using plugins, call `engine.addImportPath("/absolute/path/to/build/quilt/qml")`
before loading QML. Rebuild after changing files in `Quilt/` or `themes/`.

## First window

Save this as `Main.qml`. Drag the slider in the right panel to resize the
square. Moving either panel preserves its contents.

```qml
import QtQuick
import Quilt
import Quilt.Controls
import Quilt.Themes.Quilt

ApplicationWindow {
    id: window
    width: 800
    height: 480
    minimumWidth: dock.minimumWidth
    minimumHeight: dock.minimumHeight
    visible: true
    property real side: 120

    QuiltSpec { id: quilt }
    Component.onCompleted: Theme.spec = quilt

    DockArea {
        id: dock
        anchors.fill: parent
        DockPanel {
            panelId: "view"
            title: "Viewport"
            Rectangle {
                anchors.centerIn: parent
                width: window.side
                height: window.side
                color: "#4c8dff"
            }
        }
        DockPanel {
            panelId: "tools"
            title: "Size"
            area: Dock.Right
            Slider {
                anchors.centerIn: parent
                from: 10
                to: 300
                value: window.side
                onEdited: v => window.side = v
            }
        }
    }
}
```

## Troubleshooting

- **Missing QML runtime** — Try `qml6` or locate Qt's bin directory with
  `qmake6 -query QT_INSTALL_BINS`.
- **Module not installed** — Check that the build succeeded and the import
  path points to `build/quilt/qml`. Use the same Qt installation to build and run.
- **Unstyled window** — Import a [theme](theming.md) and assign `Theme.spec`.
  Quilt has no default theme.
