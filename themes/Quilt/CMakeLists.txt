# Quilt.Themes.Quilt: the Quilt theme and its look.
qt_add_qml_module(quiltquilt ${QUILT_LIBRARY_TYPE}
    PLUGIN_TARGET quiltquilt${QUILT_PLUGIN_SUFFIX}
    OUTPUT_TARGETS quiltquilt_parts
    URI Quilt.Themes.Quilt
    VERSION 1.0
    IMPORTS Quilt.Style
    DEPENDENCIES Quilt.Style
    QML_FILES
        QuiltSpec.qml
        QuiltLook.qml
)
target_link_libraries(quiltquilt PRIVATE Qt6::Quick)
set_property(GLOBAL APPEND PROPERTY QUILT_MODULES quiltquilt)
set_property(GLOBAL APPEND PROPERTY QUILT_PARTS ${quiltquilt_parts})
