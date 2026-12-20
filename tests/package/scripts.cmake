# Private scripts must be available to tooling but never exported as module
# scripts. Qt rejects a second import of a module that exports scripts.
foreach(script LayoutTree.js Controls/Expr.js Controls/ColorUtil.js Style/Icons.js)
    if(NOT EXISTS "${IMPORT}/Quilt/${script}")
        message(FATAL_ERROR "Missing SDK helper: Quilt/${script}")
    endif()
endforeach()

file(GLOB_RECURSE manifests "${IMPORT}/Quilt/qmldir")
foreach(manifest IN LISTS manifests)
    file(STRINGS "${manifest}" exports REGEX "[.]m?js[ \t]*$")
    if(exports)
        message(SEND_ERROR "${manifest} exports private scripts: ${exports}")
    endif()
endforeach()
