# Prebuilt packages

Each [GitHub release](https://github.com/KromaKobra/quilt/releases) has Quilt
built for Windows (MSVC, x64) and Linux (GCC, x86-64), so an application can
use it without compiling it. A package works with **exactly** the Qt version in
its name. For any other Qt, [build Quilt with your application](getting-started.md#embed-with-cmake)
or [make a package](#make-a-package).

```
quilt-1.0.0-qt6.12.1-windows-x64.zip
quilt-1.0.0-qt6.12.1-linux-x86_64.zip
SHA256SUMS
```

| In the zip | For |
| --- | --- |
| `lib/`, `lib/cmake/Quilt/` | linking Quilt into a C++ application |
| `qml/` | loading Quilt as QML plugins |
| `quilt-build.json` | scripts: the Quilt version, Qt version and platform |

## Choose and verify the archive

Use a matching 64-bit desktop Qt kit and compatible C++ runtime. The Windows
build targets MSVC 2022 and the Linux build uses GCC on Ubuntu 22.04. For
MinGW, macOS, another Qt patch, or an incompatible distribution build, use
[source integration](getting-started.md#embed-with-cmake).

On Fedora or Arch Linux x86-64, try the Linux archive with Qt's official
6.12.1 `gcc_64` kit and compatible glibc and libstdc++ runtimes. CI tests this
archive on Ubuntu only. If you use your distribution's Qt packages, build
Quilt from source against that same installation. Rebuild after Qt upgrades
so the compiled QML matches your runtime.

Download your zip and `SHA256SUMS` into the same directory. On Linux run
`sha256sum --check --ignore-missing SHA256SUMS` and confirm your file reports
`OK`. In PowerShell run the following and compare the hash with the line for
your filename in `SHA256SUMS` before extracting.

```powershell
Get-FileHash .\quilt-1.0.0-qt6.12.1-windows-x64.zip -Algorithm SHA256
```

## Link it

Unpack the zip and tell CMake where it is, next to your Qt:

```sh
cmake -S . -B build -DCMAKE_PREFIX_PATH="$HOME/Qt/6.12.1/gcc_64;$HOME/quilt-1.0.0-qt6.12.1-linux-x86_64"
```

```cmake
find_package(Qt6 6.8 REQUIRED COMPONENTS Quick QuickControls2)
find_package(Quilt 1.0 REQUIRED)

target_link_libraries(myapp PRIVATE Qt6::Quick Quilt::Quilt Quilt::Themes::Quilt)
```

The targets are the ones `add_subdirectory()` gives, themes included
([Getting started](getting-started.md)). Quilt ends up inside your executable:
no separate Quilt plugins are needed. Deploy Qt, its platform plugins and the
Qt QML modules your application uses as usual. The Windows package has release and debug
libraries, and CMake picks the one that matches your build.

[tests/package](../tests/package/) is a small application built this way.

## Load it as plugins

Add the package's `qml/` folder to the import path, and link nothing:

```cpp
engine.addImportPath("/path/to/quilt-1.0.0-qt6.12.1-linux-x86_64/qml");
```

For a quick check, run `qml -I /path/to/sdk/qml examples/minimal.qml` from
the matching source checkout. The same path works with `qmllint -I`. Ship
the complete `qml/Quilt` tree so dependent modules and themes are available.

On Linux, `-I` tells the QML engine where to find Quilt. The system loader
also needs to find Qt's shared libraries, including `libQt6QuickControls2.so.6`.
For a Qt kit installed outside the system search path, launch the example
with a process-local library path. Adjust both paths to your installation.

```sh
kit="$HOME/Qt/6.12.1/gcc_64"
sdk="$HOME/quilt-1.0.0-qt6.12.1-linux-x86_64"
LD_LIBRARY_PATH="$kit/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    "$kit/bin/qml" -I "$sdk/qml" examples/minimal.qml
```

Use the same environment for a C++ host running from that kit. For a
distributed application, deploy the matching Qt libraries and configure
their lookup in your application bundle or launcher. Avoid setting a
system-wide Qt library path.

For a Python host using a compatible PySide6 runtime, set the path before
loading your entry point. This integration is outside the CI test matrix.

```python
engine.addImportPath("/path/to/sdk/qml")
engine.load("Main.qml")
```

Keep Quilt's MIT notice and the Nunito and Jost notices in the Soft and
Bauhaus font directories when distributing those resources. See
[theme licences](../themes/README.md#licences).

On Windows the plugins are release builds, which a debug build of Qt refuses to
load. Link Quilt in a debug build instead.

## Make a package

With the Qt to build for, CMake, Ninja and a C++ compiler (on Windows, in an
x64 developer shell), from the root of this repository:

```sh
cmake -DQT_DIR=$HOME/Qt/6.12.1/gcc_64 -P packaging/package.cmake
```

The zip is written to `dist/`. PowerShell needs quotes: `"-DQT_DIR=C:/Qt/6.12.1/msvc2022_64"`.

To install what you have built without packaging it, use `cmake --install`:
the ordinary build installs the plugins, and one configured with
`-DQUILT_LIBRARY_TYPE=STATIC` installs the libraries `find_package(Quilt)` finds.
