# SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later

find_package(Qt6 6.9 REQUIRED COMPONENTS Test)

# The C++ types are registered through qt_add_qml_module() on the mdview
# executable, so there is no library to link against. Two files compiled twice is
# cheaper than a backing library plus its static QML plugin plumbing - revisit
# that if a second test target shows up.
qt_add_executable(tst_documentquery
    tst_documentquery.cpp
    ../src/documentattachment.cpp
    ../src/documentquery.cpp)

target_include_directories(tst_documentquery PRIVATE ../src)

target_link_libraries(tst_documentquery PRIVATE
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
    Qt6::Test)

add_test(NAME tst_documentquery COMMAND tst_documentquery -platform offscreen)
