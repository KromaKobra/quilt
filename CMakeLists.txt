# Builds Quilt's QML modules and its themes as loadable plugins under
# build/quilt/qml, for the examples, the tests and the benchmarks:
#
#     cmake -S . -B build/quilt -G Ninja && cmake --build build/quilt
#     qml -I build/quilt/qml examples/gallery.qml
#
# Embedded builds expose static targets without installing or writing editor settings.
# `cmake --install` installs what was built: the loadable plugins, or with
# -DQUILT_LIBRARY_TYPE=STATIC the libraries find_package(Quilt) finds. A release
# has both in one folder (packaging/package.cmake).

cmake_minimum_required(VERSION 3.21)
project(Quilt VERSION 1.1.0 LANGUAGES CXX)

find_package(Qt6 6.8 REQUIRED COMPONENTS Quick QuickControls2 ShaderTools)
qt_standard_project_setup(REQUIRES 6.8)

if(NOT PROJECT_IS_TOP_LEVEL)
    set(QUILT_LIBRARY_TYPE STATIC)
    set(QT_QML_OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/qml")
    add_subdirectory(Quilt)
    add_subdirectory(themes)
    return()
endif()

# Plugins that `qml`, qmltestrunner and qmllint can load from one folder.
if(NOT QUILT_LIBRARY_TYPE)
    set(QUILT_LIBRARY_TYPE SHARED)
endif()
set(QT_QML_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/qml)
# Write .qmlls.ini files that point the QML language server (qmlls) at this
# build, so editors can see the C++ types in Quilt.Style.
option(QT_QML_GENERATE_QMLLS_INI "Generate editor settings" ON)
if(QT_QML_GENERATE_QMLLS_INI)
    # A root file covers examples, tests and benchmarks as well.
    file(CONFIGURE OUTPUT ${CMAKE_SOURCE_DIR}/.qmlls.ini CONTENT
        "[General]\nbuildDir=\"${QT_QML_OUTPUT_DIRECTORY}\"\nno-cmake-calls=false\n")
endif()

add_subdirectory(Quilt)
add_subdirectory(themes)
include(packaging/install.cmake)
