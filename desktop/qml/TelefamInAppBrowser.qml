import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: browserRoot
    visible: telefam.browserOpen
    anchors.fill: parent
    color: "#99000000"
    z: 40

    property bool showMoreMenu: false

    MouseArea {
        anchors.fill: parent
        onClicked: function(mouse) { mouse.accepted = true }
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width - 36, 960)
        height: Math.min(parent.height - 36, 720)
        radius: 20
        clip: true
        color: telefam.isDarkTheme ? "#141A23" : "#FFFFFF"
        border.width: 1
        border.color: telefam.isDarkTheme ? "#2B3442" : "#CBD5E1"

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Top Toolbar
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 62
                color: telefam.isDarkTheme ? "#1D2530" : "#F8FAFC"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 6

                    Button {
                        Layout.preferredWidth: 38; Layout.preferredHeight: 38; flat: true
                        text: "✕"
                        onClicked: telefam.closeInAppBrowser()
                    }
                    Button {
                        Layout.preferredWidth: 36; Layout.preferredHeight: 38; flat: true
                        enabled: telefam.browserCanGoBack
                        text: "◀"
                        onClicked: telefam.browserBack()
                    }
                    Button {
                        Layout.preferredWidth: 36; Layout.preferredHeight: 38; flat: true
                        enabled: telefam.browserCanGoForward
                        text: "▶"
                        onClicked: telefam.browserForward()
                    }

                    // Address Bar + HTTPS Badge + Page Title
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 42
                        radius: 14
                        color: telefam.isDarkTheme ? "#12171F" : "#E2E8F0"
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8
                            Text {
                                text: telefam.browserIsHttps ? "🔒" : "⚠"
                                font.pixelSize: 13
                            }
                            Column {
                                Layout.fillWidth: true
                                spacing: 0
                                Text {
                                    width: parent.width
                                    text: telefam.browserTitle || "Telefam Browser"
                                    color: telefam.isDarkTheme ? "#FFFFFF" : "#111827"
                                    font.bold: true
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                                TextField {
                                    id: urlField
                                    width: parent.width
                                    height: 20
                                    padding: 0
                                    text: telefam.browserUrl
                                    color: telefam.isDarkTheme ? "#94A3B8" : "#475569"
                                    font.pixelSize: 11
                                    background: Item {}
                                    onAccepted: telefam.browserNavigate(text)
                                }
                            }
                        }
                    }

                    Button {
                        Layout.preferredWidth: 38; Layout.preferredHeight: 38; flat: true
                        contentItem: Text {
                            text: "↻"
                            font.pixelSize: 16
                            color: telefam.isDarkTheme ? "#FFFFFF" : "#111827"
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            RotationAnimation on rotation {
                                running: telefam.browserLoading
                                from: 0; to: 360; duration: 900; loops: Animation.Infinite
                            }
                        }
                        onClicked: telefam.browserReload()
                    }

                    Button {
                        Layout.preferredWidth: 38; Layout.preferredHeight: 38; flat: true
                        text: "↗"
                        onClicked: telefam.copyToClipboard(telefam.browserUrl, "Link copied")
                    }

                    Button {
                        id: browserMoreBtn
                        Layout.preferredWidth: 38; Layout.preferredHeight: 38; flat: true
                        text: "⋮"
                        onClicked: browserMenu.open()

                        Menu {
                            id: browserMenu
                            y: browserMoreBtn.height + 4
                            MenuItem {
                                text: "Copy URL"
                                onTriggered: telefam.copyToClipboard(telefam.browserUrl, "Link copied")
                            }
                            MenuItem {
                                text: "Open in External Browser"
                                onTriggered: telefam.openExternalBrowserUrl(telefam.browserUrl)
                            }
                            MenuItem {
                                text: "Refresh"
                                onTriggered: telefam.browserReload()
                            }
                        }
                    }
                }
            }

            // Animated Progress Bar
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 3
                color: "transparent"
                Rectangle {
                    visible: telefam.browserLoading
                    height: parent.height
                    width: parent.width * Math.max(0.08, telefam.browserProgress)
                    color: "#38A3F1"
                    Behavior on width { NumberAnimation { duration: 200 } }
                }
            }

            // Content Area (Skeleton / Error / Safe Rendered Content)
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                // Skeleton while loading
                ColumnLayout {
                    visible: telefam.browserLoading && !telefam.browserHasError
                    anchors.fill: parent
                    anchors.margins: 24
                    spacing: 14
                    Rectangle { Layout.fillWidth: true; Layout.maximumWidth: 420; height: 26; radius: 8; color: telefam.isDarkTheme ? "#222B38" : "#E2E8F0" }
                    Rectangle { Layout.fillWidth: true; height: 180; radius: 14; color: telefam.isDarkTheme ? "#222B38" : "#E2E8F0" }
                    Rectangle { Layout.fillWidth: true; height: 16; radius: 6; color: telefam.isDarkTheme ? "#222B38" : "#E2E8F0" }
                    Rectangle { Layout.fillWidth: true; Layout.maximumWidth: 520; height: 16; radius: 6; color: telefam.isDarkTheme ? "#222B38" : "#E2E8F0" }
                    Item { Layout.fillHeight: true }
                }

                // Error Screen preserving original URL
                ColumnLayout {
                    visible: telefam.browserHasError
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 48, 380)
                    spacing: 12
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "Unable to load page"
                        color: telefam.isDarkTheme ? "#FFFFFF" : "#111827"
                        font.bold: true
                        font.pixelSize: 17
                    }
                    Text {
                        Layout.fillWidth: true
                        text: telefam.browserUrl + "\n" + telefam.browserErrorText
                        color: "#94A3B8"
                        font.pixelSize: 12
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                    }
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 10
                        Button {
                            text: "Open in External Browser"
                            onClicked: telefam.openExternalBrowserUrl(telefam.browserUrl)
                        }
                        Button {
                            text: "Retry"
                            onClicked: telefam.browserReload()
                        }
                    }
                }

                // Safe Page Content (never executes arbitrary JS)
                ScrollView {
                    visible: !telefam.browserLoading && !telefam.browserHasError
                    anchors.fill: parent
                    anchors.margins: 20
                    opacity: (!telefam.browserLoading && !telefam.browserHasError) ? 1.0 : 0.0
                    Behavior on opacity { NumberAnimation { duration: 220 } }

                    TextArea {
                        width: parent.width
                        readOnly: true
                        wrapMode: TextEdit.Wrap
                        text: telefam.browserPageText
                        color: telefam.isDarkTheme ? "#E2E8F0" : "#1E293B"
                        font.pixelSize: 14
                        background: Item {}
                    }
                }
            }
        }
    }

    Dialog {
        modal: true
        anchors.centerIn: parent
        title: "Download file?"
        visible: telefam.browserPendingDownloadUrl.length > 0
        standardButtons: Dialog.Cancel | Dialog.Ok
        onAccepted: telefam.browserConfirmDownload()
        onRejected: telefam.browserDismissDownload()
        Text {
            text: telefam.browserPendingDownloadUrl
            wrapMode: Text.Wrap
            width: 320
        }
    }
}
