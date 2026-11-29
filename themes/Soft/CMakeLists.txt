# Quilt.Themes.Soft: the Soft theme, its look and its font.
qt_add_library(quiltsoft ${QUILT_LIBRARY_TYPE})
qt_add_qml_module(quiltsoft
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
