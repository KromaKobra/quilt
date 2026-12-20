execute_process(COMMAND "${LINT}" -I "${IMPORT}" "${CMAKE_CURRENT_LIST_DIR}/../../examples/minimal.qml"
    RESULT_VARIABLE status OUTPUT_VARIABLE out ERROR_VARIABLE err)
if(NOT status STREQUAL "0" OR NOT "${out}${err}" STREQUAL "")
    message(FATAL_ERROR "SDK lint failed (${status}): ${out}${err}")
endif()
