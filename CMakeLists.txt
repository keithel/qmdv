# SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later

cmake_minimum_required(VERSION 3.21)

project(mdview
    VERSION 0.2.0
    DESCRIPTION "Read-only Markdown viewer (QML)"
    LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

# 6.9 for the styles' default text editing context menu, which the touch
# long-press reuses instead of building a menu of its own.
find_package(Qt6 6.9 REQUIRED COMPONENTS Gui Qml Quick QuickControls2)
qt_standard_project_setup(REQUIRES 6.9)

qt_add_executable(mdview
    src/main.cpp)

qt_add_qml_module(mdview
    URI MdView
    VERSION 1.0
    QML_FILES
        qml/Main.qml
    SOURCES
        src/codeblockstyler.h
        src/codeblockstyler.cpp
        src/contextmenutrigger.h
        src/contextmenutrigger.cpp
        src/documentattachment.h
        src/documentattachment.cpp
        src/documentquery.h
        src/documentquery.cpp
        src/markdowndocument.h
        src/markdowndocument.cpp)

set_target_properties(mdview PROPERTIES
    WIN32_EXECUTABLE ON      # no console window when launched from Explorer
    MACOSX_BUNDLE ON)

# The generated mdview_qmltyperegistrations.cpp includes the QML_ELEMENT headers
# by bare name, so src/ has to be on the include path.
target_include_directories(mdview PRIVATE src)

target_link_libraries(mdview PRIVATE
    Qt6::Gui
    Qt6::Quick
    Qt6::QuickControls2)

install(TARGETS mdview
    BUNDLE  DESTINATION .
    RUNTIME DESTINATION bin)

include(CTest)

if(BUILD_TESTING)
    add_subdirectory(tests)
endif()
