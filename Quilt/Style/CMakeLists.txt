# Quilt.Style: the theme tokens, and the icon, menu and tooltip that docking
# and controls both draw with. Built from ../CMakeLists.txt.

# Only used when building Quilt into a C++ app with CMake (docs/integration.md
# §1, option B). Marks Theme as a singleton and Flash as internal (as the
# qmldir does), then lists the module's files for Qt's QML compiler.
set_source_files_properties(Theme.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
set_source_files_properties(Flash.qml PROPERTIES QT_QML_INTERNAL_TYPE TRUE)

qt_add_library(quiltstyle STATIC)
qt_add_qml_module(quiltstyle
    URI Quilt.Style
    VERSION 1.0
    QML_FILES
        Theme.qml
        ThemeSpec.qml
        Skins.qml
        Surface.qml
        Face.qml
        FocusRing.qml
        CheckIndicator.qml
        SwitchIndicator.qml
        Track.qml
        Thumb.qml
        DialFace.qml
        Spinner.qml
        TabFace.qml
        Rule.qml
        WindowOverlay.qml
        Icon.qml
        Icons.js
        PopupBackground.qml
        Menu.qml
        MenuItem.qml
        MenuSeparator.qml
        Action.qml
        ToolTip.qml
        Tip.qml
        Rebind.qml
        Flash.qml
        Paint.js
)

target_link_libraries(quiltstyle PRIVATE Qt6::Quick Qt6::QuickControls2)
