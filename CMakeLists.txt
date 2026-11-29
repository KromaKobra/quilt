# Builds Quilt's QML modules (and the themes, when the themes/ submodule is
# present) as loadable plugins under build/quilt/qml, for the examples, the
# tests and the benchmarks:
#
#     cmake -S . -B build/quilt -G Ninja && cmake --build build/quilt
#     qml -I build/quilt/qml examples/gallery.qml
#
# An application doesn't use this file: it adds the Quilt/ folder with
# add_subdirectory() and links Quilt::Quilt (docs/integration.md §1).

cmake_minimum_required(VERSION 3.21)
project(Quilt LANGUAGES CXX)

find_package(Qt6 6.8 REQUIRED COMPONENTS Quick QuickControls2 ShaderTools)
qt_standard_project_setup(REQUIRES 6.8)

# Plugins that `qml`, qmltestrunner and qmllint can load from one folder.
set(QUILT_LIBRARY_TYPE SHARED)
set(QT_QML_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/qml)

add_subdirectory(Quilt)
if(EXISTS ${CMAKE_CURRENT_SOURCE_DIR}/themes/CMakeLists.txt)
    add_subdirectory(themes)
endif()
