# Install rules, included by the top-level CMakeLists.txt.
#
#   SHARED   qml/Quilt/...            plugins: add qml/ to the QML import path
#   STATIC   lib/, lib/cmake/Quilt/   libraries: find_package(Quilt)

include(GNUInstallDirs)
get_property(modules GLOBAL PROPERTY QUILT_MODULES)

# What this was built for, for scripts that install a release.
string(TOLOWER "${CMAKE_SYSTEM_NAME}-${CMAKE_SYSTEM_PROCESSOR}" platform)
string(REPLACE "windows-amd64" "windows-x64" platform "${platform}")
file(WRITE "${CMAKE_BINARY_DIR}/quilt-build.json"
    "{\n  \"quilt\": \"${PROJECT_VERSION}\",\n  \"qt\": \"${Qt6_VERSION}\",\n  \"platform\": \"${platform}\"\n}\n")
install(FILES "${CMAKE_BINARY_DIR}/quilt-build.json" "${CMAKE_SOURCE_DIR}/LICENSE" DESTINATION .)

if(NOT QUILT_LIBRARY_TYPE STREQUAL "STATIC")
    foreach(module IN LISTS modules)
        get_target_property(uri ${module} QT_QML_MODULE_URI)
        string(REPLACE "." "/" path "${uri}")
        install(TARGETS ${module}
            RUNTIME DESTINATION qml/${path}
            LIBRARY DESTINATION qml/${path})
        install(FILES
                "${QT_QML_OUTPUT_DIRECTORY}/${path}/qmldir"
                "${QT_QML_OUTPUT_DIRECTORY}/${path}/${module}.qmltypes"
            DESTINATION qml/${path})
    endforeach()
    # Tooling reads the files referenced by qmldir directly from disk.
    install(DIRECTORY "${QT_QML_OUTPUT_DIRECTORY}/" DESTINATION qml
        FILES_MATCHING PATTERN "*.qml" PATTERN "*.js" PATTERN "*.mjs"
        PATTERN "*.ttf" PATTERN "OFL.txt")
    return()
endif()

# Each module is a library and a plugin target that registers it, plus object
# files ("parts") holding its embedded QML and shaders. An application links
# them through the quilt_* names, which QuiltConfig.cmake calls Quilt::*.
get_property(parts GLOBAL PROPERTY QUILT_PARTS)
get_property(names GLOBAL PROPERTY QUILT_NAMES)
set(plugins ${modules})
list(TRANSFORM plugins APPEND plugin)
# MSVC can't link a release library into a debug application, so a release has
# both; the postfix and the folder per configuration let them share a prefix.
set_target_properties(${modules} ${plugins} PROPERTIES DEBUG_POSTFIX d)

set(QUILT_QML_DIR qml)
set(config_dir "${CMAKE_INSTALL_LIBDIR}/cmake/Quilt")
install(TARGETS ${modules} ${plugins} ${parts} ${names}
    EXPORT QuiltTargets
    ARCHIVE DESTINATION ${CMAKE_INSTALL_LIBDIR}
    OBJECTS DESTINATION ${CMAKE_INSTALL_LIBDIR}/quilt-objects-$<CONFIG>)
install(EXPORT QuiltTargets DESTINATION ${config_dir})

include(CMakePackageConfigHelpers)
configure_package_config_file(packaging/QuiltConfig.cmake.in
    "${CMAKE_BINARY_DIR}/QuiltConfig.cmake" INSTALL_DESTINATION ${config_dir}
    PATH_VARS QUILT_QML_DIR)
write_basic_package_version_file("${CMAKE_BINARY_DIR}/QuiltConfigVersion.cmake"
    COMPATIBILITY SameMajorVersion)
install(FILES "${CMAKE_BINARY_DIR}/QuiltConfig.cmake" "${CMAKE_BINARY_DIR}/QuiltConfigVersion.cmake"
    DESTINATION ${config_dir})
