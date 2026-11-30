# Quilt's themes: one QML module per theme (Quilt.Themes.Quilt,
# Quilt.Themes.Soft, ...). Quilt has no theme of its own, so an application
# links and imports the one it uses, and only that one ends up in it:
#
#     add_subdirectory(path/to/Quilt)
#     add_subdirectory(path/to/Quilt/themes)
#     target_link_libraries(myapp PRIVATE Quilt::Controls Quilt::Themes::Soft)
#
# Quilt::Themes is every theme, with Quilt.Themes' Catalog listing them: for
# theme pickers that offer them all, like Quilt's own examples, tests and
# benchmarks. An application that uses one theme never needs it.
#
# A theme of your own needs none of this: a ThemeSpec anywhere will do.
# This layout is for themes shipped as modules. docs/theming.md explains.

cmake_minimum_required(VERSION 3.21)

if(NOT QUILT_LIBRARY_TYPE)
    set(QUILT_LIBRARY_TYPE STATIC)
endif()

add_subdirectory(Quilt)
add_subdirectory(Soft)
add_subdirectory(Bauhaus)

# One name per theme, for an application to link.
add_library(quilt_theme_quilt INTERFACE)
target_link_libraries(quilt_theme_quilt INTERFACE quiltquiltplugin)
add_library(Quilt::Themes::Quilt ALIAS quilt_theme_quilt)

add_library(quilt_theme_soft INTERFACE)
target_link_libraries(quilt_theme_soft INTERFACE quiltsoftplugin)
add_library(Quilt::Themes::Soft ALIAS quilt_theme_soft)

add_library(quilt_theme_bauhaus INTERFACE)
target_link_libraries(quilt_theme_bauhaus INTERFACE quiltbauhausplugin)
add_library(Quilt::Themes::Bauhaus ALIAS quilt_theme_bauhaus)

# Every theme, and the Catalog that lists them.
set_source_files_properties(Catalog.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_library(quiltthemes ${QUILT_LIBRARY_TYPE})
qt_add_qml_module(quiltthemes
    URI Quilt.Themes
    VERSION 1.0
    IMPORTS Quilt.Style
    DEPENDENCIES Quilt.Style Quilt.Themes.Quilt Quilt.Themes.Soft Quilt.Themes.Bauhaus
    QML_FILES
        Catalog.qml
)
target_link_libraries(quiltthemes PRIVATE Qt6::Quick)

add_library(quilt_themes INTERFACE)
target_link_libraries(quilt_themes INTERFACE quiltthemesplugin quilt_theme_quilt quilt_theme_soft quilt_theme_bauhaus)
add_library(Quilt::Themes ALIAS quilt_themes)
