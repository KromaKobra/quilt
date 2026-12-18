# Quilt.Style: the theme engine (native/: Box, Part, Theme, ThemeScope and
# the types a theme is written in) and the icon, menu and
# tooltip that docking and controls both draw with. Built from
# ../CMakeLists.txt. docs/theming.md explains how the pieces fit.

qt_add_library(quiltstyle ${QUILT_LIBRARY_TYPE})
qt_add_qml_module(quiltstyle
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
    FILES
        native/shaders/box.vert
        native/shaders/box.frag
        native/shaders/corners.vert
        native/shaders/corners.frag
)

target_link_libraries(quiltstyle PRIVATE Qt6::Quick Qt6::QuickControls2)
target_include_directories(quiltstyle PRIVATE native)
