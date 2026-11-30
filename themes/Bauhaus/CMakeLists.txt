# Quilt.Themes.Bauhaus: the Bauhaus theme, its look and its font.
qt_add_library(quiltbauhaus ${QUILT_LIBRARY_TYPE})
qt_add_qml_module(quiltbauhaus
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
