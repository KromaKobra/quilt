# Quilt.Controls: the value controls, the property grid and the window
# chrome. Built from ../CMakeLists.txt.

# The two properties mark which files are singletons and which are internal,
# the same information the qmldir file gives (keep the two in step).
set_source_files_properties(Expression.qml ColorHistory.qml Clipboard.qml
    PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
set_source_files_properties(ValueEdit.qml FieldFrame.qml Caret.qml ColorPicker.qml PressOutside.qml
    PROPERTIES QT_QML_INTERNAL_TYPE TRUE)
# These helpers are imported by filename, just like LayoutTree.js in Quilt.
set_source_files_properties(Expr.js ColorUtil.js PROPERTIES QT_QML_SKIP_QMLDIR_ENTRY TRUE)

# A static library holding the compiled module. qt_add_qml_module lists
# every file of the module; Qt's tools then precompile the QML and embed it.
qt_add_qml_module(quiltcontrols ${QUILT_LIBRARY_TYPE}
    PLUGIN_TARGET quiltcontrols${QUILT_PLUGIN_SUFFIX}
    OUTPUT_TARGETS quiltcontrols_parts
    URI Quilt.Controls
    VERSION 1.0
    IMPORTS Quilt.Style
    QML_FILES
        Inspector.qml
        Section.qml
        PropertyRow.qml
        NumberField.qml
        TextField.qml
        TextArea.qml
        CheckBox.qml
        Switch.qml
        SegmentedButton.qml
        ComboBox.qml
        Slider.qml
        VectorField.qml
        ColorField.qml
        Knob.qml
        DateField.qml
        Label.qml
        Button.qml
        IconButton.qml
        ScrollBar.qml
        ProgressBar.qml
        BusyIndicator.qml
        ApplicationWindow.qml
        TitleBar.qml
        MenuBar.qml
        MenuBarItem.qml
        Param.qml
        Expression.qml
        ValueEdit.qml
        FieldFrame.qml
        Caret.qml
        PressOutside.qml
        ColorPicker.qml
        ColorHistory.qml
        Clipboard.qml
        Expr.js
        ColorUtil.js
)

target_link_libraries(quiltcontrols PRIVATE Qt6::Quick Qt6::QuickControls2)
set_property(GLOBAL APPEND PROPERTY QUILT_MODULES quiltcontrols)
set_property(GLOBAL APPEND PROPERTY QUILT_PARTS ${quiltcontrols_parts})
