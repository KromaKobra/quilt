# Quilt's bundled themes: one QML module per theme (Quilt.Themes.Soft, ...)
# and Quilt.Themes, whose Catalog lists them for theme menus
# (Theme.available reads it). Optional: Quilt works without them.
#
# Kept as its own repository (a git submodule of Quilt's) so themes can be
# released on their own. Built from Quilt's top-level CMakeLists.txt, or
# by an application after Quilt itself:
#
#     add_subdirectory(path/to/Quilt)
#     add_subdirectory(path/to/Quilt/themes)
#     target_link_libraries(myapp PRIVATE Quilt::Quilt Quilt::Themes)
#
# A theme of your own needs none of this: a ThemeSpec anywhere will do.
# This layout is for themes shipped as modules. docs/theming.md explains.

cmake_minimum_required(VERSION 3.21)

if(NOT QUILT_LIBRARY_TYPE)
    set(QUILT_LIBRARY_TYPE STATIC)
endif()

add_subdirectory(Soft)

qt_add_library(quiltthemes ${QUILT_LIBRARY_TYPE})
qt_add_qml_module(quiltthemes
    URI Quilt.Themes
    VERSION 1.0
    IMPORTS Quilt.Style
    DEPENDENCIES Quilt.Style Quilt.Themes.Soft
    QML_FILES
        Catalog.qml
)
target_link_libraries(quiltthemes PRIVATE Qt6::Quick)

add_library(quilt_themes INTERFACE)
target_link_libraries(quilt_themes INTERFACE quiltthemesplugin quiltsoftplugin)
add_library(Quilt::Themes ALIAS quilt_themes)
