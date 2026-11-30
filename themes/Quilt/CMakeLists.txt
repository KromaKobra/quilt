# Quilt.Themes.Quilt: the Quilt theme and its look.
qt_add_library(quiltquilt ${QUILT_LIBRARY_TYPE})
qt_add_qml_module(quiltquilt
    URI Quilt.Themes.Quilt
    VERSION 1.0
    IMPORTS Quilt.Style
    DEPENDENCIES Quilt.Style
    QML_FILES
        QuiltSpec.qml
        QuiltLook.qml
)
target_link_libraries(quiltquilt PRIVATE Qt6::Quick)
