# Makes a release package: the libraries find_package(Quilt) finds and the
# loadable plugins, in one zip. Run it with a compiler on PATH (on Windows, in
# an x64 developer shell):
#
#   cmake -DQT_DIR=~/Qt/6.12.1/gcc_64 -P packaging/package.cmake
#
#   QT_DIR   the Qt to build for, the folder holding lib/cmake/Qt6
#   VERSION  version in the file name; the project's version if not given
#   OUT      folder for the zip (dist)
#   WORK     build folder (build/package)

cmake_minimum_required(VERSION 3.21)
get_filename_component(root "${CMAKE_CURRENT_LIST_DIR}/.." ABSOLUTE)
if(NOT QT_DIR)
    message(FATAL_ERROR "Set QT_DIR to the Qt to build for: cmake -DQT_DIR=... -P packaging/package.cmake")
endif()
file(TO_CMAKE_PATH "${QT_DIR}" QT_DIR)
file(REAL_PATH "${QT_DIR}" QT_DIR EXPAND_TILDE)
if(NOT EXISTS "${QT_DIR}/lib/cmake/Qt6/Qt6Config.cmake")
    message(FATAL_ERROR "${QT_DIR} has no lib/cmake/Qt6: is it the folder of a Qt 6 kit?")
endif()
if(NOT OUT)
    set(OUT "${root}/dist")
endif()
if(NOT WORK)
    set(WORK "${root}/build/package")
endif()
get_filename_component(OUT "${OUT}" ABSOLUTE)
get_filename_component(WORK "${WORK}" ABSOLUTE)
if(DEFINED VERSION AND NOT VERSION MATCHES "^[0-9]+[.][0-9]+[.][0-9]+(-[0-9A-Za-z]+([.-][0-9A-Za-z]+)*)?$")
    message(FATAL_ERROR "Invalid Quilt version: ${VERSION}")
endif()
file(REMOVE_RECURSE "${WORK}/stage")

function(build name config)
    execute_process(COMMAND_ERROR_IS_FATAL ANY COMMAND ${CMAKE_COMMAND}
        -S "${root}" -B "${WORK}/${name}" -G Ninja
        -DQT_QML_GENERATE_QMLLS_INI=OFF "-DCMAKE_BUILD_TYPE=${config}" "-DCMAKE_PREFIX_PATH=${QT_DIR}"
        # Exactly this Qt: a Qt6_ROOT in the environment would beat the prefix path.
        "-DQt6_DIR=${QT_DIR}/lib/cmake/Qt6" ${ARGN})
    execute_process(COMMAND_ERROR_IS_FATAL ANY
        COMMAND ${CMAKE_COMMAND} --build "${WORK}/${name}")
    execute_process(COMMAND_ERROR_IS_FATAL ANY
        COMMAND ${CMAKE_COMMAND} --install "${WORK}/${name}" --prefix "${WORK}/stage")
endfunction()

# The plugins leave compiling their QML to the Qt that loads them: compiled
# ahead, it can need private symbols that another build of the same Qt, such as
# a Linux distribution's, doesn't export.
build(plugins Release -DQUILT_LIBRARY_TYPE=SHARED -DQT_QML_NO_CACHEGEN=ON)
build(static Release -DQUILT_LIBRARY_TYPE=STATIC)
if(CMAKE_HOST_WIN32)
    # MSVC can't link release libraries into a debug application. No /Zi: the
    # libraries would refer to .pdb files that aren't in the package.
    build(static-debug Debug -DQUILT_LIBRARY_TYPE=STATIC "-DCMAKE_CXX_FLAGS_DEBUG=/MDd /Ob0 /Od /RTC1")
endif()

file(READ "${WORK}/stage/quilt-build.json" info)
foreach(key quilt qt platform)
    string(JSON ${key} GET "${info}" ${key})
endforeach()
if(NOT VERSION)
    set(VERSION "${quilt}")
endif()
string(REGEX REPLACE "-.*$" "" base_version "${VERSION}")
if(NOT base_version STREQUAL quilt)
    message(FATAL_ERROR "Packaging ${VERSION}, but project() in CMakeLists.txt says ${quilt}")
endif()

set(name "quilt-${VERSION}-qt${qt}-${platform}")
file(REMOVE_RECURSE "${WORK}/${name}")
file(RENAME "${WORK}/stage" "${WORK}/${name}")
file(MAKE_DIRECTORY "${OUT}")
execute_process(COMMAND_ERROR_IS_FATAL ANY WORKING_DIRECTORY "${WORK}"
    COMMAND ${CMAKE_COMMAND} -E tar cf "${OUT}/${name}.zip" --format=zip "${name}")
message(STATUS "Packaged ${OUT}/${name}.zip")
