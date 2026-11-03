// SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
// SPDX-License-Identifier: GPL-3.0-or-later

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// A transparent overlay the size of its parent, holding one small panel: zoom
// controls plus a pin. The panel slides in from the top (or bottom) edge while
// the pointer moves over the window, and out again after a few still seconds or
// when the pointer leaves. Pinned, it stays, and a grip appears to drag it along
// the edge or across to the other one.
//
// The overlay takes no pointer input, so the content underneath keeps working.
// Give it anchors.fill: parent and declare it after the content it sits over.
//
// Hover is the trap. Once any item or HoverHandler under the pointer is hovered,
// Qt stops offering the event to siblings beneath it and only walks up to
// ancestors. A HoverHandler on this overlay would therefore starve the content it
// covers of hover - silently, since nothing errors - which is why the window-wide
// handler below is parented to the overlay's parent instead.
Item {
    id: toolbar

    // Inputs; the toolbar never writes zoom, it asks via zoomRequested.
    property int zoom: 0
    property int minZoom: -6
    property int maxZoom: 12
    property int baseFontSize: 11

    // State worth persisting. position is the panel's place along its edge as a
    // fraction of the free width, so it survives a resize.
    property bool pinned: false
    property bool atBottom: false
    property real position: 0.5

    property int idleInterval: 3000

    // A touch tap reveals the toolbar only where there is nothing to tap on.
    // Takes a scene point; the default says everywhere is empty.
    property var isEmptyAt: scenePoint => true

    signal zoomRequested(int zoom)

    property bool revealed: false
    readonly property bool shown: pinned || revealed

    readonly property real hiddenY: atBottom ? height : -panel.height
    readonly property real restingY: !shown ? hiddenY
                                            : (atBottom ? height - panel.height : 0)
    readonly property real restingX: position * Math.max(0, width - panel.width)

    // True from the grip's press until its release; the panel's x and y are then
    // written by hand instead of following the resting position.
    property bool dragging: false

    property point lastPointerPos

    z: 1

    function reveal() {
        revealed = true
        idleTimer.restart()
    }

    // Qt sends a synthetic hover at the last pointer position once per frame
    // whenever any item is dirty, and the panel's own slide dirties items - so
    // a hover handler's pointChanged fires for a pointer that is not moving, and
    // counting it as motion makes a hidden panel pop straight back up. Only a
    // changed scene position is motion.
    function pointerMoved(scenePos) {
        if (scenePos.x === lastPointerPos.x && scenePos.y === lastPointerPos.y)
            return
        lastPointerPos = scenePos
        reveal()
    }

    function slideTo() {
        slide.stop()
        slide.to = restingY
        slide.start()
    }

    onRestingYChanged: {
        if (!dragging)
            slideTo()
    }

    // x and y are plain assignments rather than bindings: a drag writes them by
    // hand, and a Binding that switches off restores whatever it displaced.
    onRestingXChanged: {
        if (!dragging)
            panel.x = restingX
    }
    onZoomChanged: reveal()

    // Unpinning must not make the panel vanish on the spot.
    onPinnedChanged: {
        if (!pinned)
            reveal()
    }

    Component.onCompleted: {
        panel.x = restingX
        panel.y = restingY
    }

    // The whole-window hover. Attached to the parent rather than to the overlay,
    // as explained at the top: ancestors still get the event when a descendant,
    // the panel or the content below, is the one hovered.
    HoverHandler {
        id: windowHover

        parent: toolbar.parent

        // HoverHandler reads a finger's release as the pointer leaving, which
        // would put the panel away the instant a tap had revealed it.
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad

        onPointChanged: toolbar.pointerMoved(point.scenePosition)
        onHoveredChanged: {
            if (!hovered) {
                idleTimer.stop()
                toolbar.revealed = false
            }
        }
    }

    // There is no hover on a touchscreen, so a tap on empty space is how touch
    // reaches the panel.
    TapHandler {
        acceptedDevices: PointerDevice.TouchScreen

        // The default is the mouse-sized startDragDistance, which a fingertip
        // routinely exceeds between touching down and lifting off, and the tap
        // is then dropped as a drag. Panning still starts at the Flickable's own
        // threshold; this only decides whether the lift-off still counts as a tap.
        dragThreshold: 30

        onTapped: eventPoint => {
            if (toolbar.isEmptyAt(eventPoint.scenePosition))
                toolbar.reveal()
        }
    }

    // Counted from the last real pointer motion, so the panel stays while it is
    // being used - and while the pointer rests on it.
    Timer {
        id: idleTimer

        interval: toolbar.idleInterval
        onTriggered: {
            if (!panelHover.hovered)
                toolbar.revealed = false
        }
    }

    NumberAnimation {
        id: slide

        target: panel
        property: "y"
        duration: 200
        easing.type: Easing.OutCubic
    }

    Pane {
        id: panel

        objectName: "panel"

        // The percentage follows the clamp on the font size, so it never claims
        // more shrinkage than is displayed.
        readonly property int percent: Math.round(
            100 * Math.max(6, toolbar.baseFontSize + toolbar.zoom) / toolbar.baseFontSize)
        readonly property bool zoomed: toolbar.zoom !== 0

        visible: y > -height && y < toolbar.height
        padding: 4
        opacity: zoomed ? 1.0 : 0.75

        background: Rectangle {
            color: panel.palette.window
            border.color: panel.palette.mid
            topLeftRadius: toolbar.atBottom ? 8 : 0
            topRightRadius: toolbar.atBottom ? 8 : 0
            bottomLeftRadius: toolbar.atBottom ? 0 : 8
            bottomRightRadius: toolbar.atBottom ? 0 : 8
        }

        // Mouse and touchpad only: a finger pressing the panel is not "hover", and
        // the grip is for a pointer to find.
        HoverHandler {
            id: panelHover

            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        }

        RowLayout {
            spacing: 2

            // Drag handle. A mouse finds it by hovering the panel, pinned or not.
            // Touch has no hover, so for touch it is only there once pinned - a
            // transient panel that retracts in seconds is no place to start a drag.
            // It is always laid out, so the panel does not change width on pinning.
            // Six dots, the usual drag-handle mark.
            Item {
                id: grip

                objectName: "grip"
                implicitWidth: 12
                implicitHeight: 18
                opacity: toolbar.pinned || toolbar.dragging || panelHover.hovered ? 1.0 : 0.0
                Layout.alignment: Qt.AlignVCenter

                Behavior on opacity {
                    NumberAnimation { duration: 120 }
                }

                Grid {
                    anchors.centerIn: parent
                    columns: 2
                    spacing: 3

                    Repeater {
                        model: 6

                        Rectangle {
                            width: 3
                            height: 3
                            radius: 1.5
                            color: panel.palette.windowText
                        }
                    }
                }

                HoverHandler {
                    cursorShape: toolbar.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                }

                DragHandler {
                    id: drag

                    // Stays enabled for the length of a drag, which can outrun the panel.
                    // Stays enabled for the length of a drag, which can outrun the panel.
                    enabled: toolbar.pinned || toolbar.dragging || panelHover.hovered

                    // Moved by hand below, so the panel can also decide which edge
                    // it ends up on.
                    target: null

                    property real startX
                    property real startY

                    onActiveChanged: {
                        if (active) {
                            slide.stop()
                            startX = panel.x
                            startY = panel.y
                            toolbar.dragging = true
                        } else {
                            toolbar.dragging = false
                            panel.x = toolbar.restingX
                            toolbar.slideTo()
                        }
                    }

                    onActiveTranslationChanged: {
                        if (!active)
                            return

                        const freeX = Math.max(0, toolbar.width - panel.width)
                        const freeY = Math.max(0, toolbar.height - panel.height)
                        panel.x = Math.max(0, Math.min(startX + activeTranslation.x, freeX))
                        panel.y = Math.max(0, Math.min(startY + activeTranslation.y, freeY))

                        // Commit as it goes, so the release only has to settle.
                        toolbar.position = freeX > 0 ? panel.x / freeX : 0.5
                        toolbar.atBottom = panel.y + panel.height / 2 > toolbar.height / 2
                    }
                }
            }

            // NoFocus on every button, so clicking them leaves the text selection
            // and keyboard focus alone.
            ToolButton {
                objectName: "zoomOut"
                text: "−"
                focusPolicy: Qt.NoFocus
                enabled: toolbar.zoom > toolbar.minZoom
                onClicked: toolbar.zoomRequested(toolbar.zoom - 1)
            }

            Label {
                id: percentLabel

                objectName: "percent"
                text: panel.percent + "%"
                horizontalAlignment: Text.AlignHCenter
                Layout.minimumWidth: metrics.advanceWidth
                font.bold: panel.zoomed
                color: panel.zoomed ? panel.palette.windowText : panel.palette.placeholderText

                TextMetrics { id: metrics; text: "000%"; font: percentLabel.font }
            }

            ToolButton {
                objectName: "zoomIn"
                text: "+"
                focusPolicy: Qt.NoFocus
                enabled: toolbar.zoom < toolbar.maxZoom
                onClicked: toolbar.zoomRequested(toolbar.zoom + 1)
            }

            ToolButton {
                objectName: "reset"
                text: qsTr("Reset")
                focusPolicy: Qt.NoFocus
                enabled: panel.zoomed
                onClicked: toolbar.zoomRequested(0)
            }

            // Not checkable: a checkable button breaks its own checked binding on
            // the first click, and pinned is also set from persisted settings.
            // Upright pin while pinned, tilted while not.
            ToolButton {
                objectName: "pin"
                display: AbstractButton.IconOnly
                icon.source: toolbar.pinned ? "icons/pin.svg" : "icons/pin-tilted.svg"
                icon.color: panel.palette.buttonText
                icon.width: 18
                icon.height: 18
                focusPolicy: Qt.NoFocus
                down: pressed || toolbar.pinned
                onClicked: toolbar.pinned = !toolbar.pinned

                Accessible.name: qsTr("Pin")
            }
        }
    }
}
