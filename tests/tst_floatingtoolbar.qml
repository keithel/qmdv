// SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtTest
import "../qml"

Item {
    id: root

    width: 600
    height: 400

    property int zoom: 0

    // Stands in for the text under the real overlay: its own HoverHandler must
    // keep working with the overlay on top.
    Item {
        anchors.fill: parent

        HoverHandler { id: underHover }
    }

    FloatingToolbar {
        id: bar

        anchors.fill: parent
        zoom: root.zoom
        idleInterval: 700

        // The right half of the window counts as empty, the left as text.
        isEmptyAt: p => p.x > 300

        onZoomRequested: value => root.zoom = value
    }

    SignalSpy { id: zoomSpy; target: bar; signalName: "zoomRequested" }

    TestCase {
        id: test

        name: "FloatingToolbar"
        when: windowShown

        readonly property var panel: findChild(bar, "panel")
        readonly property var grip: findChild(bar, "grip")
        readonly property var pin: findChild(bar, "pin")

        // Well away from the panel, in either top or bottom position.
        readonly property point middle: Qt.point(300, 200)
        readonly property point outside: Qt.point(-20, -20)

        function init() {
            // Park the pointer outside, then reset everything.
            mouseMove(root, outside.x, outside.y)
            bar.pinned = false
            bar.atBottom = false
            bar.position = 0.5
            root.zoom = 0
            bar.revealed = false
            tryVerify(() => !panel.visible)
            zoomSpy.clear()
        }

        // The centre of an item, in root coordinates.
        function centre(item) {
            return item.mapToItem(root, item.width / 2, item.height / 2)
        }

        function wiggle(x, y) {
            mouseMove(root, x, y)
            mouseMove(root, x + 3, y + 3)
        }

        function click(name) {
            const button = findChild(bar, name)
            const c = centre(button)
            mouseClick(root, c.x, c.y)
        }

        function test_hiddenAtStart() {
            verify(!bar.shown)
            verify(!panel.visible)
        }

        function test_motionRevealsAndIdleHides() {
            wiggle(middle.x, middle.y)
            tryVerify(() => bar.shown)
            tryVerify(() => panel.visible)
            tryCompare(panel, "y", 0)

            // Pointer still, away from the panel: it goes after the idle time.
            tryVerify(() => !bar.shown, 3000)
            tryVerify(() => !panel.visible, 3000)
        }

        function test_stillPointerDoesNotReopen() {
            wiggle(middle.x, middle.y)
            tryVerify(() => bar.shown)
            tryVerify(() => !bar.shown, 3000)
            tryVerify(() => !panel.visible, 3000)

            // The slide-out dirties items, which makes Qt re-send the hover at an
            // unchanged position. That must not read as motion.
            wait(1500)
            verify(!bar.shown)
            verify(!panel.visible)
        }

        function test_restingOnPanelKeepsIt() {
            wiggle(middle.x, middle.y)
            tryVerify(() => bar.shown)
            tryVerify(() => panel.y === 0)

            const c = centre(panel)
            mouseMove(root, c.x, c.y)
            // Still on the panel after several idle periods, with no slide-away
            // and re-reveal loop either.
            wait(2200)
            verify(bar.shown)
            compare(panel.y, 0)

            // Off the panel and still: it goes.
            mouseMove(root, middle.x, middle.y)
            tryVerify(() => !bar.shown, 3000)
        }

        function test_overPanelEdgeDoesNotLoop() {
            wiggle(middle.x, middle.y)
            tryVerify(() => panel.y === 0)

            // Cross the panel's bottom edge back and forth. The panel must stay
            // put instead of closing from under the pointer.
            const bottom = panel.mapToItem(root, panel.width / 2, panel.height).y
            for (let i = 0; i < 6; ++i) {
                mouseMove(root, panel.x + panel.width / 2, bottom - 2)
                mouseMove(root, panel.x + panel.width / 2, bottom + 2)
            }
            wait(100)
            verify(bar.shown)
            compare(panel.y, 0)
        }

        function test_leavingWindowHides() {
            wiggle(middle.x, middle.y)
            tryVerify(() => bar.shown)
            mouseMove(root, outside.x, outside.y)
            tryVerify(() => !bar.shown, 1000)
        }

        function test_underlyingHoverSurvives() {
            mouseMove(root, middle.x, middle.y)
            tryVerify(() => underHover.hovered)

            // Over the panel itself the content is covered, as it should be.
            wiggle(middle.x, middle.y)
            tryVerify(() => panel.y === 0)
            mouseMove(root, middle.x + 50, middle.y + 50)
            verify(underHover.hovered)
        }

        function test_zoomButtons() {
            wiggle(middle.x, middle.y)
            tryVerify(() => panel.y === 0)

            compare(findChild(bar, "percent").text, "100%")
            verify(!findChild(bar, "reset").enabled)

            click("zoomIn")
            compare(root.zoom, 1)
            tryCompare(findChild(bar, "percent"), "text", "109%")
            verify(findChild(bar, "reset").enabled)

            click("zoomOut")
            click("zoomOut")
            compare(root.zoom, -1)

            click("zoomIn")
            click("zoomIn")
            click("reset")
            compare(root.zoom, 0)
        }

        function test_zoomChangeReveals() {
            verify(!bar.shown)
            root.zoom = 3
            verify(bar.shown)
            tryVerify(() => panel.visible)
        }

        function test_pinKeepsPanel() {
            wiggle(middle.x, middle.y)
            tryVerify(() => panel.y === 0)
            click("pin")
            verify(bar.pinned)

            mouseMove(root, outside.x, outside.y)
            wait(2000)
            verify(bar.shown)
            verify(panel.visible)

            // Unpinning does not make it vanish on the spot, but it does go.
            bar.pinned = false
            verify(bar.shown)
            tryVerify(() => !bar.shown, 3000)
        }

        function test_gripShownForMouseHoverEvenUnpinned() {
            wiggle(middle.x, middle.y)
            tryCompare(panel, "y", 0)
            // Pointer away from the panel: no grip when unpinned.
            tryCompare(grip, "opacity", 0)

            const c = centre(panel)
            mouseMove(root, c.x, c.y)
            tryCompare(grip, "opacity", 1)
            verify(!bar.pinned)
        }

        function test_gripStaysWhenPinned() {
            bar.pinned = true
            tryCompare(panel, "y", 0)
            mouseMove(root, middle.x, middle.y)
            // A touch user has no hover to summon it with, so pinned keeps it.
            tryCompare(grip, "opacity", 1)
        }

        function test_dragUnpinnedWithMouse() {
            wiggle(middle.x, middle.y)
            tryCompare(panel, "y", 0)
            const start = centre(grip)
            mouseMove(root, start.x, start.y)
            tryCompare(grip, "opacity", 1)

            const before = panel.x
            mousePress(root, start.x, start.y)
            mouseMove(root, start.x + 40, start.y)
            mouseMove(root, start.x + 160, start.y + 3)
            mouseMove(root, start.x + 200, start.y + 3)
            mouseRelease(root, start.x + 200, start.y + 3)

            verify(panel.x > before + 150)
            verify(!bar.pinned)
            // Still unpinned, so it retracts when left alone.
            mouseMove(root, middle.x, middle.y)
            tryVerify(() => !bar.shown, 3000)
        }

        function test_touchCannotDragUnpinned() {
            bar.revealed = true
            tryCompare(panel, "y", 0)
            const start = centre(grip)
            const before = panel.x

            const drag = touchEvent(root)
            drag.press(0, root, start.x, start.y)
            drag.commit()
            drag.move(0, root, start.x + 80, start.y)
            drag.commit()
            drag.move(0, root, start.x + 160, start.y)
            drag.commit()
            drag.release(0, root, start.x + 160, start.y)
            drag.commit()

            compare(panel.x, before)
        }

        function test_touchCanDragPinned() {
            bar.pinned = true
            tryCompare(panel, "y", 0)
            const start = centre(grip)
            const before = panel.x

            // Small steps, as a finger produces; one big jump is not a drag any
            // real touchscreen sends.
            const drag = touchEvent(root)
            drag.press(0, root, start.x, start.y)
            drag.commit()
            for (let dx = 6; dx <= 120; dx += 6) {
                drag.move(0, root, start.x + dx, start.y)
                drag.commit()
                // Never ahead of the finger, and never snapping elsewhere when
                // the drag begins.
                verify(panel.x >= before - 1 && panel.x <= before + dx + 1)
            }
            drag.release(0, root, start.x + 120, start.y)
            drag.commit()

            verify(panel.x > before + 80)
        }

        function test_dragAlongTop() {
            bar.pinned = true
            tryCompare(panel, "y", 0)
            const start = centre(grip)
            mouseMove(root, start.x, start.y)
            tryVerify(() => grip.opacity === 1)

            const before = panel.x
            mousePress(root, start.x, start.y)
            mouseMove(root, start.x + 40, start.y)
            mouseMove(root, start.x + 160, start.y + 3)
            mouseMove(root, start.x + 200, start.y + 3)
            mouseRelease(root, start.x + 200, start.y + 3)

            verify(panel.x > before + 150)
            verify(!bar.atBottom)
            tryCompare(panel, "y", 0)
            verify(bar.position > 0.5)
        }

        function test_dragToBottomAndBack() {
            bar.pinned = true
            tryCompare(panel, "y", 0)
            const start = centre(grip)
            mouseMove(root, start.x, start.y)
            tryVerify(() => grip.opacity === 1)

            mousePress(root, start.x, start.y)
            mouseMove(root, start.x, start.y + 100)
            mouseMove(root, start.x, start.y + 300)
            mouseMove(root, start.x, start.y + 360)
            mouseRelease(root, start.x, start.y + 360)

            verify(bar.atBottom)
            tryCompare(panel, "y", root.height - panel.height)

            // And back up.
            const low = centre(grip)
            mouseMove(root, low.x, low.y)
            mousePress(root, low.x, low.y)
            mouseMove(root, low.x, low.y - 100)
            mouseMove(root, low.x, low.y - 300)
            mouseMove(root, low.x, low.y - 360)
            mouseRelease(root, low.x, low.y - 360)

            verify(!bar.atBottom)
            tryCompare(panel, "y", 0)
        }

        function test_bottomSlidesFromBottomEdge() {
            bar.pinned = true
            bar.atBottom = true
            tryCompare(panel, "y", root.height - panel.height)

            bar.pinned = false
            bar.revealed = false
            // Gone off the bottom edge, not the top.
            tryVerify(() => !panel.visible, 3000)
            verify(panel.y >= root.height)
        }

        function test_touchTapOnEmptyReveals() {
            verify(!bar.shown)
            const tap = touchEvent(root)
            tap.press(0, root, 500, 200)
            tap.commit()
            tap.release(0, root, 500, 200)
            tap.commit()
            tryVerify(() => bar.shown)
            tryVerify(() => panel.visible)
        }

        function test_touchTapWithFingerJitterStillReveals() {
            verify(!bar.shown)
            // A fingertip drifts: this is well past the mouse-sized 10px default.
            const tap = touchEvent(root)
            tap.press(0, root, 500, 200)
            tap.commit()
            tap.move(0, root, 512, 209)
            tap.commit()
            tap.move(0, root, 517, 213)
            tap.commit()
            tap.release(0, root, 517, 213)
            tap.commit()
            tryVerify(() => bar.shown)
        }

        function test_touchSwipeIsNotATap() {
            verify(!bar.shown)
            const swipe = touchEvent(root)
            swipe.press(0, root, 500, 200)
            swipe.commit()
            swipe.move(0, root, 500, 240)
            swipe.commit()
            swipe.move(0, root, 500, 320)
            swipe.commit()
            swipe.release(0, root, 500, 320)
            swipe.commit()
            wait(150)
            verify(!bar.shown)
        }

        function test_touchTapOnTextDoesNotReveal() {
            verify(!bar.shown)
            const tap = touchEvent(root)
            tap.press(0, root, 100, 200)
            tap.commit()
            tap.release(0, root, 100, 200)
            tap.commit()
            wait(150)
            verify(!bar.shown)
        }
    }
}
