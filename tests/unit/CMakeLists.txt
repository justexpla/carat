# The tests of carat's parts: one program with all its sources (but main.cpp), run once per suite.
find_package(Qt6 REQUIRED COMPONENTS Test QuickTest)

set(APP ${CMAKE_SOURCE_DIR}/app)

# The sources, definitions and libraries of carat itself, so that a new file needs nothing here.
get_target_property(sources carat SOURCES)
list(FILTER sources INCLUDE REGEX "^src/.*\\.(cpp|h)$")
list(REMOVE_ITEM sources src/main.cpp)
list(TRANSFORM sources PREPEND ${APP}/)
get_target_property(includes carat INCLUDE_DIRECTORIES)
list(FILTER includes EXCLUDE REGEX "\\$<|/carat_autogen|\\.rcc")

qt_add_executable(carat_tests
    main.cpp
    suites.h
    tst_platform.cpp
    tst_terminal.cpp
    tst_updater.cpp
    ${sources}
    ${APP}/resources/resources.qrc
)
set_target_properties(carat_tests PROPERTIES AUTORCC ON)
target_include_directories(carat_tests PRIVATE ${includes})
target_compile_definitions(carat_tests PRIVATE
    APP_VERSION="${CARAT_VERSION}"
    GHOSTTY_STATIC
    I18N_DIR="${APP}/i18n"
    QML_TESTS_DIR="${CMAKE_CURRENT_SOURCE_DIR}/qml"
)
target_link_libraries(carat_tests PRIVATE
    Qt6::Core Qt6::Gui Qt6::Widgets Qt6::Network Qt6::DBus Qt6::Qml Qt6::Quick Qt6::QuickControls2
    Qt6::Test Qt6::QuickTest
    ${GHOSTTY_VT_DIR}/lib/libghostty-vt.a util xcb
)

file(GLOB_RECURSE qml_files CONFIGURE_DEPENDS ${APP}/qml/*.qml ${APP}/qml/*.js)
foreach(file IN LISTS qml_files)
    file(RELATIVE_PATH alias ${APP}/qml ${file})
    set_source_files_properties(${file} PROPERTIES QT_RESOURCE_ALIAS ${alias})
endforeach()
set_source_files_properties(${APP}/qml/settings/components/SettingsMetrics.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(carat_tests
    URI Carat
    VERSION 1.0
    OUTPUT_DIRECTORY ${CMAKE_CURRENT_BINARY_DIR}/Carat
    QML_FILES ${qml_files}
    NO_CACHEGEN
    NO_LINT
)

foreach(suite platform terminal updater qml)
    add_test(NAME ${suite} COMMAND carat_tests ${suite})
    set_tests_properties(${suite} PROPERTIES TIMEOUT 60)
endforeach()
