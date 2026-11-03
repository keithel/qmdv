# SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later

find_package(Qt6 6.9 REQUIRED COMPONENTS Test)

# The C++ types are registered through qt_add_qml_module() on the qmdv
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

# FloatingToolbar.qml is plain QML with no C++ types behind it, so the test
# imports it straight from the source tree instead of through the Qmdv module.
find_package(Qt6 6.9 REQUIRED COMPONENTS QuickTest QuickControls2)

qt_add_executable(tst_floatingtoolbar tst_floatingtoolbar.cpp)

target_compile_definitions(tst_floatingtoolbar PRIVATE
    QUICK_TEST_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}")

target_link_libraries(tst_floatingtoolbar PRIVATE
    Qt6::Qml
    Qt6::Quick
    Qt6::QuickControls2
    Qt6::QuickTest)

add_test(NAME tst_floatingtoolbar COMMAND tst_floatingtoolbar -platform offscreen)
