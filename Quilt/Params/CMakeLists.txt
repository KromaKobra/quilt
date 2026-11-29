# Quilt.Params: the optional reference parameter engine. Built from
# ../CMakeLists.txt.

# Only used when building Quilt into a C++ app with CMake (docs/integration.md
# §1, option B). Lists the module's files for Qt's QML compiler.
qt_add_library(quiltparams ${QUILT_LIBRARY_TYPE})
qt_add_qml_module(quiltparams
    URI Quilt.Params
    VERSION 1.0
    QML_FILES
        Parameter.qml
        ParameterSet.qml
        MergedParameter.qml
)

target_link_libraries(quiltparams PRIVATE Qt6::Quick)
