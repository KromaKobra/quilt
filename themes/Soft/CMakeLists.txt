# Quilt.Themes.Soft: the Soft theme, its look and its font.
qt_add_qml_module(quiltsoft ${QUILT_LIBRARY_TYPE}
    PLUGIN_TARGET quiltsoft${QUILT_PLUGIN_SUFFIX}
    OUTPUT_TARGETS quiltsoft_parts
    URI Quilt.Themes.Soft
    VERSION 1.0
    IMPORTS Quilt.Style
    DEPENDENCIES Quilt.Style
    QML_FILES
        Soft.qml
        SoftLook.qml
    RESOURCES
        fonts/Nunito.ttf
        fonts/OFL.txt
)
target_link_libraries(quiltsoft PRIVATE Qt6::Quick)
set_property(GLOBAL APPEND PROPERTY QUILT_MODULES quiltsoft)
set_property(GLOBAL APPEND PROPERTY QUILT_PARTS ${quiltsoft_parts})
