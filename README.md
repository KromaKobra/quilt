<div align="center">

<img src="assets/logo-512-transparent.png" width="120" alt="Quilt logo">

# Quilt

### The editor interface, ready-made for Qt Quick

**Dockable panels**, property inspectors and swappable themes.<br>
You build the tool. Quilt handles the window around it.

![Qt 6.8+](https://img.shields.io/badge/Qt-6.8%2B-179C98?style=for-the-badge&logo=qt&logoColor=white&labelColor=black)&nbsp;&nbsp;
![C++17](https://img.shields.io/badge/C%2B%2B-17-179C98?style=for-the-badge&logo=cplusplus&logoColor=white&labelColor=black)&nbsp;&nbsp;
![CMake 3.21+](https://img.shields.io/badge/CMake-3.21%2B-179C98?style=for-the-badge&logo=cmake&logoColor=white&labelColor=black)

[**Try it**](#try-it) &nbsp;·&nbsp; [**Examples**](examples/README.md) &nbsp;·&nbsp; [**Add it to your app**](docs/getting-started.md) &nbsp;·&nbsp; [**Documentation**](docs/README.md)

<br>

<img src="docs/img/demo.gif" width="840" alt="A value is dragged in the inspector and two shapes turn, the inspector is docked to the other side of the window, then the whole interface changes theme twice">

<sub>Drag a value. Move a panel. Change the whole look.</sub>

</div>

## What is Quilt?

Almost all digital tools tend to be built from panels, and use similar controls. Image editors, game engines and 3D tools all share a similar layout and have the same number inputs, color pickers, and so on. Why spend your time designing panels and controls when this has already been done a million times?

Quilt's goal is to give you a ready-made framework for panels and controls with thorough user experience testing handled for you. You just drop what panels and controls you're using, and then spend your time on the tools that make your project unique.

Quilt is built for
[Qt Quick](https://doc.qt.io/qt-6/qtquick-index.html), a widely compatible and highly customizable frontend toolkit using the QML language.


## Themes

Quilt currently has three built-in themes, each with a light and a dark mode, but you can [write your own](docs/theming.md#create-a-theme) to keep your app unique.

| Quilt | Soft | Bauhaus |
| :---: | :---: | :---: |
| ![Controls in the Quilt theme: flat, dark and quiet with a blue accent](docs/img/theme-quilt.png) | ![Controls in the Soft theme: rounded and raised with an orange accent](docs/img/theme-soft.png) | ![Controls in the Bauhaus theme: geometric shapes in red, yellow, blue and black](docs/img/theme-bauhaus.png) |

## Install

[Build Quilt with your app](docs/getting-started.md#embed-with-cmake) using CMake
FetchContent and the `v1.0.0` tag. For Qt 6.12.1 on Windows x64 (MSVC) or
Linux x86-64 (GCC), [download an SDK](https://github.com/KromaKobra/quilt/releases)
and follow the [prebuilt guide](docs/prebuilt.md).

## Try it

You need **Qt 6.8+** (with Qt Quick, Quick Controls, Quick Shapes, Shader Tools
and the QML runtime), **CMake 3.21+** and a **C++17 compiler**.

```sh
git clone https://github.com/KromaKobra/quilt.git
cd quilt
cmake -S . -B build/quilt
cmake --build build/quilt --parallel 4
qml -I build/quilt/qml examples/minimal.qml
```

Drag **Size** to resize the square, then drag the **Inspector** tab out of the window.

> [!TIP]
> `qml: command not found`? Some systems name it `qml6` or `qml-qt6`.
> See [setup help](docs/getting-started.md#troubleshooting).

## What the code looks like

Every value control follows the same pattern: give it a value, then write the edit back.

```qml
NumberField {
    value: box.size                // show your value
    onEdited: v => box.size = v    // save the change
}
```

<details>
<summary><b>Show a complete app with two dockable panels</b></summary>

<br>

Dragging the number resizes the square.

```qml
import QtQuick
import Quilt
import Quilt.Controls
import Quilt.Themes.Quilt

ApplicationWindow {
    width: 800
    height: 480
    visible: true

    QuiltSpec { id: quilt }
    Component.onCompleted: Theme.spec = quilt

    DockArea {
        anchors.fill: parent

        DockPanel {
            panelId: "view"
            title: "Viewport"
            Rectangle {
                id: box
                property real size: 120
                anchors.centerIn: parent
                width: size
                height: size
                color: "#4c8dff"
            }
        }

        DockPanel {
            panelId: "inspector"
            title: "Inspector"
            area: Dock.Right
            Inspector {
                anchors.fill: parent
                PropertyRow {
                    label: "Size"
                    NumberField {
                        value: box.size
                        from: 10
                        to: 300
                        onEdited: v => box.size = v
                    }
                }
            }
        }
    }
}
```

</details>

Ready to use it in your own project? [Add Quilt to your app](docs/getting-started.md).

## Where to go next

| I want to… | Go to |
| --- | --- |
| See everything Quilt can do | [Examples](examples/README.md) |
| Add it to my project | [Getting started](docs/getting-started.md) |
| Use it without compiling it | [Prebuilt packages](docs/prebuilt.md) |
| Arrange panels and save layouts | [Docking guide](docs/docking.md) |
| Build an inspector with undo | [Controls guide](docs/controls.md) |
| Look up a property or signal | [API reference](docs/README.md) |

## Contributing

Bug reports and pull requests are welcome. [CONTRIBUTING.md](CONTRIBUTING.md)
shows where the code lives and how to run the tests.

## License

Quilt is open source under the [MIT License](LICENSE). You can use it in any
project, including commercial ones, as long as you keep the copyright notice.
The fonts bundled with two of the themes have [their own license](themes/README.md#licences).
