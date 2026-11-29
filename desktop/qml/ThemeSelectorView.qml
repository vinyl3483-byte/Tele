import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    property bool previewDark: telefam.isDarkTheme
    color: previewDark ? "#131C26" : "#F3F6FA"

    onVisibleChanged: {
        if (visible) {
            previewDark = telefam.isDarkTheme
        }
    }

    readonly property color headerTextCol: previewDark ? "#FFFFFF" : "#111827"
    readonly property color accentBlue: "#4EA4F6"
    readonly property string selectedThemeId: telefam.activeChatThemeId
    readonly property var selectedSpec: telefam.chatThemeById(selectedThemeId)
    readonly property var selectedPalette: previewDark ? (selectedSpec.dark || {}) : (selectedSpec.light || {})
    readonly property string ownerDisplayName: {
        var prof = telefam.myProfile || {}
        var fn = (prof.full_name || "").trim()
        if (fn.length > 0) return fn
        if ((telefam.profileFullName || "").trim().length > 0) return telefam.profileFullName.trim()
        return "Telefam User"
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: {}
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Top Bar ("< Select theme", Light/Dark preview switch, Done)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 62
            color: previewDark ? "#17212B" : "#FFFFFF"

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: previewDark ? "#23303E" : "#E5E7EB"
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                spacing: 12

                Button {
                    Layout.preferredWidth: 40
                    Layout.preferredHeight: 40
                    flat: true
                    contentItem: Text {
                        text: "‹"
                        color: accentBlue
                        font.pixelSize: 28
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: telefam.closeThemeSelector()
                }

                Text {
                    text: "Select theme"
                    color: accentBlue
                    font.pixelSize: 19
                    font.bold: true
                }

                Item { Layout.fillWidth: true }

                Button {
                    Layout.preferredHeight: 34
                    Layout.preferredWidth: 124
                    background: Rectangle {
                        radius: 17
                        color: previewDark ? "#233140" : "#EDF2F7"
                        border.width: 1
                        border.color: previewDark ? "#33465B" : "#D6E0EB"
                    }
                    contentItem: Text {
                        text: previewDark ? "🌙 Dark preview" : "☀️ Light preview"
                        color: headerTextCol
                        font.pixelSize: 12
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: previewDark = !previewDark
                }

                Button {
                    text: "Done"
                    Layout.preferredHeight: 34
                    Layout.preferredWidth: 78
                    background: Rectangle {
                        radius: 17
                        color: accentBlue
                    }
                    contentItem: Text {
                        text: parent.text
                        color: "#FFFFFF"
                        font.pixelSize: 13
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: telefam.closeThemeSelector()
                }
            }
        }

        // Scrollable 10-Theme Grid (responsive 5 columns on wide desktop, 3 columns on narrower)
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            readonly property int colsCount: width >= 880 ? 5 : 3

            GridView {
                id: themesGrid
                anchors.fill: parent
                anchors.margins: 18
                clip: true
                readonly property int cols: parent.colsCount
                cellWidth: Math.floor(width / cols)
                cellHeight: Math.min(200, Math.max(150, cellWidth * 1.18))
                model: telefam.privacyThemes

                delegate: Item {
                    width: themesGrid.cellWidth
                    height: themesGrid.cellHeight

                    readonly property bool isSelected: modelData.id === root.selectedThemeId
                    readonly property var pal: root.previewDark ? (modelData.dark || {}) : (modelData.light || {})

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 6
                        radius: 14
                        clip: true
                        border.width: isSelected ? 2.5 : 1
                        border.color: isSelected
                                      ? (pal.selectionBorder || accentBlue)
                                      : (root.previewDark ? "#263342" : "#D6DFEA")

                        ChatThemeCanvas {
                            anchors.fill: parent
                            themeSpec: modelData
                            isDark: root.previewDark
                            compactPreview: true
                        }

                        // Mini simulated outgoing bubble
                        Rectangle {
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.topMargin: 14
                            anchors.rightMargin: 10
                            width: Math.min(parent.width * 0.54, 110)
                            height: 28
                            radius: 14
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: pal.outgoingStart || "#2995EE" }
                                GradientStop { position: 1.0; color: pal.outgoingEnd || "#1E78C8" }
                            }
                        }

                        // Mini simulated incoming bubble
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.topMargin: 50
                            anchors.leftMargin: 10
                            width: Math.min(parent.width * 0.56, 112)
                            height: 28
                            radius: 14
                            color: pal.incomingBubble || "#202D3A"
                        }

                        // Emoji badge + theme label at bottom
                        Column {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 8
                            spacing: 2

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.emoji || "🏠"
                                font.pixelSize: 28
                            }

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: nameTxt.implicitWidth + 14
                                height: 18
                                radius: 9
                                color: root.previewDark ? "#990E141C" : "#DDF5F7FA"
                                Text {
                                    id: nameTxt
                                    anchors.centerIn: parent
                                    text: modelData.name || ""
                                    color: root.previewDark ? "#F3F4F6" : "#111827"
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: telefam.selectChatTheme(modelData.id)
                        }
                    }
                }
            }
        }

        // Bottom Live Chat Preview Panel featuring the logged-in Owner Name
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 196
            clip: true

            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                z: 2
                color: previewDark ? "#23303E" : "#D6DFEA"
            }

            ChatThemeCanvas {
                anchors.fill: parent
                themeSpec: root.selectedSpec
                isDark: root.previewDark
                compactPreview: false
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 28
                anchors.rightMargin: 28
                anchors.topMargin: 16
                anchors.bottomMargin: 16
                spacing: 10

                // Incoming Message Card with Owner's Display Name
                Rectangle {
                    Layout.alignment: Qt.AlignLeft
                    Layout.maximumWidth: Math.min(root.width * 0.72, 480)
                    Layout.preferredWidth: incomingCol.implicitWidth + 24
                    Layout.preferredHeight: incomingCol.implicitHeight + 18
                    radius: 16
                    color: selectedPalette.incomingBubble || "#202D3A"

                    ColumnLayout {
                        id: incomingCol
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 4

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: quoteCol.implicitHeight + 10
                            radius: 8
                            color: root.previewDark ? "#24FFFFFF" : "#12000000"

                            Rectangle {
                                width: 3
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                radius: 2
                                color: selectedPalette.senderNameColor || "#49B6FF"
                            }

                            ColumnLayout {
                                id: quoteCol
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 8
                                anchors.topMargin: 5
                                anchors.bottomMargin: 5
                                spacing: 1
                                Text {
                                    text: root.ownerDisplayName
                                    color: selectedPalette.senderNameColor || "#49B6FF"
                                    font.pixelSize: 13
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: "Good morning! 👋"
                                    color: selectedPalette.incomingText || "#FFFFFF"
                                    font.pixelSize: 13
                                }
                            }
                        }

                        RowLayout {
                            spacing: 10
                            Text {
                                text: "Do you know what time it is?"
                                color: selectedPalette.incomingText || "#FFFFFF"
                                font.pixelSize: 14
                            }
                            Text {
                                text: "12:14 PM"
                                color: selectedPalette.incomingMeta || "#8FA1B3"
                                font.pixelSize: 11
                            }
                        }
                    }
                }

                // Outgoing Message Bubble with Theme Gradient
                Rectangle {
                    Layout.alignment: Qt.AlignRight
                    Layout.preferredWidth: outgoingRow.implicitWidth + 26
                    Layout.preferredHeight: 40
                    radius: 18
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: selectedPalette.outgoingStart || "#2995EE" }
                        GradientStop { position: 1.0; color: selectedPalette.outgoingEnd || "#1E78C8" }
                    }

                    RowLayout {
                        id: outgoingRow
                        anchors.centerIn: parent
                        spacing: 8
                        Text {
                            text: "It's morning in Tokyo 😎"
                            color: selectedPalette.outgoingText || "#FFFFFF"
                            font.pixelSize: 14
                        }
                        Text {
                            text: "12:29 PM ✓✓"
                            color: selectedPalette.outgoingMeta || "#D7ECFF"
                            font.pixelSize: 11
                        }
                    }
                }
            }
        }
    }
}
