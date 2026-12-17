# quiltshot: loads a QML window, plays a script of input and saves
# screenshots of whole windows, popups included. A developer tool for
# checking visuals after building Quilt.
#
#   cmake -S tools/quiltshot -B build/quiltshot && cmake --build build/quiltshot
#   QUILT_IMPORT=build/quilt/qml QT_QPA_PLATFORM=offscreen build/quiltshot/quiltshot examples/gallery.qml script.txt
#
# See main.cpp for script commands.

cmake_minimum_required(VERSION 3.21)
project(quiltshot LANGUAGES CXX)

# Qt Test provides the simulated mouse and keyboard (QTest::mouseClick, ...).
find_package(Qt6 6.8 REQUIRED COMPONENTS Quick Test)
qt_standard_project_setup(REQUIRES 6.8)

qt_add_executable(quiltshot main.cpp)
target_link_libraries(quiltshot PRIVATE Qt6::Quick Qt6::Test)
