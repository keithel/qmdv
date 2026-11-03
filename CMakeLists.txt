# SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later

cmake_minimum_required(VERSION 3.21)

project(qmdv
    VERSION 0.3.0
    DESCRIPTION "Read-only Markdown viewer (QML)"
    LANGUAGES CXX)

# The desktop entry ID, and so also the icon name, the Wayland app_id and the
# bus name a future DBusActivatable entry would have to claim. One definition,
# because the desktop file, the icon file and setDesktopFileName() must agree
# exactly or the window silently fails to match its launcher entry.
set(QMDV_DESKTOP_ID "com.kyzivat.qmdv")

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

# 6.9 for the styles' default text editing context menu, which the touch
# long-press reuses instead of building a menu of its own.
find_package(Qt6 6.9 REQUIRED COMPONENTS Gui Qml Quick QuickControls2)
qt_standard_project_setup(REQUIRES 6.9)

# Qt gives installed binaries a relocatable RUNPATH of $ORIGIN:$ORIGIN/../lib,
# which only resolves if Qt itself is deployed alongside them. Against a Qt from
# the online installer it is not, so the installed qmdv silently binds to the
# distro's older libQt6Core and cannot find libQt6QuickControls2 at all - it
# fails at launch, which from a file manager means nothing visible happens.
#
# Adding the link-time directories fixes that. CMake omits any that are already
# in the implicit linker search path, so a distro build against a system Qt gets
# nothing extra; packagers wanting none of it can set CMAKE_SKIP_INSTALL_RPATH.
# Must be set before the target is created, since it seeds a target property.
#
# The path recorded is the exact kit, so switching kits needs a reconfigure and
# reinstall, the same as the build tree does.
if(NOT DEFINED CMAKE_INSTALL_RPATH_USE_LINK_PATH)
    set(CMAKE_INSTALL_RPATH_USE_LINK_PATH TRUE)
endif()

qt_add_executable(qmdv
    src/main.cpp)

qt_add_qml_module(qmdv
    URI Qmdv
    VERSION 1.0
    QML_FILES
        qml/FloatingToolbar.qml
        qml/Main.qml
    RESOURCES
        qml/icons/pin.svg
        qml/icons/pin-tilted.svg
    SOURCES
        src/codeblockstyler.h
        src/codeblockstyler.cpp
        src/documentattachment.h
        src/documentattachment.cpp
        src/documentquery.h
        src/documentquery.cpp
        src/markdowndocument.h
        src/markdowndocument.cpp)

set_target_properties(qmdv PROPERTIES
    WIN32_EXECUTABLE ON      # no console window when launched from Explorer
    MACOSX_BUNDLE ON)

# The generated qmdv_qmltyperegistrations.cpp includes the QML_ELEMENT headers
# by bare name, so src/ has to be on the include path.
target_include_directories(qmdv PRIVATE src)

target_compile_definitions(qmdv PRIVATE
    QMDV_DESKTOP_ID="${QMDV_DESKTOP_ID}")

target_link_libraries(qmdv PRIVATE
    Qt6::Gui
    Qt6::Quick
    Qt6::QuickControls2)

include(GNUInstallDirs)

install(TARGETS qmdv
    BUNDLE  DESTINATION .
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})

# Desktop registration, so a .md file opens here from the file manager. Nothing
# to do for the MIME type itself: shared-mime-info already defines
# text/markdown and maps .md to it.
if(UNIX AND NOT APPLE)
    # The desktop entry is configured rather than copied so Exec carries the
    # absolute install path; a bare "qmdv" would only resolve for prefixes that
    # happen to be on PATH.
    configure_file(share/applications/${QMDV_DESKTOP_ID}.desktop.in
        ${CMAKE_CURRENT_BINARY_DIR}/${QMDV_DESKTOP_ID}.desktop
        @ONLY)

    install(FILES ${CMAKE_CURRENT_BINARY_DIR}/${QMDV_DESKTOP_ID}.desktop
        DESTINATION ${CMAKE_INSTALL_DATAROOTDIR}/applications)

    install(FILES share/icons/hicolor/scalable/apps/${QMDV_DESKTOP_ID}.svg
        DESTINATION ${CMAKE_INSTALL_DATAROOTDIR}/icons/hicolor/scalable/apps)

    # Rebuild the mimeinfo cache for the directory the entry landed in. The entry
    # is installed either way, but text/markdown does not resolve to it until
    # something refreshes that cache.
    #
    # Note which expansion happens when: DATAROOTDIR is substituted now, while
    # \${CMAKE_INSTALL_PREFIX} is escaped so it survives into the install script
    # and honours a `cmake --install --prefix` override.
    install(CODE "set(applications_dir \"\${CMAKE_INSTALL_PREFIX}/${CMAKE_INSTALL_DATAROOTDIR}/applications\")")
    install(CODE [[
        if(NOT "$ENV{DESTDIR}" STREQUAL "")
            # A staged install is a package being built, not one being used. The
            # cache would land inside the staging tree and ship as a file the
            # package manager generates from its own triggers, so it is the
            # packager's to run.
            message(STATUS "DESTDIR is set, leaving the desktop database to the packager")
        else()
            find_program(UPDATE_DESKTOP_DATABASE update-desktop-database)

            if(UPDATE_DESKTOP_DATABASE)
                message(STATUS "Rebuilding the desktop database in: ${applications_dir}")
                execute_process(COMMAND "${UPDATE_DESKTOP_DATABASE}" "${applications_dir}"
                    RESULT_VARIABLE result)

                if(NOT result EQUAL 0)
                    message(WARNING "update-desktop-database failed for ${applications_dir}")
                endif()
            else()
                message(STATUS
                    "update-desktop-database not found; the entry will not be "
                    "picked up until it is run over ${applications_dir}")
            endif()
        endif()
    ]])
endif()

# Two ways to uninstall, from one template in cmake/uninstall.cmake.in. CMake
# generates no uninstall target of its own, because the install location is only
# known at install time.
#
# The build-tree copy reads install_manifest.txt and is run by the `uninstall`
# target; the installed copy has its file list baked in and needs no build tree.
# The target is guarded on its name, the convention for staying safe if qmdv is
# ever added as a subproject.
set(QMDV_UNINSTALL_FILES "")
set(QMDV_MANIFEST "${CMAKE_CURRENT_BINARY_DIR}/install_manifest.txt")

configure_file(cmake/write_uninstaller.cmake.in
    ${CMAKE_CURRENT_BINARY_DIR}/write_uninstaller.cmake
    @ONLY)

# Keep this the last install rule: the script reads CMAKE_INSTALL_MANIFEST_FILES,
# which is only complete once every rule above has run.
install(SCRIPT ${CMAKE_CURRENT_BINARY_DIR}/write_uninstaller.cmake)

if(NOT TARGET uninstall)
    configure_file(cmake/uninstall.cmake.in
        ${CMAKE_CURRENT_BINARY_DIR}/uninstall.cmake
        @ONLY)

    add_custom_target(uninstall
        COMMAND ${CMAKE_COMMAND} -P ${CMAKE_CURRENT_BINARY_DIR}/uninstall.cmake
        COMMENT "Removing the files recorded in install_manifest.txt")
endif()

include(CTest)

if(BUILD_TESTING)
    add_subdirectory(tests)
endif()
