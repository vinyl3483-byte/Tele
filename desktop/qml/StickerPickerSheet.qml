import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: sheetRoot
    radius: 22
    color: telefam.isDarkTheme ? "#EB161920" : "#F5FFFFFF"
    border.width: 1
    border.color: telefam.isDarkTheme ? "#2B3240" : "#E2E8F0"
    clip: true

    property var previewSticker: null
    signal stickerChosen(var stickerObj)
    signal closeRequested()

    onVisibleChanged: {
        if (visible && telefam.stickerItems.length === 0) {
            telefam.loadStickers(true)
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        // Tabs row: Stickers | GIFs | Clips + Close
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: [
                    { key: "sticker", label: "Stickers" },
                    { key: "gif", label: "GIFs" },
                    { key: "clip", label: "Clips" }
                ]
                delegate: Button {
                    readonly property bool active: telefam.stickerTab === modelData.key
                    Layout.preferredHeight: 34
                    Layout.preferredWidth: tabTxt.implicitWidth + 28
                    background: Rectangle {
                        radius: 17
                        color: active ? "#2995EE" : (telefam.isDarkTheme ? "#242A35" : "#F1F5F9")
                    }
                    contentItem: Text {
                        id: tabTxt
                        text: modelData.label
                        color: active ? "#FFFFFF" : (telefam.isDarkTheme ? "#CBD5E1" : "#334155")
                        font.bold: true
                        font.pixelSize: 12
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: {
                        sheetRoot.previewSticker = null
                        telefam.setStickerTab(modelData.key)
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Button {
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                flat: true
                contentItem: Text {
                    text: "✕"
                    color: telefam.isDarkTheme ? "#94A3B8" : "#64748B"
                    font.pixelSize: 15
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                onClicked: sheetRoot.closeRequested()
            }
        }

        // Subtitle / title / tag search bar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 38
            radius: 19
            color: telefam.isDarkTheme ? "#1F242E" : "#F1F5F9"
            border.width: 1
            border.color: telefam.isDarkTheme ? "#2F3747" : "#E2E8F0"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8
                Image { source: "qrc:/telefam/icons/ic_search.svg"; sourceSize.width: 15; sourceSize.height: 15 }
                TextField {
                    Layout.fillWidth: true
                    text: telefam.stickerSearchQuery
                    placeholderText: "Search stickers, subtitles, GIFs, clips..."
                    placeholderTextColor: telefam.isDarkTheme ? "#64748B" : "#94A3B8"
                    color: telefam.isDarkTheme ? "#F8FAFC" : "#0F172A"
                    font.pixelSize: 12
                    background: Item {}
                    onTextEdited: telefam.setStickerSearchQuery(text)
                }
            }
        }

        // Grid with autoplay transparent items & infinite scroll
        GridView {
            id: stickerGrid
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            cellWidth: Math.max(88, Math.floor(width / 4))
            cellHeight: 96
            model: telefam.stickerItems

            onContentYChanged: {
                if (!telefam.stickersLoading && telefam.stickerHasMore && contentY + height >= contentHeight - 120) {
                    telefam.loadMoreStickers()
                }
            }

            delegate: Item {
                width: stickerGrid.cellWidth
                height: stickerGrid.cellHeight

                Column {
                    anchors.centerIn: parent
                    spacing: 2
                    AnimatedStickerCanvas {
                        width: 64
                        height: 64
                        anchors.horizontalCenter: parent.horizontalCenter
                        animPreset: modelData.anim_preset || "bounce"
                        emoji: modelData.emoji || "✨"
                        primaryColor: modelData.primary_color || "#4C9EEB"
                        secondaryColor: modelData.secondary_color || "#8B5CF6"
                        accentColor: modelData.accent_color || "#22C55E"
                        running: sheetRoot.visible
                    }
                    Text {
                        width: stickerGrid.cellWidth - 8
                        text: modelData.subtitle || modelData.title || ""
                        color: telefam.isDarkTheme ? "#94A3B8" : "#64748B"
                        font.pixelSize: 10
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignHCenter
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sheetRoot.previewSticker = modelData
                    onDoubleClicked: {
                        sheetRoot.stickerChosen(modelData)
                        sheetRoot.previewSticker = null
                    }
                }
            }

            footer: Row {
                width: stickerGrid.width
                height: telefam.stickersLoading ? 44 : 8
                visible: telefam.stickersLoading
                spacing: 8
                BusyIndicator { running: true; width: 22; height: 22 }
                Text { text: "Loading..."; color: "#94A3B8"; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
            }
        }
    }

    // Tap Preview Overlay
    Rectangle {
        visible: sheetRoot.previewSticker !== null
        anchors.fill: parent
        color: telefam.isDarkTheme ? "#E00E1117" : "#EBFFFFFF"
        z: 5

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 10
            width: Math.min(parent.width - 32, 260)

            AnimatedStickerCanvas {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 132
                Layout.preferredHeight: 132
                animPreset: sheetRoot.previewSticker ? (sheetRoot.previewSticker.anim_preset || "pigeon_wave") : "pigeon_wave"
                emoji: sheetRoot.previewSticker ? (sheetRoot.previewSticker.emoji || "✨") : "✨"
                primaryColor: sheetRoot.previewSticker ? (sheetRoot.previewSticker.primary_color || "#4C9EEB") : "#4C9EEB"
                secondaryColor: sheetRoot.previewSticker ? (sheetRoot.previewSticker.secondary_color || "#8B5CF6") : "#8B5CF6"
                accentColor: sheetRoot.previewSticker ? (sheetRoot.previewSticker.accent_color || "#22C55E") : "#22C55E"
                running: parent.visible
            }

            Text {
                Layout.fillWidth: true
                text: sheetRoot.previewSticker ? (sheetRoot.previewSticker.title || "") : ""
                color: telefam.isDarkTheme ? "#FFFFFF" : "#0F172A"
                font.bold: true
                font.pixelSize: 15
                horizontalAlignment: Text.AlignHCenter
            }
            Text {
                Layout.fillWidth: true
                text: sheetRoot.previewSticker ? (sheetRoot.previewSticker.subtitle || "") : ""
                color: "#94A3B8"
                font.pixelSize: 12
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Button {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    text: "Cancel"
                    onClicked: sheetRoot.previewSticker = null
                }
                Button {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    background: Rectangle { radius: 19; color: "#2995EE" }
                    contentItem: Text {
                        text: "Send"
                        color: "#FFFFFF"
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: {
                        if (sheetRoot.previewSticker) {
                            sheetRoot.stickerChosen(sheetRoot.previewSticker)
                        }
                        sheetRoot.previewSticker = null
                    }
                }
            }
        }
    }
}
