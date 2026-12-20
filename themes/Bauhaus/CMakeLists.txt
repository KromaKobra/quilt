# Quilt.Themes.Bauhaus: the Bauhaus theme, its look and its font.
qt_add_qml_module(quiltbauhaus ${QUILT_LIBRARY_TYPE}
    PLUGIN_TARGET quiltbauhaus${QUILT_PLUGIN_SUFFIX}
    OUTPUT_TARGETS quiltbauhaus_parts
    URI Quilt.Themes.Bauhaus
    VERSION 1.0
    IMPORTS Quilt.Style
    DEPENDENCIES Quilt.Style
    QML_FILES
        Bauhaus.qml
        BauhausLook.qml
    RESOURCES
        fonts/Jost.ttf
        fonts/OFL.txt
)
target_link_libraries(quiltbauhaus PRIVATE Qt6::Quick)
set_property(GLOBAL APPEND PROPERTY QUILT_MODULES quiltbauhaus)
set_property(GLOBAL APPEND PROPERTY QUILT_PARTS ${quiltbauhaus_parts})
