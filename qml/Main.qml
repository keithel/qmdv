// SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
// SPDX-License-Identifier: GPL-3.0-or-later

import QtCore
import QtQuick
import QtQuick.Controls
import MdView

ApplicationWindow {
    id: root

    // Set from C++ via QQmlApplicationEngine::setInitialProperties().
    property url source
    property bool watchFile: true

    property int zoom: 0
    property var backStack: []
    property real savedContentY: 0

    readonly property int maxTextWidth: 900
    readonly property int minZoom: -6
    readonly property int maxZoom: 12

    width: 1000
    height: 800
    visible: true
    title: doc.title ? doc.title + " - mdview" : "mdview"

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
        interactive: !viewSelectHandler.hovered

        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        onMovementStarted: view.deselect()

        TextArea {
            id: view

            // Cap the measure and centre it. Full-width Markdown on a wide
            // display is unreadable.
            width: Math.min(flick.width, root.maxTextWidth)
            x: Math.max(0, (flick.width - width) / 2)
            padding: 24

            readOnly: true
            selectByMouse: !flick.interactive
            wrapMode: TextArea.WordWrap
            background: null
            cursorDelegate: Item {} // read-only: suppress the blinking caret

            // AutoText cannot detect Markdown - Qt::mightBeRichText() only
            // sniffs for HTML tags - so this must be explicit.
            textFormat: TextEdit.MarkdownText
            text: doc.text

            // Relative image paths resolve against the document, not the .qml.
            baseUrl: doc.source

            font.pointSize: Math.max(6, 11 + root.zoom)

            onLinkActivated: link => root.follow(link)

            HoverHandler {
                id: viewSelectHandler
                acceptedModifiers: Qt.ControlModifier
                onActiveChanged: console.log("viewSelectHandler " + (active ? "active" : "inactive"))
            }
        }
    }

    CodeBlockStyler {
        document: view.textDocument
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

    function goBack() {
        if (root.backStack.length === 0)
            return

        const previous = root.backStack[root.backStack.length - 1]
        root.backStack = root.backStack.slice(0, -1)
        root.source = previous
    }

    Shortcut {
        sequences: [StandardKey.Refresh, "Ctrl+R"]
        onActivated: doc.reload()
    }
    Shortcut {
        sequences: [StandardKey.Close, StandardKey.Quit, "Esc"]
        onActivated: root.close()
    }
    Shortcut {
        sequences: [StandardKey.Back, "Alt+Left"]
        onActivated: root.goBack()
    }
    Shortcut {
        sequences: [StandardKey.ZoomIn, "Ctrl+="]
        onActivated: root.zoom = Math.min(root.zoom + 1, root.maxZoom)
    }
    Shortcut {
        sequences: [StandardKey.ZoomOut, "Ctrl+-"]
        onActivated: root.zoom = Math.max(root.zoom - 1, root.minZoom)
    }
    Shortcut {
        sequences: [StandardKey.ZoomReset, "Ctrl+0"]
        onActivated: root.zoom = 0
    }
}
