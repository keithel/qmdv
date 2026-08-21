# SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later

cmake_minimum_required(VERSION 3.21)

project(qmdv
    VERSION 0.2.0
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

qt_add_executable(qmdv
    src/main.cpp)

qt_add_qml_module(qmdv
    URI Qmdv
    VERSION 1.0
    QML_FILES
        qml/Main.qml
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
endif()

include(CTest)

if(BUILD_TESTING)
    add_subdirectory(tests)
endif()
