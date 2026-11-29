import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: sheetRoot
    visible: detection !== null
    anchors.fill: parent
    color: "#8A000000"
    z: 35

    property var detection: null
    signal closeRequested()
    signal openInAppBrowserRequested(string url)

    MouseArea {
        anchors.fill: parent
        onClicked: sheetRoot.closeRequested()
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width - 40, 420)
        height: contentCol.implicitHeight + 36
        radius: 22
        color: telefam.isDarkTheme ? "#1E2632" : "#FFFFFF"
        border.width: 1
        border.color: telefam.isDarkTheme ? "#2B3442" : "#E2E8F0"

        MouseArea {
            anchors.fill: parent
            onClicked: function(mouse) { mouse.accepted = true }
        }

        ColumnLayout {
            id: contentCol
            anchors.fill: parent
            anchors.margins: 18
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    Layout.preferredWidth: 42
                    Layout.preferredHeight: 42
                    radius: 21
                    color: (detection && detection.type === "phone") ? "#2216A34A" : (detection && detection.isSuspicious ? "#26D97706" : "#2238A3F1")
                    Text {
                        anchors.centerIn: parent
                        text: {
                            if (!detection) return ""
                            if (detection.type === "email") return "✉"
                            if (detection.type === "phone") return "📞"
                            return detection.isSuspicious ? "⚠" : "🌐"
                        }
                        font.pixelSize: 18
                    }
                }

                Column {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        width: parent.width
                        text: detection ? (detection.type === "url" ? detection.normalizedValue : detection.originalText) : ""
                        color: telefam.isDarkTheme ? "#FFFFFF" : "#111827"
                        font.bold: true
                        font.pixelSize: 15
                        elide: Text.ElideRight
                    }
                    Text {
                        visible: detection && ((detection.type === "phone" && detection.normalizedValue !== detection.originalText) || (detection.securityWarning && detection.securityWarning.length > 0))
                        width: parent.width
                        text: detection ? (detection.securityWarning || detection.normalizedValue || "") : ""
                        color: (detection && detection.isSuspicious) ? "#F59E0B" : "#94A3B8"
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: telefam.isDarkTheme ? "#2A3442" : "#E2E8F0"
            }

            // Email actions
            ColumnLayout {
                visible: detection && detection.type === "email"
                Layout.fillWidth: true
                spacing: 6
                Button {
                    Layout.fillWidth: true; height: 42; text: "Open email"
                    onClicked: { var e = detection.normalizedValue; sheetRoot.closeRequested(); telefam.openExternalEmailApp(e) }
                }
                Button {
                    Layout.fillWidth: true; height: 42; text: "Copy email"
                    onClicked: { var e = detection.originalText; sheetRoot.closeRequested(); telefam.copyToClipboard(e, "Copied to clipboard") }
                }
                Button {
                    Layout.fillWidth: true; height: 42; text: "Share email"
                    onClicked: { var e = detection.originalText; sheetRoot.closeRequested(); telefam.copyToClipboard(e, "Ready to share") }
                }
                Button {
                    Layout.fillWidth: true; height: 42; text: "Save contact"
                    onClicked: { var e = detection.normalizedValue; sheetRoot.closeRequested(); telefam.saveContactCard("", e) }
                }
            }

            // Phone actions
            ColumnLayout {
                visible: detection && detection.type === "phone"
                Layout.fillWidth: true
                spacing: 6
                Button {
                    Layout.fillWidth: true; height: 42; text: "Call"
                    onClicked: { var p = detection.normalizedValue; sheetRoot.closeRequested(); telefam.openExternalDialer(p) }
                }
                Button {
                    Layout.fillWidth: true; height: 42; text: "Message"
                    onClicked: { var p = detection.normalizedValue; sheetRoot.closeRequested(); telefam.openExternalSms(p) }
                }
                Button {
                    Layout.fillWidth: true; height: 42; text: "Copy number"
                    onClicked: { var p = detection.normalizedValue; sheetRoot.closeRequested(); telefam.copyToClipboard(p, "Copied to clipboard") }
                }
                Button {
                    Layout.fillWidth: true; height: 42; text: "Save contact"
                    onClicked: { var p = detection.normalizedValue; sheetRoot.closeRequested(); telefam.saveContactCard(p, "") }
                }
                Button {
                    Layout.fillWidth: true; height: 42; text: "Share number"
                    onClicked: { var p = detection.normalizedValue; sheetRoot.closeRequested(); telefam.copyToClipboard(p, "Ready to share") }
                }
            }

            // URL suspicious confirmation actions
            ColumnLayout {
                visible: detection && detection.type === "url"
                Layout.fillWidth: true
                spacing: 6
                Button {
                    Layout.fillWidth: true; height: 42; text: "Open anyway"
                    onClicked: { var u = detection.normalizedValue; sheetRoot.closeRequested(); sheetRoot.openInAppBrowserRequested(u) }
                }
                Button {
                    Layout.fillWidth: true; height: 42; text: "Copy link"
                    onClicked: { var u = detection.normalizedValue; sheetRoot.closeRequested(); telefam.copyToClipboard(u, "Link copied") }
                }
                Button {
                    Layout.fillWidth: true; height: 42; text: "Open in external browser"
                    onClicked: { var u = detection.normalizedValue; sheetRoot.closeRequested(); telefam.openExternalBrowserUrl(u) }
                }
            }

            Button {
                Layout.fillWidth: true
                height: 38
                flat: true
                text: "Cancel"
                onClicked: sheetRoot.closeRequested()
            }
        }
    }
}
