# Quilt.Params: the optional reference parameter engine. Built from
# ../CMakeLists.txt.

qt_add_qml_module(quiltparams ${QUILT_LIBRARY_TYPE}
    PLUGIN_TARGET quiltparams${QUILT_PLUGIN_SUFFIX}
    OUTPUT_TARGETS quiltparams_parts
    URI Quilt.Params
    VERSION 1.0
    QML_FILES
        Parameter.qml
        ParameterSet.qml
        MergedParameter.qml
)

target_link_libraries(quiltparams PRIVATE Qt6::Quick)
set_property(GLOBAL APPEND PROPERTY QUILT_MODULES quiltparams)
set_property(GLOBAL APPEND PROPERTY QUILT_PARTS ${quiltparams_parts})
