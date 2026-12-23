cmake_minimum_required(VERSION 3.21)

# carat's version: the VERSION file. A change of it reconfigures the build.
file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/VERSION" CARAT_VERSION LIMIT_COUNT 1)
if(NOT CARAT_VERSION)
    set(CARAT_VERSION "unknown")
endif()
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/VERSION")

# The oldest macOS that Qt 6.10 runs on. Without it carat would need the version of the Mac it is built on.
set(CMAKE_OSX_DEPLOYMENT_TARGET "13.0" CACHE STRING "Oldest macOS to run on")

project(carat LANGUAGES CXX)
if(APPLE)
    enable_language(OBJCXX)
endif()

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE Release)
endif()

find_package(Qt6 6.8 REQUIRED COMPONENTS Core Gui Widgets Network DBus Qml Quick QuickControls2 ShaderTools LinguistTools)
# The texts are written in English; app/i18n holds the translations (carat_<language>.ts).
# A new language: add it here, then build the target update_translations to create its file.
qt_standard_project_setup(REQUIRES 6.8
    I18N_SOURCE_LANGUAGE en
    I18N_TRANSLATED_LANGUAGES ru
)

add_subdirectory(app)

# The fast tests, in a build of their own: scripts/test.sh unit.
option(CARAT_TESTS "Build the tests" OFF)
if(CARAT_TESTS)
    enable_testing()
    add_subdirectory(tests/unit)
endif()
