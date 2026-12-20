# Checks a release package the two ways an application uses one:
#
#   linked   find_package(Quilt), with the modules in the executable
#   plugins  nothing linked; the package's qml/ folder is an import path. Not in
#            a Windows debug build: debug Qt refuses the package's release plugins
#
#   cmake -S tests/package -B build/package-test -DCMAKE_PREFIX_PATH="<Qt>;<package>"
#   cmake --build build/package-test && ctest --test-dir build/package-test

cmake_minimum_required(VERSION 3.22)
project(QuiltPackageTest LANGUAGES CXX)

find_package(Qt6 6.8 REQUIRED COMPONENTS Quick QuickControls2)
qt_standard_project_setup(REQUIRES 6.8)
option(TEST_FETCHCONTENT "Test the source distribution instead of the installed SDK" OFF)
if(TEST_FETCHCONTENT)
    include(FetchContent)
    FetchContent_Declare(Quilt SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../..")
    FetchContent_MakeAvailable(Quilt)
else()
    find_package(Quilt 1.0 REQUIRED)
endif()

qt_add_executable(linked main.cpp)
target_link_libraries(linked PRIVATE Qt6::Quick Quilt::Quilt Quilt::Themes)

qt_add_executable(plugins main.cpp)
target_link_libraries(plugins PRIVATE Qt6::Quick)

enable_testing()
add_test(NAME linked COMMAND linked)
if(NOT TEST_FETCHCONTENT AND NOT (WIN32 AND CMAKE_BUILD_TYPE STREQUAL "Debug"))
    add_test(NAME plugins COMMAND plugins "${Quilt_QML_DIR}")
    add_test(NAME sdk-scripts COMMAND "${CMAKE_COMMAND}"
        "-DIMPORT=${Quilt_QML_DIR}" -P "${CMAKE_CURRENT_SOURCE_DIR}/scripts.cmake")
    add_test(NAME lint-sdk COMMAND "${CMAKE_COMMAND}"
        "-DLINT=$<TARGET_FILE:Qt6::qmllint>" "-DIMPORT=${Quilt_QML_DIR}"
        -P "${CMAKE_CURRENT_SOURCE_DIR}/lint.cmake")
    list(APPEND tests plugins sdk-scripts lint-sdk)
endif()
# Without its import path the same program has to fail, or it proves nothing.
add_test(NAME needs-import-path COMMAND plugins)
set_tests_properties(needs-import-path PROPERTIES WILL_FAIL TRUE)
list(APPEND tests linked needs-import-path)
set_tests_properties(${tests} PROPERTIES
    TIMEOUT 60 ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_FORCE_STDERR_LOGGING=1")
if(WIN32)
    # Qt's DLLs, and nothing of Quilt's.
    set_tests_properties(${tests} PROPERTIES
        ENVIRONMENT_MODIFICATION "PATH=path_list_prepend:$<TARGET_FILE_DIR:Qt6::Core>")
elseif(CMAKE_SYSTEM_NAME STREQUAL "Linux")
    # The executable's RUNPATH doesn't extend to dependencies of dlopen'd
    # plugins. Use the selected Qt kit, never the Quilt build directory.
    set_tests_properties(${tests} PROPERTIES
        ENVIRONMENT_MODIFICATION "LD_LIBRARY_PATH=path_list_prepend:$<TARGET_FILE_DIR:Qt6::QuickControls2>")
endif()
