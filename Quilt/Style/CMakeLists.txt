# Quilt.Style: the theme engine (native/: Box, Part, Theme, ThemeScope and
# the types a theme is written in) and the icon, menu and
# tooltip that docking and controls both draw with. Built from
# ../CMakeLists.txt. docs/theming.md explains how the pieces fit.

# Icon.qml imports this file directly. Exporting the script in qmldir makes
# Qt 6.8 reject applications that import Style through multiple modules.
set_source_files_properties(Icons.js PROPERTIES QT_QML_SKIP_QMLDIR_ENTRY TRUE)
# Only Icon makes these.
set_source_files_properties(IconFill.qml PROPERTIES QT_QML_INTERNAL_TYPE TRUE)
qt_add_qml_module(quiltstyle ${QUILT_LIBRARY_TYPE}
    PLUGIN_TARGET quiltstyle${QUILT_PLUGIN_SUFFIX}
    OUTPUT_TARGETS quiltstyle_parts
    URI Quilt.Style
    VERSION 1.0
    QML_FILES
        TrackPart.qml
        SwitchPart.qml
        CheckPart.qml
        DialPart.qml
        Spinner.qml
        WindowOverlay.qml
        Icon.qml
        IconFill.qml
        Icons.js
        Menu.qml
        MenuItem.qml
        MenuSeparator.qml
        Action.qml
        ToolTip.qml
        Tip.qml
        Rebind.qml
    SOURCES
        native/quiltshadow.h
        native/quiltmaterial.h
        native/quiltboxpaint.h
        native/quiltbox.h native/quiltbox.cpp
        native/quiltcorners.h native/quiltcorners.cpp
        native/quilttokens.h native/quilttokens.cpp
        native/quilttextstyle.h native/quilttextstyle.cpp
        native/quiltpartstyle.h native/quiltpartstyle.cpp
        native/quilttheme.h native/quilttheme.cpp
        native/quiltpart.h native/quiltpart.cpp
)

# The Box and WindowCorners shaders, compiled for every graphics API Qt Quick runs on. BATCHABLE
# adds the vertex shader variant the scene graph needs to merge boxes into
# one draw call; `flat` and tanh() need GLSL 1.30 (ES 3.0) or later.
qt_add_shaders(quiltstyle "quiltstyle_shaders"
    BATCHABLE
    GLSL "300es,330"
    PREFIX "/qt/qml/Quilt/Style"
    OUTPUT_TARGETS quiltstyle_shader_parts
    FILES
        native/shaders/box.vert
        native/shaders/box.frag
        native/shaders/corners.vert
        native/shaders/corners.frag
)

target_link_libraries(quiltstyle PRIVATE Qt6::Quick Qt6::QuickControls2)
set_property(GLOBAL APPEND PROPERTY QUILT_MODULES quiltstyle)
set_property(GLOBAL APPEND PROPERTY QUILT_PARTS ${quiltstyle_parts} ${quiltstyle_shader_parts})
target_include_directories(quiltstyle PRIVATE native)
