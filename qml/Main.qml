// SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
// SPDX-License-Identifier: GPL-3.0-or-later

import QtCore
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qmdv

ApplicationWindow {
    id: root

    // Set from C++ via QQmlApplicationEngine::setInitialProperties().
    property url source
    property bool watchFile: true

    property int zoom: 0
    property var backStack: []
    property real savedContentY: 0
    property bool zoomPanelWanted: false

    readonly property int maxTextWidth: 900
    readonly property int baseFontSize: 11
    readonly property int minZoom: -6
    readonly property int maxZoom: 12

    width: 1000
    height: 800
    visible: true
    title: doc.title ? doc.title + " - qmdv" : "qmdv"

    Settings {
        property alias x: root.x
        property alias y: root.y
        property alias width: root.width
        property alias height: root.height
        property alias zoom: root.zoom
    }

    MarkdownDocument {
        id: doc

        source: root.source
        watching: root.watchFile
    }

    // Restore the scroll offset across a reload, but not across navigation -
    // a new document should start at the top.
    Connections {
        target: doc

        function onAboutToReload() {
            root.savedContentY = flick.contentY
        }

        function onReloaded() {
            Qt.callLater(() => {
                flick.contentY = Math.max(0, Math.min(root.savedContentY,
                                                      flick.contentHeight - flick.height))
            })
        }
    }

    Flickable {
        id: flick

        anchors.fill: parent
        contentWidth: width
        contentHeight: view.height
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        onMovementStarted: view.deselect()

        // Reveals the zoom panel on any pointer motion over the viewer.
        HoverHandler {
            id: windowHover

            onPointChanged: root.pointerMoved(point.scenePosition)
            onHoveredChanged: root.pointerPresenceChanged()
        }

        TextArea {
            id: view

            // Cap the measure and centre it. Full-width Markdown on a wide
            // display is unreadable.
            width: Math.min(flick.width, root.maxTextWidth)
            x: Math.max(0, (flick.width - width) / 2)
            padding: 24

            readOnly: true
            wrapMode: TextArea.WordWrap

            // Scrolling is the primary gesture, so a drag only selects when it
            // starts on the glyphs themselves - not on the padding, the ragged
            // end of a short line, the gap between blocks, or below the text.
            //
            // This one property is the whole arbitration: TextEdit keeps the
            // mouse grab on press if and only if selectByMouse is set, and a
            // Flickable will not steal a drag from a child that keeps its grab.
            // Elsewhere the grab is up for grabs and the Flickable pans.
            //
            // Do not reach for flick.interactive here: a Flickable that is not
            // interactive also drops wheel events, so the wheel would die
            // wherever the pointer happened to rest over text.
            selectByMouse: textHover.hovered && view.hasTextAt(textHover.point.position)

            // A touch selection outlives the press that made it, and opening the
            // context menu moves focus away from the TextArea.
            persistentSelection: true
            background: null
            cursorDelegate: Item {} // read-only: suppress the blinking caret

            // AutoText cannot detect Markdown - Qt::mightBeRichText() only
            // sniffs for HTML tags - so this must be explicit.
            textFormat: TextEdit.MarkdownText
            text: doc.text

            // Relative image paths resolve against the document, not the .qml.
            baseUrl: doc.source

            font.pointSize: Math.max(6, root.baseFontSize + root.zoom)

            onLinkActivated: link => root.follow(link)

            // Hit tests are in document coordinates, which start inside the
            // padding.
            function hasTextAt(position) {
                return query.isTextAt(position.x - leftPadding, position.y - topPadding)
            }

            function blockAt(position) {
                return query.blockRangeAt(position.x - leftPadding, position.y - topPadding)
            }

            // The menu the style installs through the ContextMenu attached
            // property - reading it is what forces its deferred creation. Popping
            // it here rather than letting a QContextMenuEvent reach TextEdit is
            // what puts it under the pointer: TextEdit remaps those events to its
            // cursor rectangle, which lands at the far end of the selection.
            function popupContextMenu(position) {
                const menu = view.ContextMenu.menu
                if (menu)
                    menu.popup(view, position)
            }

            // Finds its document through the parent item.
            DocumentQuery { id: query }

            CodeBlockStyler {
                blockMargin: 10

                tint: {
                    const base = view.palette.base
                    const hue = base.hslHue < 0 ? 0 : base.hslHue
                    const lightness = base.hslLightness < 0.5
                                    ? Math.min(1.0, base.hslLightness + 0.07)
                                    : Math.max(0.0, base.hslLightness - 0.045)
                    return Qt.hsla(hue, base.hslSaturation, lightness, 1.0)
                }
            }

            // Tracks what is under the pointer for selectByMouse above. TextEdit
            // derives its own cursor shape from that property, so the I-beam
            // follows for free.
            HoverHandler {
                id: textHover
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            }

            // Ctrl+wheel zooms. Flickable's wheelEvent never looks at modifiers,
            // so without this handler consuming the event Ctrl+wheel would just
            // scroll. acceptedModifiers matches exactly, so a plain wheel (or one
            // with any other modifier) still falls through to the Flickable.
            WheelHandler {
                acceptedModifiers: Qt.ControlModifier
                onWheel: event => root.setZoom(root.zoom + (event.angleDelta.y > 0 ? 1 : -1))
            }

            // Pinch zooms, on a touchscreen or a touchpad's native gesture. It
            // needs two points, so single-finger panning is unaffected. activeScale
            // is relative to the start of the gesture, hence the remembered base.
            PinchHandler {
                property int startZoom: 0

                target: null
                onActiveChanged: if (active) startZoom = root.zoom
                onActiveScaleChanged: {
                    if (active) {
                        const size = (root.baseFontSize + startZoom) * activeScale
                        root.setZoom(Math.round(size) - root.baseFontSize)
                    }
                }
            }

            // Qt would open the menu itself on right click, but at the cursor
            // rectangle rather than the pointer. Handling the button here also
            // suppresses that: Qt skips its own context menu event synthesis
            // while a right-button TapHandler holds a passive grab on the point.
            //
            // The menu opens anywhere in the item, selection or not - Select All
            // is still worth reaching.
            TapHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                acceptedButtons: Qt.RightButton

                onTapped: eventPoint => view.popupContextMenu(eventPoint.position)
            }

            // Touch drags always pan - TextEdit never keeps a grab from a
            // touchscreen - so selecting needs a gesture of its own. A long
            // press takes the paragraph under the finger and offers the same
            // menu, rather than a bespoke Copy popup.
            TapHandler {
                acceptedDevices: PointerDevice.TouchScreen

                onLongPressed: {
                    if (!view.hasTextAt(point.position))
                        return

                    const range = view.blockAt(point.position)
                    view.select(range.start, range.end)
                    view.popupContextMenu(point.position)
                }
            }
        }
    }

    // Zoom indicator, dropped from the top edge of the content - directly under
    // the titlebar - while the pointer is moving over the viewer, and put away
    // after a few still seconds or when the pointer leaves. At zoom 0 it is
    // deliberately muted: the point is to make a non-default zoom hard to miss.
    Pane {
        id: zoomPanel

        readonly property bool shown: root.zoomPanelWanted
        readonly property bool zoomed: root.zoom !== 0
        // The percentage is relative to the base size, and follows the clamp on
        // the font size so it never claims more shrinkage than is displayed.
        readonly property int percent: Math.round(100 * Math.max(6, root.baseFontSize + root.zoom)
                                                  / root.baseFontSize)

        z: 1
        anchors.horizontalCenter: parent.horizontalCenter
        y: shown ? 0 : -height
        visible: y > -height
        padding: 4
        opacity: zoomed ? 1.0 : 0.75

        Behavior on y {
            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
        }

        background: Rectangle {
            color: zoomPanel.palette.window
            border.color: zoomPanel.palette.mid
            bottomLeftRadius: 8
            bottomRightRadius: 8
        }

        HoverHandler {
            id: panelHover

            onPointChanged: root.pointerMoved(point.scenePosition)
            onHoveredChanged: root.pointerPresenceChanged()
        }

        RowLayout {
            spacing: 2

            // NoFocus on all three, so clicking them leaves the text selection
            // and keyboard focus alone.
            ToolButton {
                text: "\u2212"
                focusPolicy: Qt.NoFocus
                enabled: root.zoom > root.minZoom
                onClicked: root.setZoom(root.zoom - 1)
            }

            Label {
                id: percentLabel

                text: zoomPanel.percent + "%"
                horizontalAlignment: Text.AlignHCenter
                Layout.minimumWidth: metrics.advanceWidth
                font.bold: zoomPanel.zoomed
                color: zoomPanel.zoomed ? zoomPanel.palette.windowText
                                        : zoomPanel.palette.placeholderText

                TextMetrics { id: metrics; text: "000%"; font: percentLabel.font }
            }

            ToolButton {
                text: "+"
                focusPolicy: Qt.NoFocus
                enabled: root.zoom < root.maxZoom
                onClicked: root.setZoom(root.zoom + 1)
            }

            ToolButton {
                text: qsTr("Reset")
                focusPolicy: Qt.NoFocus
                enabled: zoomPanel.zoomed
                onClicked: root.setZoom(0)
            }
        }
    }

    // Counted from the last pointer motion, so the panel stays while it is being
    // used. It also stays while the pointer rests on it.
    Timer {
        id: zoomPanelTimer

        interval: 3000
        onTriggered: {
            if (!panelHover.hovered)
                root.zoomPanelWanted = false
        }
    }

    // Any zoom change is worth showing - keyboard, wheel or pinch included, and
    // the restored zoom at startup - so the user sees what they just did.
    onZoomChanged: revealZoomPanel()

    // Pointer gone from the window. The panel is a sibling above the Flickable,
    // so moving onto it ends the window handler's hover a moment before the
    // panel's own handler begins - and acting on that gap hides the panel from
    // under the pointer, which then re-reveals it as it slides clear, forever.
    // Hence the grace period: only both handlers staying unhovered counts.
    Timer {
        id: zoomPanelLeaveTimer

        interval: 100
        onTriggered: root.zoomPanelWanted = false
    }

    function pointerPresenceChanged() {
        if (windowHover.hovered || panelHover.hovered)
            zoomPanelLeaveTimer.stop()
        else
            zoomPanelLeaveTimer.restart()
    }

    // Qt sends a synthetic hover at the last pointer position once per frame
    // whenever any item is dirty, and the panel's own slide dirties items - so
    // pointChanged fires for a pointer that is not moving, and counting it as
    // motion makes a hidden panel pop straight back up. Only a changed scene
    // position is motion. Scene, not item, coordinates: the panel's own
    // handler sees its item move under a still pointer.
    property point lastPointerPos

    function pointerMoved(scenePos) {
        if (scenePos.x === lastPointerPos.x && scenePos.y === lastPointerPos.y)
            return
        lastPointerPos = scenePos
        revealZoomPanel()
    }

    function revealZoomPanel() {
        zoomPanelWanted = true
        zoomPanelTimer.restart()
    }

    footer: Label {
        visible: doc.errorString !== ""
        height: visible ? implicitHeight : 0
        padding: 8
        color: root.palette.brightText
        background: Rectangle { color: "#8a2b2b" }
        text: doc.errorString
        elide: Label.ElideMiddle
    }

    function follow(link) {
        // The Markdown importer emits no named anchors, so intra-document
        // fragment links have nothing to jump to.
        if (link.startsWith("#"))
            return

        const target = doc.resolve(link)
        if (!doc.isMarkdown(target)) {
            Qt.openUrlExternally(target)
            return
        }

        root.backStack = root.backStack.concat([root.source])
        root.source = target
    }

    function setZoom(value) {
        root.zoom = Math.max(root.minZoom, Math.min(value, root.maxZoom))
    }

    function goBack() {
        if (root.backStack.length === 0)
            return

        const previous = root.backStack[root.backStack.length - 1]
        root.backStack = root.backStack.slice(0, -1)
        root.source = previous
    }

    // Two rules here, both of which fail quietly when broken:
    //
    // Never list a sequence that a StandardKey in the same Shortcut already
    // covers. Registering one twice makes QShortcutMap flag the activation
    // ambiguous, and QQuickShortcut then emits activatedAmbiguously() instead of
    // activated() - so the shortcut does nothing at all.
    //
    // Always use sequences for a StandardKey, even a lone one: sequence takes
    // only the first of its platform bindings and warns about the rest.

    Shortcut {
        // Spelled out rather than StandardKey.Refresh, which is F5 alone on some
        // desktops and Ctrl+R, F5 on others - and would collide there.
        sequences: ["F5", "Ctrl+R"]
        onActivated: doc.reload()
    }
    Shortcut {
        sequences: [StandardKey.Close, StandardKey.Quit, "Esc"]
        onActivated: root.close()
    }
    Shortcut {
        // Alt+Left and Backspace on Linux and Windows, Ctrl+[ on macOS.
        sequences: [StandardKey.Back]
        onActivated: root.goBack()
    }
    Shortcut {
        // Ctrl+Plus needs Shift on most layouts, hence the extra Ctrl+=.
        sequences: [StandardKey.ZoomIn, "Ctrl+="]
        onActivated: root.setZoom(root.zoom + 1)
    }
    Shortcut {
        // Already Ctrl+Minus everywhere, plus whatever else the platform adds.
        sequences: [StandardKey.ZoomOut]
        onActivated: root.setZoom(root.zoom - 1)
    }
    Shortcut {
        // StandardKey has ZoomIn and ZoomOut, but no reset.
        sequence: "Ctrl+0"
        onActivated: root.setZoom(0)
    }
}
