import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    color: telefam.isDarkTheme ? "#0F1116" : "#F5F6F8"

    readonly property bool isDark: telefam.isDarkTheme
    readonly property color cardBg: isDark ? "#181B22" : "#FFFFFF"
    readonly property color cardBorder: isDark ? "#282D38" : "#ECEEF2"
    readonly property color titleCol: isDark ? "#F3F4F6" : "#111827"
    readonly property color subCol: isDark ? "#9CA3AF" : "#5F6673"
    readonly property color pillBg: isDark ? "#33161B" : "#FDEBED"
    readonly property color pillText: isDark ? "#FF6B77" : "#D80D1C"
    readonly property color bannerBg: isDark ? "#2C1519" : "#FCE6E9"
    readonly property color crimson: "#D80D1C"

    readonly property var currentThemeSpec: telefam.chatThemeById(telefam.activeChatThemeId)

    function settingVal(key, fallbackVal) {
        var s = telefam.privacySettings || {}
        var v = s[key]
        if (v === undefined || v === null) return fallbackVal
        return v
    }

    function optionsFor(key, fallbackList) {
        var s = telefam.privacySettings || {}
        var avail = s.available_options || {}
        var arr = avail[key]
        if (arr && arr.length > 0) return arr
        return fallbackList
    }

    function labelFor(key, currentVal, fallbackList) {
        var opts = optionsFor(key, fallbackList)
        for (var i = 0; i < opts.length; i++) {
            if (String(opts[i].value).toLowerCase() === String(currentVal).toLowerCase()) {
                return opts[i].label
            }
        }
        var raw = String(currentVal)
        return raw.length > 0 ? (raw.charAt(0).toUpperCase() + raw.slice(1)) : ""
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: {}
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Crimson S-Wave Header matching Image 1
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 84

            Canvas {
                anchors.fill: parent
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    var grad = ctx.createLinearGradient(0, 0, width, height)
                    grad.addColorStop(0.0, "#F00A14")
                    grad.addColorStop(0.55, "#DC0411")
                    grad.addColorStop(1.0, "#BF000A")
                    ctx.fillStyle = grad
                    ctx.beginPath()
                    ctx.moveTo(0, 0)
                    ctx.lineTo(width, 0)
                    ctx.lineTo(width, height * 0.72)
                    ctx.bezierCurveTo(width * 0.78, height * 1.04, width * 0.54, height * 0.54, width * 0.30, height * 0.88)
                    ctx.bezierCurveTo(width * 0.14, height * 1.04, width * 0.04, height * 0.80, 0, height * 0.70)
                    ctx.closePath()
                    ctx.fill()

                    // Soft wave overlay
                    ctx.fillStyle = "rgba(255, 255, 255, 0.08)"
                    ctx.beginPath()
                    ctx.moveTo(0, 0)
                    ctx.lineTo(width * 0.65, 0)
                    ctx.bezierCurveTo(width * 0.45, height * 0.55, width * 0.22, height * 0.22, 0, height * 0.55)
                    ctx.closePath()
                    ctx.fill()
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 20
                anchors.rightMargin: 20
                anchors.bottomMargin: 10

                Button {
                    Layout.preferredWidth: 42
                    Layout.preferredHeight: 42
                    background: Rectangle {
                        radius: 21
                        color: "#55000000"
                    }
                    contentItem: Canvas {
                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            ctx.strokeStyle = "#FFFFFF"
                            ctx.lineWidth = 2.4
                            ctx.lineCap = "round"
                            ctx.lineJoin = "round"
                            ctx.beginPath()
                            ctx.moveTo(width * 0.58, height * 0.28)
                            ctx.lineTo(width * 0.36, height * 0.50)
                            ctx.lineTo(width * 0.58, height * 0.72)
                            ctx.stroke()
                        }
                    }
                    onClicked: telefam.closePrivacySettings()
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: "Privacy Settings"
                    color: "#FFFFFF"
                    font.pixelSize: 22
                    font.bold: true
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    Layout.preferredWidth: 42
                    Layout.preferredHeight: 42
                    radius: 21
                    color: "#55000000"
                    Canvas {
                        anchors.fill: parent
                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            ctx.strokeStyle = "#FFFFFF"
                            ctx.fillStyle = "#FFFFFF"
                            ctx.lineWidth = 2
                            var cx = width / 2
                            var cy = height / 2
                            ctx.beginPath()
                            ctx.arc(cx, cy - 3, 5, Math.PI, 0)
                            ctx.stroke()
                            ctx.fillRect(cx - 7, cy - 2, 14, 10)
                            ctx.fillStyle = "#55000000"
                            ctx.beginPath()
                            ctx.arc(cx, cy + 3, 1.8, 0, Math.PI * 2)
                            ctx.fill()
                        }
                    }
                }
            }
        }

        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth
            clip: true

            ColumnLayout {
                width: Math.min(parent.width - 40, 740)
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 12

                Item { Layout.preferredHeight: 4 }

                // Hero Intro Banner ("Your Privacy, Your Control")
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: introCol.implicitHeight + 24
                    radius: 16
                    color: bannerBg
                    border.width: 1
                    border.color: isDark ? "#4A2027" : "#F8D5D9"

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 14

                        Canvas {
                            Layout.preferredWidth: 38
                            Layout.preferredHeight: 42
                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                ctx.fillStyle = crimson
                                ctx.beginPath()
                                ctx.moveTo(width * 0.5, 2)
                                ctx.lineTo(width - 4, 9)
                                ctx.lineTo(width - 4, height * 0.54)
                                ctx.quadraticCurveTo(width * 0.5, height - 2, width * 0.5, height - 2)
                                ctx.quadraticCurveTo(width * 0.5, height - 2, 4, height * 0.54)
                                ctx.lineTo(4, 9)
                                ctx.closePath()
                                ctx.fill()

                                ctx.fillStyle = "#FFFFFF"
                                ctx.fillRect(width * 0.5 - 5.5, height * 0.44, 11, 8.5)
                                ctx.strokeStyle = "#FFFFFF"
                                ctx.lineWidth = 2
                                ctx.beginPath()
                                ctx.arc(width * 0.5, height * 0.42, 3.8, Math.PI, 0)
                                ctx.stroke()
                            }
                        }

                        ColumnLayout {
                            id: introCol
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                text: "Your Privacy, Your Control"
                                color: titleCol
                                font.pixelSize: 16
                                font.bold: true
                            }
                            Text {
                                Layout.fillWidth: true
                                text: "Manage who can see your activity and interact with you."
                                color: subCol
                                font.pixelSize: 13
                                wrapMode: Text.Wrap
                            }
                        }
                    }
                }

                // Section Header Pill ("Privacy Options")
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    radius: 19
                    color: crimson
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 18
                        text: "Privacy Options"
                        color: "#FFFFFF"
                        font.pixelSize: 15
                        font.bold: true
                    }
                }

                // 1. Who Can Screenshot
                PrivacyDropdownCard {
                    title: "Who Can Screenshot"
                    subtitle: "Allow others to take screenshots of your chats."
                    iconKind: "camera"
                    iconColor: "#F50016"
                    settingKey: "who_can_screenshot"
                    currentValue: String(settingVal("who_can_screenshot", "anyone"))
                    fallbackOptions: [{ value: "anyone", label: "Anyone" }, { value: "nobody", label: "Nobody" }]
                }

                // 2. Online Indicators
                PrivacyDropdownCard {
                    title: "Online Indicators"
                    subtitle: "Show when you are online."
                    iconKind: "online"
                    iconColor: "#02C900"
                    settingKey: "online_indicators"
                    currentValue: String(settingVal("online_indicators", "anyone"))
                    fallbackOptions: [{ value: "anyone", label: "Anyone" }, { value: "nobody", label: "Nobody" }]
                }

                // 3. Typing Indicators
                PrivacyDropdownCard {
                    title: "Typing Indicators"
                    subtitle: "Let others see when you are typing."
                    iconKind: "typing"
                    iconColor: "#0077FF"
                    settingKey: "typing_indicators"
                    currentValue: String(settingVal("typing_indicators", "anyone"))
                    fallbackOptions: [{ value: "anyone", label: "Anyone" }, { value: "nobody", label: "Nobody" }]
                }

                // 4. Read Receipt
                PrivacyToggleCard {
                    title: "Read Receipt"
                    subtitle: "Let others know when you have read their messages."
                    iconKind: "read_receipt"
                    iconColor: "#0067F2"
                    settingKey: "read_receipts"
                    checkedValue: Boolean(settingVal("read_receipts", true))
                }

                // 5. Forward Message
                PrivacyDropdownCard {
                    title: "Forward Message"
                    subtitle: "Allow others to forward your messages."
                    iconKind: "forward"
                    iconColor: "#EC0414"
                    settingKey: "forward_message"
                    currentValue: String(settingVal("forward_message", "anyone"))
                    fallbackOptions: [{ value: "anyone", label: "Anyone" }, { value: "nobody", label: "Nobody" }]
                }

                // 6. Copy
                PrivacyDropdownCard {
                    title: "Copy"
                    subtitle: "Allow others to copy your messages."
                    iconKind: "copy"
                    iconColor: "#8A00DC"
                    settingKey: "copy_messages"
                    currentValue: String(settingVal("copy_messages", "everyone"))
                    fallbackOptions: [{ value: "everyone", label: "Everyone" }, { value: "nobody", label: "Nobody" }]
                }

                // 7. Save Media
                PrivacyDropdownCard {
                    title: "Save Media"
                    subtitle: "Allow others to save your photos and videos."
                    iconKind: "save_media"
                    iconColor: "#059C2D"
                    settingKey: "save_media"
                    currentValue: String(settingVal("save_media", "anyone"))
                    fallbackOptions: [{ value: "anyone", label: "Anyone" }, { value: "nobody", label: "Nobody" }]
                }

                // 8. Message Request
                PrivacyToggleCard {
                    title: "Message Request"
                    subtitle: "Receive messages from non-contacts."
                    iconKind: "message_request"
                    iconColor: "#FA8A00"
                    settingKey: "message_request"
                    checkedValue: Boolean(settingVal("message_request", true))
                }

                // 9. Call
                PrivacyDropdownCard {
                    title: "Call"
                    subtitle: "Allow others to call you."
                    iconKind: "call"
                    iconColor: "#0F9F37"
                    settingKey: "call_permission"
                    currentValue: String(settingVal("call_permission", "everyone"))
                    fallbackOptions: [{ value: "everyone", label: "Everyone" }, { value: "nobody", label: "Nobody" }]
                }

                // 10. Change Theme (Dropdown + Active Theme Selector Launcher)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: themeCardCol.implicitHeight + 24
                    radius: 16
                    color: cardBg
                    border.width: 1
                    border.color: cardBorder

                    ColumnLayout {
                        id: themeCardCol
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            PrivacyRowIcon {
                                iconKind: "theme"
                                iconColor: "#9A00F0"
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text { text: "Change Theme"; color: titleCol; font.pixelSize: 15; font.bold: true }
                                Text {
                                    Layout.fillWidth: true
                                    text: "Allow others to set a theme for your profile."
                                    color: subCol
                                    font.pixelSize: 12
                                    wrapMode: Text.Wrap
                                }
                            }

                            PrivacyDropdownPill {
                                settingKey: "change_theme_permission"
                                currentValue: String(settingVal("change_theme_permission", "default"))
                                fallbackOptions: [
                                    { value: "default", label: "Default" },
                                    { value: "anyone", label: "Anyone" },
                                    { value: "nobody", label: "Nobody" }
                                ]
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 46
                            radius: 12
                            color: isDark ? "#20242E" : "#F8F4FC"
                            border.width: 1
                            border.color: isDark ? "#343949" : "#ECD9FA"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 10

                                Text {
                                    text: currentThemeSpec.emoji || "🏠"
                                    font.pixelSize: 18
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1
                                    Text {
                                        text: "Active Theme: " + (currentThemeSpec.name || "Classic")
                                        color: titleCol
                                        font.pixelSize: 13
                                        font.bold: true
                                    }
                                    Text {
                                        text: "10 Light & Dark themes with custom wallpapers"
                                        color: subCol
                                        font.pixelSize: 11
                                    }
                                }
                                Text {
                                    text: "Select theme ›"
                                    color: pillText
                                    font.pixelSize: 13
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: telefam.openThemeSelector()
                            }
                        }
                    }
                }

                // Bottom Note Banner
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: noteCol.implicitHeight + 24
                    radius: 16
                    color: bannerBg
                    border.width: 1
                    border.color: isDark ? "#4A2027" : "#F8D5D9"

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            radius: 14
                            color: crimson
                            Text {
                                anchors.centerIn: parent
                                text: "i"
                                color: "#FFFFFF"
                                font.bold: true
                                font.pixelSize: 15
                            }
                        }

                        ColumnLayout {
                            id: noteCol
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                text: "Note:"
                                color: crimson
                                font.pixelSize: 14
                                font.bold: true
                            }
                            Text {
                                Layout.fillWidth: true
                                text: "These settings help you control your privacy and how others interact with you on Telefam."
                                color: subCol
                                font.pixelSize: 13
                                wrapMode: Text.Wrap
                            }
                        }
                    }
                }

                Item { Layout.preferredHeight: 24 }
            }
        }
    }

    component PrivacyRowIcon: Canvas {
        property string iconKind: "camera"
        property color iconColor: "#F50016"
        Layout.preferredWidth: 32
        Layout.preferredHeight: 32
        onIconKindChanged: requestPaint()
        onIconColorChanged: requestPaint()

        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            ctx.fillStyle = iconColor
            ctx.strokeStyle = iconColor
            ctx.lineCap = "round"
            ctx.lineJoin = "round"
            var w = width
            var h = height
            var cx = w / 2
            var cy = h / 2

            if (iconKind === "camera") {
                ctx.beginPath()
                ctx.roundedRect(3, 8, w - 6, h - 13, 4, 4)
                ctx.fill()
                ctx.beginPath()
                ctx.moveTo(w * 0.34, 8)
                ctx.lineTo(w * 0.40, 4)
                ctx.lineTo(w * 0.60, 4)
                ctx.lineTo(w * 0.66, 8)
                ctx.fill()
                ctx.fillStyle = "#FFFFFF"
                ctx.beginPath()
                ctx.arc(cx, cy + 1.5, 4.5, 0, Math.PI * 2)
                ctx.fill()
            } else if (iconKind === "online") {
                ctx.beginPath()
                ctx.arc(cx, cy, 10, 0, Math.PI * 2)
                ctx.fill()
            } else if (iconKind === "typing") {
                ctx.beginPath()
                ctx.roundedRect(3, 5, w - 6, h - 12, 5, 5)
                ctx.fill()
                ctx.beginPath()
                ctx.moveTo(8, h - 8)
                ctx.lineTo(7, h - 3)
                ctx.lineTo(14, h - 7)
                ctx.fill()
                ctx.fillStyle = "#FFFFFF"
                ctx.beginPath()
                ctx.arc(cx - 5, cy - 1, 1.7, 0, Math.PI * 2)
                ctx.arc(cx, cy - 1, 1.7, 0, Math.PI * 2)
                ctx.arc(cx + 5, cy - 1, 1.7, 0, Math.PI * 2)
                ctx.fill()
            } else if (iconKind === "read_receipt") {
                ctx.lineWidth = 2.6
                ctx.beginPath()
                ctx.moveTo(4, cy + 1)
                ctx.lineTo(9, cy + 6)
                ctx.lineTo(18, cy - 5)
                ctx.moveTo(11, cy + 1)
                ctx.lineTo(16, cy + 6)
                ctx.lineTo(27, cy - 5)
                ctx.stroke()
            } else if (iconKind === "forward") {
                ctx.beginPath()
                ctx.moveTo(4, h - 7)
                ctx.quadraticCurveTo(7, 10, 18, 11)
                ctx.lineTo(18, 5)
                ctx.lineTo(28, 14)
                ctx.lineTo(18, 23)
                ctx.lineTo(18, 17)
                ctx.quadraticCurveTo(10, 17, 4, h - 7)
                ctx.fill()
            } else if (iconKind === "copy") {
                ctx.lineWidth = 2.4
                ctx.strokeRect(5, 5, 14, 16)
                ctx.strokeRect(11, 10, 14, 16)
            } else if (iconKind === "save_media") {
                ctx.lineWidth = 2.6
                ctx.beginPath()
                ctx.moveTo(cx, 5)
                ctx.lineTo(cx, 19)
                ctx.moveTo(cx - 5.5, 14)
                ctx.lineTo(cx, 19.5)
                ctx.lineTo(cx + 5.5, 14)
                ctx.moveTo(5, 22)
                ctx.lineTo(5, 26)
                ctx.lineTo(w - 5, 26)
                ctx.lineTo(w - 5, 22)
                ctx.stroke()
            } else if (iconKind === "message_request") {
                ctx.lineWidth = 2.4
                ctx.strokeRect(4, 7, w - 8, h - 14)
                ctx.beginPath()
                ctx.moveTo(4, 7)
                ctx.lineTo(cx, cy + 2)
                ctx.lineTo(w - 4, 7)
                ctx.stroke()
            } else if (iconKind === "call") {
                ctx.lineWidth = 3.2
                ctx.beginPath()
                ctx.arc(cx + 6, cy + 6, 13, Math.PI * 1.05, Math.PI * 1.48)
                ctx.stroke()
                ctx.beginPath()
                ctx.arc(8, 10, 3.2, 0, Math.PI * 2)
                ctx.arc(22, 24, 3.2, 0, Math.PI * 2)
                ctx.fill()
            } else {
                // palette
                ctx.beginPath()
                ctx.arc(cx, cy, 11, 0.18 * Math.PI, 1.92 * Math.PI)
                ctx.lineTo(cx + 4, cy + 3)
                ctx.closePath()
                ctx.fill()
                ctx.fillStyle = "#FFFFFF"
                ctx.beginPath()
                ctx.arc(cx - 5, cy - 3, 1.6, 0, Math.PI * 2)
                ctx.arc(cx, cy - 6, 1.6, 0, Math.PI * 2)
                ctx.arc(cx + 5, cy - 3, 1.6, 0, Math.PI * 2)
                ctx.fill()
            }
        }
    }

    component PrivacyDropdownPill: Button {
        id: dropBtn
        property string settingKey: ""
        property string currentValue: "anyone"
        property var fallbackOptions: []

        readonly property var resolvedOptions: root.optionsFor(settingKey, fallbackOptions)
        readonly property string resolvedLabel: root.labelFor(settingKey, currentValue, fallbackOptions)

        Layout.preferredHeight: 36
        Layout.preferredWidth: Math.max(108, pillLbl.implicitWidth + 36)

        background: Rectangle {
            radius: 18
            color: root.pillBg
            border.width: 1
            border.color: isDark ? "#5A242D" : "#F8CFD4"
        }

        contentItem: Row {
            anchors.centerIn: parent
            spacing: 6
            Text {
                id: pillLbl
                text: dropBtn.resolvedLabel
                color: root.pillText
                font.pixelSize: 13
                font.bold: true
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text: "⌄"
                color: root.pillText
                font.pixelSize: 13
                font.bold: true
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        onClicked: optMenu.open()

        Menu {
            id: optMenu
            y: dropBtn.height + 4
            Repeater {
                model: dropBtn.resolvedOptions
                delegate: MenuItem {
                    text: modelData.label + (String(modelData.value).toLowerCase() === dropBtn.currentValue.toLowerCase() ? "  ✓" : "")
                    enabled: modelData.enabled !== false
                    onTriggered: telefam.updatePrivacySetting(dropBtn.settingKey, modelData.value)
                }
            }
        }
    }

    component PrivacyDropdownCard: Rectangle {
        property string title: ""
        property string subtitle: ""
        property string iconKind: ""
        property color iconColor: "#F50016"
        property string settingKey: ""
        property string currentValue: "anyone"
        property var fallbackOptions: []

        Layout.fillWidth: true
        Layout.preferredHeight: rowL.implicitHeight + 24
        radius: 16
        color: root.cardBg
        border.width: 1
        border.color: root.cardBorder

        RowLayout {
            id: rowL
            anchors.fill: parent
            anchors.margins: 14
            spacing: 12

            PrivacyRowIcon {
                iconKind: parent.parent.iconKind
                iconColor: parent.parent.iconColor
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text { text: parent.parent.parent.title; color: root.titleCol; font.pixelSize: 15; font.bold: true }
                Text {
                    Layout.fillWidth: true
                    text: parent.parent.parent.subtitle
                    color: root.subCol
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                }
            }

            PrivacyDropdownPill {
                settingKey: parent.parent.settingKey
                currentValue: parent.parent.currentValue
                fallbackOptions: parent.parent.fallbackOptions
            }
        }
    }

    component PrivacyToggleCard: Rectangle {
        id: tCard
        property string title: ""
        property string subtitle: ""
        property string iconKind: ""
        property color iconColor: "#0067F2"
        property string settingKey: ""
        property bool checkedValue: true

        Layout.fillWidth: true
        Layout.preferredHeight: tRow.implicitHeight + 24
        radius: 16
        color: root.cardBg
        border.width: 1
        border.color: root.cardBorder

        RowLayout {
            id: tRow
            anchors.fill: parent
            anchors.margins: 14
            spacing: 12

            PrivacyRowIcon {
                iconKind: tCard.iconKind
                iconColor: tCard.iconColor
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text { text: tCard.title; color: root.titleCol; font.pixelSize: 15; font.bold: true }
                Text {
                    Layout.fillWidth: true
                    text: tCard.subtitle
                    color: root.subCol
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                }
            }

            // Capsule switch matching Image 1
            Rectangle {
                Layout.preferredWidth: 54
                Layout.preferredHeight: 30
                radius: 15
                color: tCard.checkedValue ? "#E5000D" : (root.isDark ? "#394050" : "#D1D5DB")

                Behavior on color { ColorAnimation { duration: 150 } }

                Rectangle {
                    width: 24
                    height: 24
                    radius: 12
                    color: "#FFFFFF"
                    anchors.verticalCenter: parent.verticalCenter
                    x: tCard.checkedValue ? parent.width - width - 3 : 3
                    Behavior on x { NumberAnimation { duration: 150 } }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: telefam.updatePrivacySetting(tCard.settingKey, !tCard.checkedValue)
                }
            }
        }
    }
}
