# A C++ application that embeds Quilt as compiled QML modules and edits a
# C++ object (shape.h) with Quilt's controls.
#
#   cmake -S examples/cpp-host -B build/cpp-host
#   cmake --build build/cpp-host
#   ./build/cpp-host/quilt-cpp-host

cmake_minimum_required(VERSION 3.21)
project(QuiltCppHost LANGUAGES CXX)

# Qt 6.8 or newer, with Qt Quick and Qt Quick Controls.
find_package(Qt6 6.8 REQUIRED COMPONENTS Quick QuickControls2)
qt_standard_project_setup(REQUIRES 6.8)

# Point this at your copy of the Quilt folder. (The second argument names the
# build directory; keeping it "Quilt" keeps Qt's tooling happy.)
add_subdirectory(../../Quilt Quilt)
# And its themes, of which the application links one (below). The build
# directory again follows the module name: Quilt/Themes.
add_subdirectory(../../themes Quilt/Themes)

# The program, and its own QML module "CppHost": Main.qml, plus the C++ type
# Shape (shape.h), which QML_ELEMENT makes available to QML as `Shape`.
qt_add_executable(quilt-cpp-host main.cpp)
qt_add_qml_module(quilt-cpp-host
    URI CppHost
    QML_FILES Main.qml
    SOURCES shape.h
)

# Quilt::Quilt is every module. Quilt::Docking or Quilt::Controls alone
# also work, if that is all the application imports. Quilt has no theme of
# its own: the application links the one it uses, and no other ends up in it.
target_link_libraries(quilt-cpp-host PRIVATE Qt6::Quick Quilt::Quilt Quilt::Themes::Soft)
