include(GNUInstallDirs)

qt_add_executable(carat
    src/main.cpp
    src/translator.cpp src/translator.h
    src/platform/apptheme.cpp src/platform/apptheme.h
    src/platform/autostart.cpp src/platform/autostart.h
    src/platform/configfiles.cpp src/platform/configfiles.h
    src/platform/shells.cpp src/platform/shells.h
    src/platform/globalshortcut.cpp src/platform/globalshortcut.h
    src/platform/portalshortcut.cpp src/platform/portalshortcut.h
    src/platform/taskbarhint.cpp src/platform/taskbarhint.h
    src/platform/trayicon.cpp src/platform/trayicon.h
    src/platform/updater.cpp src/platform/updater.h
    src/platform/x11connection.h
    src/fonts/fontmanager.cpp src/fonts/fontmanager.h
    src/fonts/fontlistmodel.cpp src/fonts/fontlistmodel.h
    src/terminal/boxdrawing.cpp src/terminal/boxdrawing.h
    src/terminal/colorschemes.cpp src/terminal/colorschemes.h
    src/terminal/notifications.cpp src/terminal/notifications.h
    src/terminal/ptyprocess.cpp src/terminal/ptyprocess.h
    src/terminal/terminalitem.cpp src/terminal/terminalitem.h
    # Fonts, icons, images, profiles and color schemes, at qrc:/ (see the file).
    resources/resources.qrc
)

# resources.qrc is compiled into the program.
set_target_properties(carat PROPERTIES AUTORCC ON)

target_compile_definitions(carat PRIVATE APP_VERSION="${CARAT_VERSION}")
target_include_directories(carat PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/src
    ${CMAKE_CURRENT_SOURCE_DIR}/src/platform
    ${CMAKE_CURRENT_SOURCE_DIR}/src/fonts
    ${CMAKE_CURRENT_SOURCE_DIR}/src/terminal
)

target_link_libraries(carat PRIVATE
    Qt6::Core Qt6::Gui Qt6::Widgets Qt6::Network Qt6::DBus
    Qt6::Qml Qt6::Quick Qt6::QuickControls2
)

# Single instance: KDSingleApplication (a submodule), its two sources built into carat.
set(KDSA_DIR ${CMAKE_SOURCE_DIR}/KDSingleApplication/src)
target_sources(carat PRIVATE
    ${KDSA_DIR}/kdsingleapplication.cpp
    ${KDSA_DIR}/kdsingleapplication.h
    ${KDSA_DIR}/kdsingleapplication_lib.h
    ${KDSA_DIR}/kdsingleapplication_localsocket.cpp
    ${KDSA_DIR}/kdsingleapplication_localsocket_p.h
)
target_include_directories(carat PRIVATE ${KDSA_DIR})
target_compile_definitions(carat PRIVATE KDSINGLEAPPLICATION_STATIC_BUILD)

# The terminal engine: libghostty-vt, linked statically. docker/Dockerfile builds it into
# /opt/ghostty-vt; elsewhere pass its install prefix: -DGHOSTTY_VT_DIR=/path (or the variable
# of the same name in the environment).
set(GHOSTTY_VT_DIR "$ENV{GHOSTTY_VT_DIR}" CACHE PATH "Install prefix of libghostty-vt")
if(NOT GHOSTTY_VT_DIR)
    set(GHOSTTY_VT_DIR /opt/ghostty-vt CACHE PATH "Install prefix of libghostty-vt" FORCE)
endif()
target_include_directories(carat PRIVATE ${GHOSTTY_VT_DIR}/include)
target_compile_definitions(carat PRIVATE GHOSTTY_STATIC)
target_link_libraries(carat PRIVATE ${GHOSTTY_VT_DIR}/lib/libghostty-vt.a)
# Its version, for the About window: from its pkg-config file.
set(GHOSTTY_VT_VERSION "")
file(GLOB GHOSTTY_VT_PC ${GHOSTTY_VT_DIR}/lib/pkgconfig/*.pc)
if(GHOSTTY_VT_PC)
    list(GET GHOSTTY_VT_PC 0 GHOSTTY_VT_PC)
    file(STRINGS ${GHOSTTY_VT_PC} GHOSTTY_VT_VERSION REGEX "^Version:")
    string(REGEX REPLACE "^Version: *" "" GHOSTTY_VT_VERSION "${GHOSTTY_VT_VERSION}")
endif()
target_compile_definitions(carat PRIVATE GHOSTTY_VT_VERSION="${GHOSTTY_VT_VERSION}")

if(UNIX AND NOT APPLE)
    # forkpty() comes from libutil; the global hotkey talks to X11 through xcb.
    target_link_libraries(carat PRIVATE util xcb)
endif()

if(APPLE)
    # The global hotkey, the behavior of the window and the notifications.
    target_sources(carat PRIVATE
        src/platform/machotkey.mm src/platform/machotkey.h
        src/platform/macwindow.mm src/platform/macwindow.h
        src/platform/macnotifications.mm src/platform/macnotifications.h
    )
    target_link_libraries(carat PRIVATE "-framework AppKit" "-framework Carbon" "-framework UserNotifications")
endif()

# QML: the module "Carat", all the files under qml/ (at qrc:/qt/qml/Carat/<their path under qml/>).
# Files in a folder of qml/ see the types of the others through "import Carat".
file(GLOB_RECURSE CARAT_QML_FILES CONFIGURE_DEPENDS
    RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} qml/*.qml qml/*.js)
foreach(file IN LISTS CARAT_QML_FILES)
    file(RELATIVE_PATH alias ${CMAKE_CURRENT_SOURCE_DIR}/qml ${CMAKE_CURRENT_SOURCE_DIR}/${file})
    set_source_files_properties(${file} PROPERTIES QT_RESOURCE_ALIAS ${alias})
endforeach()
set_source_files_properties(qml/settings/components/SettingsMetrics.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)

qt_add_qml_module(carat
    URI Carat
    VERSION 1.0
    QML_FILES ${CARAT_QML_FILES}
)

# Shaders, compiled by Qt Shader Baker into qrc:/shaders/<file>.qsb.
set(CARAT_SHADER_TARGETS GLSL "100es,120,150" HLSL 50 MSL 12)
qt_add_shaders(carat "carat_shaders"
    PREFIX "/"
    ${CARAT_SHADER_TARGETS}
    FILES
        shaders/burn_in.frag shaders/burn_in.vert
        shaders/terminal_frame.frag shaders/terminal_frame.vert
        shaders/terminal_dynamic.vert shaders/terminal_static.vert
)
# The two big fragment shaders come in variants, one per combination of the effects that are on
# (see ShaderTerminal.qml): what is off costs nothing.
foreach(raster 0 1 2 3 4)
    foreach(burn 0 1)
        foreach(frame 0 1)
            foreach(chroma 0 1)
                set(name terminal_dynamic_raster${raster}_burn${burn}_frame${frame}_chroma${chroma})
                qt_add_shaders(carat "shader_${name}"
                    PREFIX "/"
                    ${CARAT_SHADER_TARGETS}
                    DEFINES CRT_RASTER_MODE=${raster} CRT_BURN_IN=${burn} CRT_DISPLAY_FRAME=${frame} CRT_CHROMA=${chroma}
                    FILES shaders/terminal_dynamic.frag
                    OUTPUTS shaders/${name}.frag.qsb
                )
            endforeach()
        endforeach()
    endforeach()
endforeach()
foreach(rgb 0 1)
    foreach(bloom 0 1)
        foreach(curve 0 1)
            foreach(shine 0 1)
                set(name terminal_static_rgb${rgb}_bloom${bloom}_curve${curve}_shine${shine})
                qt_add_shaders(carat "shader_${name}"
                    PREFIX "/"
                    ${CARAT_SHADER_TARGETS}
                    DEFINES CRT_RGB_SHIFT=${rgb} CRT_BLOOM=${bloom} CRT_CURVATURE=${curve} CRT_FRAME_SHININESS=${shine}
                    FILES shaders/terminal_static.frag
                    OUTPUTS shaders/${name}.frag.qsb
                )
            endforeach()
        endforeach()
    endforeach()
endforeach()

# CREDITS: resources/credits.json lists every part of carat made by others, with the files of
# their licenses. These are built in (the Credits window shows them) and installed next to the
# program. A file it names that does not exist stops the build.
set(CREDITS_JSON ${CMAKE_CURRENT_SOURCE_DIR}/resources/credits.json)
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS ${CREDITS_JSON})
file(READ ${CREDITS_JSON} CREDITS)
set(CREDITS_FILES)
string(JSON section_count LENGTH "${CREDITS}" sections)
math(EXPR last_section "${section_count} - 1")
foreach(s RANGE ${last_section})
    string(JSON item_count LENGTH "${CREDITS}" sections ${s} items)
    math(EXPR last_item "${item_count} - 1")
    foreach(i RANGE ${last_item})
        string(JSON file_count LENGTH "${CREDITS}" sections ${s} items ${i} files)
        math(EXPR last_file "${file_count} - 1")
        foreach(f RANGE ${last_file})
            string(JSON path GET "${CREDITS}" sections ${s} items ${i} files ${f})
            list(APPEND CREDITS_FILES "${path}")
        endforeach()
    endforeach()
endforeach()
list(REMOVE_DUPLICATES CREDITS_FILES)

set_source_files_properties(resources/credits.json PROPERTIES QT_RESOURCE_ALIAS credits.json)
set(CREDITS_RESOURCES resources/credits.json)
foreach(path IN LISTS CREDITS_FILES)
    # Paths are those in the resources: "LICENSE" is carat's own, at the root of the repository.
    if(path STREQUAL "LICENSE")
        set(source ${CMAKE_SOURCE_DIR}/LICENSE)
    else()
        set(source ${CMAKE_CURRENT_SOURCE_DIR}/resources/${path})
    endif()
    if(NOT EXISTS "${source}")
        message(FATAL_ERROR "resources/credits.json names \"${path}\", but there is no such file")
    endif()
    set_source_files_properties("${source}" PROPERTIES QT_RESOURCE_ALIAS "${path}" QT_EXCLUDE_FROM_TRANSLATION ON)
    list(APPEND CREDITS_RESOURCES "${source}")
    get_filename_component(folder "${path}" DIRECTORY)
    if(UNIX AND NOT APPLE)
        install(FILES "${source}" DESTINATION ${CMAKE_INSTALL_DATADIR}/doc/carat/${folder})
    elseif(APPLE)
        target_sources(carat PRIVATE "${source}")
        set_source_files_properties("${source}" PROPERTIES MACOSX_PACKAGE_LOCATION Resources/doc/${folder})
    endif()
endforeach()
qt_add_resources(carat "credits" PREFIX "/" FILES ${CREDITS_RESOURCES})
# Atari Classic may only be given away with its Read Me: the PDF itself goes along too.
set(ATARI_README "${CMAKE_CURRENT_SOURCE_DIR}/resources/fonts/atari-400-800/Read Me.pdf")
set_source_files_properties("${ATARI_README}" PROPERTIES QT_EXCLUDE_FROM_TRANSLATION ON)
if(UNIX AND NOT APPLE)
    install(FILES "${ATARI_README}" DESTINATION ${CMAKE_INSTALL_DATADIR}/doc/carat/fonts/atari-400-800)
elseif(APPLE)
    target_sources(carat PRIVATE "${ATARI_README}")
    set_source_files_properties("${ATARI_README}" PROPERTIES MACOSX_PACKAGE_LOCATION Resources/doc/fonts/atari-400-800)
endif()

# macOS: carat.app with its icon.
set_target_properties(carat PROPERTIES
    MACOSX_BUNDLE TRUE
    MACOSX_BUNDLE_INFO_PLIST ${CMAKE_CURRENT_SOURCE_DIR}/resources/Info.plist.in
    MACOSX_BUNDLE_BUNDLE_NAME carat
    MACOSX_BUNDLE_GUI_IDENTIFIER io.github.justexpla.carat
    MACOSX_BUNDLE_BUNDLE_VERSION ${CARAT_VERSION}
    MACOSX_BUNDLE_SHORT_VERSION_STRING ${CARAT_VERSION}
    MACOSX_BUNDLE_ICON_FILE carat.icns
)
if(APPLE)
    target_sources(carat PRIVATE resources/icons/carat.icns)
    set_source_files_properties(resources/icons/carat.icns PROPERTIES MACOSX_PACKAGE_LOCATION Resources)
endif()

# INSTALL (Linux: the AppImage is made from it)
install(TARGETS carat
    BUNDLE DESTINATION .
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)
if(UNIX AND NOT APPLE)
    install(FILES ${CMAKE_SOURCE_DIR}/carat.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
    foreach(size 32 64 128 256)
        install(FILES resources/icons/${size}x${size}/carat.png
            DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/${size}x${size}/apps)
    endforeach()
endif()

# Translations: app/i18n/carat_<language>.ts, built in at qrc:/i18n (see Translator). The target
# update_translations collects new and changed texts of the sources into them; carat_en.ts only
# holds the English plural forms ("1 tab", "2 tabs"). Last, once every source is added.
qt_add_translations(TARGETS carat
    TS_FILE_DIR i18n
    TS_FILE_BASE carat
    RESOURCE_PREFIX /i18n
    # Texts removed from the sources leave the files too.
    LUPDATE_OPTIONS -no-obsolete
    IMMEDIATE_CALL
)
