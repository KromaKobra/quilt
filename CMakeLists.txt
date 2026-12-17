# Builds Quilt's QML modules and its themes as loadable plugins under
# build/quilt/qml, for the examples, the tests and the benchmarks:
#
#     cmake -S . -B build/quilt -G Ninja && cmake --build build/quilt
#     qml -I build/quilt/qml examples/gallery.qml
#
# An application doesn't use this file: it adds the Quilt/ folder with
# add_subdirectory() and links Quilt::Quilt (docs/getting-started.md).

cmake_minimum_required(VERSION 3.21)
project(Quilt LANGUAGES CXX)

find_package(Qt6 6.8 REQUIRED COMPONENTS Quick QuickControls2 ShaderTools)
qt_standard_project_setup(REQUIRES 6.8)

# Plugins that `qml`, qmltestrunner and qmllint can load from one folder.
set(QUILT_LIBRARY_TYPE SHARED)
set(QT_QML_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/qml)
# Write .qmlls.ini files that point the QML language server (qmlls) at this
# build, so editors can see the C++ types in Quilt.Style.
set(QT_QML_GENERATE_QMLLS_INI ON)
# examples/, tests/ and bench/ aren't modules and get none of their own;
# qmlls looks in parent folders, so this one at the root covers them.
file(CONFIGURE OUTPUT ${CMAKE_SOURCE_DIR}/.qmlls.ini CONTENT
    "[General]\nbuildDir=\"${QT_QML_OUTPUT_DIRECTORY}\"\nno-cmake-calls=false\n")

add_subdirectory(Quilt)
add_subdirectory(themes)
