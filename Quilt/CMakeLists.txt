# Optional: build Quilt as compiled QML modules, with qmlcachegen and the
# files embedded in your binary. You don't need this when you load Quilt from
# an import path (`qml -I`, QQmlEngine::addImportPath).
#
#   add_subdirectory(path/to/Quilt)
#   target_link_libraries(myapp PRIVATE Quilt::Quilt)
#
# Quilt::Quilt is everything. To take less, link the parts you import:
#   Quilt::Docking    import Quilt            (brings Quilt.Style)
#   Quilt::Controls   import Quilt.Controls   (brings Quilt.Style)
#   Quilt::Params     import Quilt.Params     (brings Quilt.Controls)
#   Quilt::Style      import Quilt.Style

# How the build is laid out: each module (Style, Controls, Params, and
# docking here) is a static library made by qt_add_qml_module. The INTERFACE
# libraries at the bottom are the names an app links against (Quilt::Quilt
# and friends); each pulls in its module and the modules it imports.
cmake_minimum_required(VERSION 3.21)

# Quilt needs Qt 6.8+ with Qt Quick and Qt Quick Controls.
find_package(Qt6 6.8 REQUIRED COMPONENTS Quick QuickControls2 ShaderTools)

# STATIC (the default) links Quilt into an application. The top-level
# CMakeLists.txt sets SHARED to build plugins that `qml` and the tests load.
if(NOT QUILT_LIBRARY_TYPE)
    set(QUILT_LIBRARY_TYPE STATIC)
endif()
# A static module is a library and a small plugin target that registers it. A
# loadable one is a single library that is its own plugin: split in two, the
# plugin depends on a library beside it, which Windows doesn't look for there.
if(QUILT_LIBRARY_TYPE STREQUAL "STATIC")
    set(QUILT_PLUGIN_SUFFIX plugin)
else()
    set(QUILT_PLUGIN_SUFFIX "")
endif()

if(QT_KNOWN_POLICY_QTP0001)
    qt_policy(SET QTP0001 NEW)      # resources under :/qt/qml, on the default import path
endif()
if(QT_KNOWN_POLICY_QTP0004)
    qt_policy(SET QTP0004 NEW)      # a qmldir for every directory that holds QML files
endif()

add_subdirectory(Style)
add_subdirectory(Controls)
add_subdirectory(Params)

# Docking's internal types (as `internal` in Quilt/qmldir).
set_source_files_properties(DockManager.qml DockStack.qml SplitHandles.qml SplitPull.qml
    PROPERTIES QT_QML_INTERNAL_TYPE TRUE)
# DockArea and DockManager import this script by filename. Exporting it in
# qmldir makes Qt reject repeated imports of the same module as ambiguous.
set_source_files_properties(LayoutTree.js PROPERTIES QT_QML_SKIP_QMLDIR_ENTRY TRUE)

qt_add_qml_module(quilt ${QUILT_LIBRARY_TYPE}
    PLUGIN_TARGET quilt${QUILT_PLUGIN_SUFFIX}
    OUTPUT_TARGETS quilt_parts
    URI Quilt
    VERSION 1.0
    IMPORTS Quilt.Style
    QML_FILES
        Dock.qml
        DockArea.qml
        DockPanel.qml
        DockStyle.qml
        DockWindow.qml
        DockManager.qml
        DockStack.qml
        SplitHandles.qml
        SplitPull.qml
        LayoutTree.js
)

target_link_libraries(quilt PRIVATE Qt6::Quick)
set_property(GLOBAL APPEND PROPERTY QUILT_MODULES quilt)
set_property(GLOBAL APPEND PROPERTY QUILT_PARTS ${quilt_parts})

# The names below are for linking; loadable plugins are found by import path.
if(NOT QUILT_LIBRARY_TYPE STREQUAL "STATIC")
    return()
endif()

# Linking a plugin target registers its module with the QML engine; no
# Q_IMPORT_QML_PLUGIN is needed.
add_library(quilt_docking INTERFACE)
target_link_libraries(quilt_docking INTERFACE quiltplugin quiltstyleplugin)
add_library(Quilt::Docking ALIAS quilt_docking)

add_library(quilt_style INTERFACE)
target_link_libraries(quilt_style INTERFACE quiltstyleplugin)
add_library(Quilt::Style ALIAS quilt_style)

add_library(quilt_controls INTERFACE)
target_link_libraries(quilt_controls INTERFACE quiltcontrolsplugin quiltstyleplugin)
add_library(Quilt::Controls ALIAS quilt_controls)

add_library(quilt_params INTERFACE)
target_link_libraries(quilt_params INTERFACE quiltparamsplugin quilt_controls)
add_library(Quilt::Params ALIAS quilt_params)

# Everything.
add_library(quilt_all INTERFACE)
target_link_libraries(quilt_all INTERFACE quilt_docking quilt_controls quilt_params)
add_library(Quilt::Quilt ALIAS quilt_all)

set_property(GLOBAL APPEND PROPERTY QUILT_NAMES
    quilt_docking quilt_style quilt_controls quilt_params quilt_all)
