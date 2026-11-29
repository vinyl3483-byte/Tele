import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: chatRoot
    clip: true

    readonly property var conv: telefam.selectedConversation || ({})
    readonly property string convId: conv.id || ""
    readonly property string peerId: conv.peer_user_id || ""
    readonly property string rawTitle: conv.title || "Telefam Chat"
    readonly property string peerDisplayName: peerId.length > 0 ? telefam.displayNameForUser(peerId, rawTitle) : rawTitle
    readonly property string peerAvatar: telefam.resolveMediaUrl(conv.peer_avatar_url || "")
    readonly property string effectiveThemeId: (conv.theme_id && String(conv.theme_id).length > 0) ? String(conv.theme_id) : telefam.activeChatThemeId
    readonly property string customBubbleColor: conv.bubble_color_hex || ""
    readonly property var themeSpec: telefam.chatThemeById(effectiveThemeId)
    readonly property var themePalette: telefam.isDarkTheme ? (themeSpec.dark || {}) : (themeSpec.light || {})
    readonly property bool allowForwardGlobal: ((telefam.privacySettings && telefam.privacySettings.forward_message) ? String(telefam.privacySettings.forward_message).toLowerCase() : "anyone") !== "nobody"
    readonly property bool canCopyMessages: ((telefam.privacySettings && telefam.privacySettings.copy_messages) ? String(telefam.privacySettings.copy_messages).toLowerCase() : "everyone") !== "nobody" && (conv.allow_copy !== false)
    readonly property bool allowReadReceipts: ((telefam.privacySettings && telefam.privacySettings.read_receipts !== undefined) ? Boolean(telefam.privacySettings.read_receipts) : true) && (conv.allow_read_receipts !== false)
    readonly property string pinnedMessageId: String(conv.pinned_message_id || "")
    readonly property string pinnedMessagePreview: String(conv.pinned_message_preview || "")
    readonly property string statusSubtitle: {
        if (telefam.selectedPeerTyping) return "typing..."
        if (conv.allow_online === false) return "last seen recently"
        if (conv.peer_online === true) return "online"
        return "last seen recently"
    }

    property bool stickerPickerOpen: false
    property var expandedMessageIds: ({})
    property string comingSoonFeature: ""
    property real pageTurnProgress: 0.0
    property var menuMessage: null
    property var deleteTargetMessage: null
    property var emojiPickerTargetMessage: null
    property var forwardSourceMessage: null
    property var selectedForwardConvIds: ({})
    property var activeSmartDetection: null
    property string copiedOtpCode: ""
    Timer {
        id: otpCopiedTimer
        interval: 1800
        onTriggered: chatRoot.copiedOtpCode = ""
    }
    readonly property var quickReactionEmojis: ["❤️", "👍", "👎", "🔥", "🥰", "👏", "😁"]
    readonly property var extendedReactionEmojis: [
        "❤️", "👍", "👎", "🔥", "🥰", "👏", "😁", "😂",
        "😮", "😢", "🎉", "🙏", "🤯", "🤔", "🥳", "😍",
        "💯", "⚡", "✨", "🫶", "🤝", "😎", "🤩", "😇"
    ]

    function canCopyMsg(m) {
        if (!m || !canCopyMessages) return false
        var k = m.kind || "text"
        return k === "text" && String(m.body || "").trim().length > 0
    }

    function canForwardMsg(m) {
        if (!m || !allowForwardGlobal || conv.allow_forward === false) return false
        if (Boolean(m.is_view_once) && Boolean(m.is_consumed)) return false
        return true
    }

    function canEditMsg(m) {
        if (!m) return false
        var myUid = String(telefam.myProfile.user_id || telefam.myProfile.id || "")
        var isMine = String(m.sender_id || "") === myUid
        return isMine && !Boolean(m.pending) && ((m.kind || "text") === "text")
    }

    function scrollToMessageById(targetId) {
        if (!targetId || targetId.length === 0) return
        var list = telefam.messages || []
        for (var i = 0; i < list.length; ++i) {
            if (String(list[i].id || "") === String(targetId)) {
                msgListView.positionViewAtIndex(i, ListView.Center)
                return
            }
        }
    }

    function groupedReactions(list) {
        if (!list || list.length === 0) return []
        var myUid = String(telefam.myProfile.user_id || telefam.myProfile.id || "")
        var map = {}
        var order = []
        for (var i = 0; i < list.length; ++i) {
            var em = String(list[i].emoji || "")
            if (!em) continue
            if (!map[em]) {
                map[em] = { emoji: em, count: 0, mine: false }
                order.push(em)
            }
            map[em].count += 1
            if (String(list[i].user_id || "") === myUid) map[em].mine = true
        }
        var out = []
        for (var j = 0; j < order.length; ++j) out.push(map[order[j]])
        return out
    }

    Connections {
        target: telefam
        function onMessageActionsChanged() {
            if (telefam.editingMessage && telefam.editingMessage.id) {
                composerInput.text = telefam.editingMessage.body || ""
                composerInput.forceActiveFocus()
            }
        }
    }

    onConvIdChanged: {
        stickerPickerOpen = false
        menuMessage = null
        deleteTargetMessage = null
        emojiPickerTargetMessage = null
        forwardSourceMessage = null
        activeSmartDetection = null
        copiedOtpCode = ""
        if (convId.length > 0) {
            pageTurnAnim.restart()
        }
    }

    NumberAnimation {
        id: pageTurnAnim
        target: chatRoot
        property: "pageTurnProgress"
        from: 0.35
        to: 0.0
        duration: 320
        easing.type: Easing.OutCubic
    }

    transform: Rotation {
        origin.x: 0
        origin.y: chatRoot.height * 0.5
        axis { x: 0; y: 1; z: 0 }
        angle: -chatRoot.pageTurnProgress * 32.0
    }

    // Full-bleed Telegram-inspired doodle wallpaper
    ChatThemeCanvas {
        anchors.fill: parent
        themeSpec: chatRoot.themeSpec
        isDark: telefam.isDarkTheme
        compactPreview: false
    }

    // Empty chat screen when no conversation is picked yet
    ColumnLayout {
        visible: chatRoot.convId.length === 0
        anchors.centerIn: parent
        spacing: 12

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            width: 240
            height: 256
            radius: 24
            color: telefam.isDarkTheme ? "#CC1B2430" : "#DEFFFFFF"
            border.width: 1
            border.color: telefam.isDarkTheme ? "#26FFFFFF" : "#18000000"

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 8
                width: 204
                Text {
                    Layout.fillWidth: true
                    text: "Select a conversation"
                    color: telefam.isDarkTheme ? "#FFFFFF" : "#111827"
                    font.bold: true
                    font.pixelSize: 15
                    horizontalAlignment: Text.AlignHCenter
                }
                Text {
                    Layout.fillWidth: true
                    text: "End-to-end encrypted with Signal Protocol & compressed storage."
                    color: telefam.isDarkTheme ? "#CBD5E1" : "#475569"
                    font.pixelSize: 12
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                }
                AnimatedStickerCanvas {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 118
                    Layout.preferredHeight: 118
                    animPreset: "pigeon_wave"
                    running: parent.visible
                }
            }
        }
    }

    // Active Chat Thread
    Item {
        visible: chatRoot.convId.length > 0
        anchors.fill: parent

        // Top Floating Pills Bar
        RowLayout {
            id: topPillBar
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 12
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 10
            z: 6

            // Left circular < Back button (book page-turn exit)
            Button {
                Layout.preferredWidth: 44
                Layout.preferredHeight: 44
                hoverEnabled: true
                background: Rectangle {
                    radius: 22
                    color: telefam.isDarkTheme ? "#CC222B36" : "#EBFFFFFF"
                    border.width: 1
                    border.color: telefam.isDarkTheme ? "#1FFFFFFF" : "#18000000"
                }
                contentItem: Image {
                    anchors.centerIn: parent
                    source: telefam.isDarkTheme ? "qrc:/telefam/icons/ic_back_white.svg" : "qrc:/telefam/icons/ic_back_white.svg"
                    sourceSize.width: 18
                    sourceSize.height: 18
                    opacity: telefam.isDarkTheme ? 1.0 : 0.75
                }
                onClicked: telefam.selectConversation("")
            }

            // Center Peer Pill (tap opens Other Profile with page-turn effect)
            Rectangle {
                Layout.fillWidth: true
                Layout.maximumWidth: 460
                Layout.preferredHeight: 48
                radius: 24
                color: telefam.isDarkTheme ? "#CC222B36" : "#EBFFFFFF"
                border.width: 1
                border.color: telefam.isDarkTheme ? "#1FFFFFFF" : "#18000000"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 14
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        radius: 18
                        color: "#3BA3EC"
                        clip: true
                        Image {
                            visible: chatRoot.peerAvatar.length > 0
                            anchors.fill: parent
                            source: chatRoot.peerAvatar
                            fillMode: Image.PreserveAspectCrop
                        }
                        Text {
                            visible: chatRoot.peerAvatar.length === 0
                            anchors.centerIn: parent
                            text: chatRoot.peerDisplayName.slice(0, 2).toUpperCase()
                            color: "#FFFFFF"
                            font.bold: true
                            font.pixelSize: 13
                        }
                    }

                    Column {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            width: parent.width
                            text: chatRoot.peerDisplayName
                            color: telefam.isDarkTheme ? "#FFFFFF" : "#111827"
                            font.bold: true
                            font.pixelSize: 14
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            text: chatRoot.statusSubtitle
                            color: telefam.selectedPeerTyping ? "#49B6FF" : (telefam.isDarkTheme ? "#9EB0C4" : "#64748B")
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (chatRoot.peerId.length > 0) {
                            telefam.openUserProfile(chatRoot.peerId)
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }

            // Right Capsule Pill: Call (Coming Soon) + 3-dots menu
            Rectangle {
                Layout.preferredHeight: 44
                Layout.preferredWidth: 92
                radius: 22
                color: telefam.isDarkTheme ? "#CC222B36" : "#EBFFFFFF"
                border.width: 1
                border.color: telefam.isDarkTheme ? "#1FFFFFFF" : "#18000000"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    spacing: 2

                    Button {
                        Layout.preferredWidth: 38
                        Layout.preferredHeight: 38
                        flat: true
                        contentItem: Text {
                            text: "📞"
                            font.pixelSize: 16
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        onClicked: {
                            chatRoot.comingSoonFeature = "Voice & Video Calls"
                            comingSoonChatDialog.open()
                        }
                    }

                    Button {
                        id: chatMoreBtn
                        Layout.preferredWidth: 38
                        Layout.preferredHeight: 38
                        flat: true
                        contentItem: Image {
                            anchors.centerIn: parent
                            source: "qrc:/telefam/icons/ic_more.svg"
                            sourceSize.width: 18
                            sourceSize.height: 18
                        }
                        onClicked: chatMenu.open()

                        Menu {
                            id: chatMenu
                            y: chatMoreBtn.height + 6
                            MenuItem {
                                text: "View Media, Links & Docs"
                                onTriggered: {
                                    telefam.loadMediaLinksDocs("image")
                                    mediaDocsDialog.open()
                                }
                            }
                            MenuItem {
                                text: "Change Theme & Bubble Colors"
                                onTriggered: chatThemeDialog.open()
                            }
                            MenuItem {
                                text: "View Safety Number"
                                onTriggered: safetyNumberDialog.open()
                            }
                            MenuItem {
                                text: "Flag Screenshot Test"
                                onTriggered: telefam.flagScreenshotAttempt()
                            }
                            MenuSeparator {}
                            MenuItem {
                                text: conv.is_blocked ? "Unblock User" : "Block User"
                                enabled: chatRoot.peerId.length > 0
                                onTriggered: telefam.toggleBlockSelectedChatPeer()
                            }
                            MenuItem {
                                text: "Report User"
                                enabled: chatRoot.peerId.length > 0
                                onTriggered: {
                                    telefam.openUserProfile(chatRoot.peerId)
                                    telefam.openOtherReport()
                                }
                            }
                        }
                    }
                }
            }
        }

        // Clean Screenshot Flagged Banner (no noisy words)
        Rectangle {
            visible: telefam.screenshotFlaggedNotice.length > 0 || telefam.chatScreenshotBlocked
            anchors.top: topPillBar.bottom
            anchors.topMargin: 8
            anchors.horizontalCenter: parent.horizontalCenter
            height: 28
            width: flagLbl.implicitWidth + 24
            radius: 14
            color: telefam.isDarkTheme ? "#CC1B2430" : "#E6FFFFFF"
            border.width: 1
            border.color: telefam.screenshotFlaggedNotice.length > 0 ? "#EF4444" : "#3394A3B8"
            z: 5
            Text {
                id: flagLbl
                anchors.centerIn: parent
                text: telefam.screenshotFlaggedNotice.length > 0
                      ? telefam.screenshotFlaggedNotice
                      : "Screenshots restricted by privacy settings"
                color: telefam.screenshotFlaggedNotice.length > 0 ? "#F87171" : (telefam.isDarkTheme ? "#CBD5E1" : "#334155")
                font.pixelSize: 11
                font.bold: true
            }
        }

        // Pinned Message Banner
        Rectangle {
            id: pinnedBanner
            visible: chatRoot.pinnedMessageId.length > 0
            anchors.top: topPillBar.bottom
            anchors.topMargin: 8
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            height: visible ? 44 : 0
            radius: 12
            color: "#EB232E3C"
            border.width: 1
            border.color: "#29FFFFFF"
            z: 5

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 8
                spacing: 10

                Rectangle {
                    Layout.preferredWidth: 3
                    Layout.preferredHeight: 26
                    radius: 1.5
                    color: "#38A3F1"
                }

                Column {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        text: "Pinned Message"
                        color: "#60A5FA"
                        font.bold: true
                        font.pixelSize: 11
                    }
                    Text {
                        width: parent.width
                        text: chatRoot.pinnedMessagePreview.length > 0 ? chatRoot.pinnedMessagePreview : "Pinned message"
                        color: "#FFFFFF"
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                }

                Button {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    flat: true
                    contentItem: Text {
                        text: "✕"
                        color: "#CBD5E1"
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: telefam.pinOrUnpinMessage(chatRoot.convId, ({}))
                }
            }

            MouseArea {
                anchors.fill: parent
                anchors.rightMargin: 38
                cursorShape: Qt.PointingHandCursor
                onClicked: chatRoot.scrollToMessageById(chatRoot.pinnedMessageId)
            }
        }

        // Empty Conversation Card with Waving Pigeon Greeting Sticker
        Rectangle {
            visible: telefam.messages.length === 0
            anchors.centerIn: parent
            width: 248
            height: 266
            radius: 22
            color: telefam.isDarkTheme ? "#B81D2733" : "#DEFFFFFF"
            border.width: 1
            border.color: telefam.isDarkTheme ? "#1FFFFFFF" : "#18000000"
            z: 2

            ColumnLayout {
                anchors.centerIn: parent
                width: 210
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: "No messages here yet..."
                    color: telefam.isDarkTheme ? "#FFFFFF" : "#111827"
                    font.bold: true
                    font.pixelSize: 15
                    horizontalAlignment: Text.AlignHCenter
                }
                Text {
                    Layout.fillWidth: true
                    text: "Send a message or tap the greeting below."
                    color: telefam.isDarkTheme ? "#DCE6F2" : "#334155"
                    font.pixelSize: 13
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                }
                AnimatedStickerCanvas {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 126
                    Layout.preferredHeight: 126
                    animPreset: "pigeon_wave"
                    running: parent.visible
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: telefam.sendStickerMessage({
                            id: "pigeon_wave",
                            kind: "sticker",
                            title: "Hello!",
                            subtitle: "Waving pigeon greeting",
                            emoji: "🕊️",
                            anim_preset: "pigeon_wave",
                            primary_color: "#4C9EEB",
                            secondary_color: "#8B3DFF",
                            accent_color: "#16A34A"
                        })
                    }
                }
            }
        }

        // Lazy Paginated Message List
        ListView {
            id: msgListView
            anchors.top: pinnedBanner.visible ? pinnedBanner.bottom : topPillBar.bottom
            anchors.bottom: composerContextBanner.visible ? composerContextBanner.top : bottomComposerArea.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 10
            anchors.bottomMargin: 8
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            clip: true
            spacing: 8
            model: telefam.messages

            onCountChanged: {
                Qt.callLater(function() {
                    if (!telefam.loadingOlderMessages && count > 0) {
                        positionViewAtEnd()
                    }
                })
            }

            header: Item {
                width: msgListView.width
                height: telefam.hasMoreMessages ? 40 : 6
                Button {
                    visible: telefam.hasMoreMessages
                    anchors.centerIn: parent
                    height: 30
                    text: telefam.loadingOlderMessages ? "Loading..." : "Load older messages"
                    enabled: !telefam.loadingOlderMessages
                    onClicked: telefam.loadOlderMessages()
                }
            }

            delegate: Item {
                id: msgRow
                width: msgListView.width
                height: bubbleStack.height

                readonly property bool isOutgoing: Boolean(modelData.pending) || (String(modelData.sender_id || "") === String(telefam.myProfile.user_id || telefam.myProfile.id || ""))
                readonly property string msgKind: modelData.kind || "text"
                readonly property string bodyText: modelData.body || ""
                readonly property bool isLongText: msgKind === "text" && bodyText.length > 220
                readonly property bool isExpanded: Boolean(chatRoot.expandedMessageIds[modelData.id])
                readonly property string displayedText: (isLongText && !isExpanded) ? (bodyText.slice(0, 220) + "...") : bodyText
                readonly property color outStart: chatRoot.customBubbleColor.length > 0 ? chatRoot.customBubbleColor : (chatRoot.themePalette.outgoingStart || "#2995EE")
                readonly property color outEnd: chatRoot.customBubbleColor.length > 0 ? Qt.darker(chatRoot.customBubbleColor, 1.15) : (chatRoot.themePalette.outgoingEnd || "#1E78C8")
                readonly property color inBg: chatRoot.themePalette.incomingBubble || (telefam.isDarkTheme ? "#202D3A" : "#FFFFFF")
                readonly property var reactionGroups: chatRoot.groupedReactions(modelData.reactions)
                property real swipeDx: 0.0

                // Swipe-to-reply indicator icon
                Rectangle {
                    visible: Math.abs(msgRow.swipeDx) > 8
                    anchors.verticalCenter: bubbleStack.verticalCenter
                    anchors.right: isOutgoing ? parent.right : undefined
                    anchors.left: isOutgoing ? undefined : parent.left
                    anchors.rightMargin: 6
                    anchors.leftMargin: 6
                    width: 28
                    height: 28
                    radius: 14
                    color: "#E6232E3C"
                    opacity: Math.min(1.0, Math.abs(msgRow.swipeDx) / 56.0)
                    Text {
                        anchors.centerIn: parent
                        text: "↩"
                        color: "#FFFFFF"
                        font.bold: true
                        font.pixelSize: 13
                    }
                }

                Column {
                    id: bubbleStack
                    anchors.right: isOutgoing ? parent.right : undefined
                    anchors.left: isOutgoing ? undefined : parent.left
                    width: (msgKind === "sticker" || msgKind === "gif" || msgKind === "clip")
                           ? 148
                           : Math.min(parent.width * 0.72, 460)
                    spacing: 4
                    transform: Translate { x: msgRow.swipeDx }

                    Item {
                        id: bubbleItem
                        width: parent.width
                        height: (msgKind === "sticker" || msgKind === "gif" || msgKind === "clip")
                                ? (innerBubbleCol.implicitHeight + 8)
                                : (innerBubbleCol.implicitHeight + 18)

                        Rectangle {
                            visible: msgKind !== "sticker" && msgKind !== "gif" && msgKind !== "clip"
                            anchors.fill: parent
                            radius: 17
                            color: isOutgoing ? outStart : inBg
                            gradient: isOutgoing ? msgOutGrad : null
                            Gradient {
                                id: msgOutGrad
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: outStart }
                                GradientStop { position: 1.0; color: outEnd }
                            }
                        }

                        // Right-click, Press-and-Hold, and Horizontal Swipe-to-Reply handler
                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            property real startX: 0
                            property bool draggingSwipe: false
                            onPressed: function(mouse) {
                                if (mouse.button === Qt.RightButton) {
                                    chatRoot.menuMessage = modelData
                                    return
                                }
                                startX = mouse.x
                                draggingSwipe = false
                            }
                            onPositionChanged: function(mouse) {
                                if (!(mouse.buttons & Qt.LeftButton)) return
                                var rawDx = mouse.x - startX
                                if (Math.abs(rawDx) > 10) draggingSwipe = true
                                if (draggingSwipe) {
                                    msgRow.swipeDx = isOutgoing
                                        ? Math.max(-72, Math.min(0, rawDx))
                                        : Math.min(72, Math.max(0, rawDx))
                                }
                            }
                            onReleased: {
                                if (Math.abs(msgRow.swipeDx) >= 52) {
                                    telefam.startReplyToMessage(modelData)
                                }
                                msgRow.swipeDx = 0
                                draggingSwipe = false
                            }
                            onCanceled: {
                                msgRow.swipeDx = 0
                                draggingSwipe = false
                            }
                            onPressAndHold: {
                                if (!draggingSwipe) {
                                    chatRoot.menuMessage = modelData
                                }
                            }
                        }

                        ColumnLayout {
                            id: innerBubbleCol
                            anchors.fill: parent
                            anchors.margins: (msgKind === "sticker" || msgKind === "gif" || msgKind === "clip") ? 2 : 10
                            spacing: 4
                            readonly property var smartEntities: (msgKind === "text" && msgRow.displayedText.length > 0)
                                                                 ? telefam.detectSmartEntities(msgRow.displayedText)
                                                                 : []
                            readonly property var otpEntities: {
                                var list = []
                                for (var i = 0; i < smartEntities.length; ++i) {
                                    if (smartEntities[i].type === "otp") list.push(smartEntities[i])
                                }
                                return list
                            }

                            // Forwarded tag
                            Text {
                                visible: Boolean(modelData.is_forwarded)
                                text: "↪ Forwarded"
                                font.pixelSize: 10
                                font.bold: true
                                color: isOutgoing ? "#E0F2FE" : "#60A5FA"
                            }

                            // Quoted reply block (tap scrolls to original message)
                            Rectangle {
                                visible: String(modelData.reply_to_message_id || "").length > 0
                                Layout.fillWidth: true
                                implicitHeight: replyBlockCol.implicitHeight + 8
                                radius: 8
                                color: isOutgoing ? "#29000000" : "#14FFFFFF"
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: chatRoot.scrollToMessageById(modelData.reply_to_message_id)
                                }
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 4
                                    spacing: 6
                                    Rectangle {
                                        Layout.preferredWidth: 3
                                        Layout.fillHeight: true
                                        radius: 1.5
                                        color: isOutgoing ? "#FFFFFF" : "#38A3F1"
                                    }
                                    Column {
                                        id: replyBlockCol
                                        Layout.fillWidth: true
                                        spacing: 1
                                        Text {
                                            width: parent.width
                                            text: String(modelData.reply_to_sender_name || "Reply")
                                            color: isOutgoing ? "#FFFFFF" : "#60A5FA"
                                            font.bold: true
                                            font.pixelSize: 10
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            width: parent.width
                                            text: String(modelData.reply_to_preview || "Message")
                                            color: isOutgoing ? "#E0F2FE" : "#94A3B8"
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }

                            // Autoplay transparent sticker
                            AnimatedStickerCanvas {
                                visible: msgKind === "sticker" || msgKind === "gif" || msgKind === "clip"
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 126
                                Layout.preferredHeight: 126
                                animPreset: modelData.anim_preset || "pigeon_wave"
                                emoji: modelData.sticker_emoji || "✨"
                                primaryColor: modelData.primary_color || "#4C9EEB"
                                secondaryColor: modelData.secondary_color || "#8B3DFF"
                                accentColor: modelData.accent_color || "#22C55E"
                                running: chatRoot.visible
                            }

                            // Voice Note Pill (supports View-Once icon + countdown, receiver-only open)
                            RowLayout {
                                visible: msgKind === "voice"
                                Layout.fillWidth: true
                                spacing: 10

                                Button {
                                    Layout.preferredWidth: 38
                                    Layout.preferredHeight: 38
                                    enabled: !modelData.is_consumed
                                    background: Rectangle {
                                        radius: 19
                                        color: modelData.is_consumed ? "#64748B" : (isOutgoing ? "#33FFFFFF" : "#2995EE")
                                    }
                                    contentItem: Text {
                                        text: (telefam.playingVoiceMessageId === modelData.id) ? "⏸" : "▶"
                                        color: "#FFFFFF"
                                        font.bold: true
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                    onClicked: telefam.playMessageVoice(
                                        modelData.id || "",
                                        isOutgoing,
                                        Boolean(modelData.is_view_once),
                                        Number(modelData.view_once_timer_sec || 10)
                                    )
                                }

                                Column {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        text: modelData.is_consumed
                                              ? "Voice note removed"
                                              : (modelData.is_view_once ? "View-Once Voice Note" : "Voice message")
                                        color: isOutgoing ? "#FFFFFF" : (chatRoot.themePalette.incomingText || "#111827")
                                        font.bold: true
                                        font.pixelSize: 13
                                    }
                                    Text {
                                        text: {
                                            if (modelData.is_consumed) return "Listened & deleted"
                                            if (telefam.playingVoiceMessageId === modelData.id && modelData.is_view_once) {
                                                return "Auto-removes in " + telefam.activeViewOnceRemainingSec + "s"
                                            }
                                            var sec = Math.max(1, Math.round(Number(modelData.duration_ms || 2000) / 1000))
                                            return modelData.is_view_once
                                                   ? ("Tap ① to listen (" + sec + "s • " + Number(modelData.view_once_timer_sec || 10) + "s timer)")
                                                   : (sec + "s compressed audio")
                                        }
                                        color: isOutgoing ? "#D7ECFF" : "#64748B"
                                        font.pixelSize: 11
                                    }
                                }

                                Rectangle {
                                    visible: Boolean(modelData.is_view_once) && !modelData.is_consumed
                                    Layout.preferredWidth: 26
                                    Layout.preferredHeight: 26
                                    radius: 13
                                    color: "transparent"
                                    border.width: 2
                                    border.color: isOutgoing ? "#FFFFFF" : "#2995EE"
                                    Text {
                                        anchors.centerIn: parent
                                        text: "1"
                                        color: isOutgoing ? "#FFFFFF" : "#2995EE"
                                        font.bold: true
                                        font.pixelSize: 12
                                    }
                                }
                            }

                            // Text message with Smart Message Detection + Read More / Read Less
                            Text {
                                id: msgRichText
                                visible: msgKind !== "sticker" && msgKind !== "gif" && msgKind !== "clip" && msgKind !== "voice"
                                Layout.fillWidth: true
                                textFormat: Text.RichText
                                text: telefam.formatMessageRichText(
                                    msgRow.displayedText,
                                    isOutgoing ? "#E0F2FE" : "#2563EB",
                                    isOutgoing ? "#33FFFFFF" : "#2438A3F1"
                                )
                                color: isOutgoing ? (chatRoot.themePalette.outgoingText || "#FFFFFF") : (chatRoot.themePalette.incomingText || "#111827")
                                font.pixelSize: 14
                                wrapMode: Text.Wrap
                                linkColor: isOutgoing ? "#E0F2FE" : "#2563EB"
                                HoverHandler {
                                    cursorShape: msgRichText.hoveredLink.length > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                                }
                                onLinkActivated: function(href) {
                                    var entity = telefam.smartEntityAtLink(msgRow.displayedText, href)
                                    if (!entity || !entity.type) return
                                    if (entity.type === "otp") {
                                        var code = String(entity.normalizedValue || entity.originalText || "")
                                        telefam.copyToClipboard(code, "Code copied")
                                        chatRoot.copiedOtpCode = code
                                        otpCopiedTimer.restart()
                                    } else if (entity.type === "url") {
                                        if (entity.isSuspicious) {
                                            chatRoot.activeSmartDetection = entity
                                        } else {
                                            telefam.openInAppBrowser(String(entity.normalizedValue || entity.originalText || ""))
                                        }
                                    } else {
                                        chatRoot.activeSmartDetection = entity
                                    }
                                }
                            }
                            Flow {
                                visible: innerBubbleCol.otpEntities.length > 0
                                Layout.fillWidth: true
                                spacing: 6
                                Repeater {
                                    model: innerBubbleCol.otpEntities
                                    delegate: Rectangle {
                                        readonly property string codeVal: String(modelData.normalizedValue || modelData.originalText || "")
                                        readonly property bool isCopied: chatRoot.copiedOtpCode === codeVal
                                        width: otpRow.implicitWidth + 16
                                        height: 26
                                        radius: 13
                                        color: isCopied ? "#22C55E" : (isOutgoing ? "#38FFFFFF" : "#1E38A3F1")
                                        border.width: 1
                                        border.color: isCopied ? "#22C55E" : (isOutgoing ? "#55FFFFFF" : "#4438A3F1")
                                        Row {
                                            id: otpRow
                                            anchors.centerIn: parent
                                            spacing: 5
                                            Text {
                                                text: isCopied ? "✓" : "📋"
                                                font.pixelSize: 11
                                                color: isCopied ? "#FFFFFF" : (isOutgoing ? "#FFFFFF" : "#2563EB")
                                            }
                                            Text {
                                                text: isCopied ? "Code copied" : ("Copy " + codeVal)
                                                font.pixelSize: 11
                                                font.bold: true
                                                color: isCopied ? "#FFFFFF" : (isOutgoing ? "#FFFFFF" : "#2563EB")
                                            }
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                telefam.copyToClipboard(codeVal, "Code copied")
                                                chatRoot.copiedOtpCode = codeVal
                                                otpCopiedTimer.restart()
                                            }
                                        }
                                    }
                                }
                            }
                            Text {
                                visible: msgRow.isLongText
                                text: msgRow.isExpanded ? "Read less" : "Read more"
                                color: isOutgoing ? "#E0F2FE" : "#2995EE"
                                font.bold: true
                                font.pixelSize: 12
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var copy = Object.assign({}, chatRoot.expandedMessageIds)
                                        copy[modelData.id] = !msgRow.isExpanded
                                        chatRoot.expandedMessageIds = copy
                                    }
                                }
                            }

                            // Meta footer: edited badge + quick menu trigger + 4 delivery status indicators
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    visible: Boolean(modelData.is_edited)
                                    text: "edited"
                                    font.pixelSize: 10
                                    color: isOutgoing ? "#D7ECFF" : "#94A3B8"
                                }

                                Text {
                                    text: "•••"
                                    font.pixelSize: 10
                                    color: isOutgoing ? "#B8DEFF" : "#94A3B8"
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: chatRoot.menuMessage = modelData
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                // Outgoing Status Icons
                                Item {
                                    visible: isOutgoing
                                    Layout.preferredWidth: 18
                                    Layout.preferredHeight: 16

                                    Text {
                                        visible: (modelData.delivery_status || "sent") === "sending" || Boolean(modelData.pending)
                                        anchors.centerIn: parent
                                        text: "🕒"
                                        font.pixelSize: 11
                                        SequentialAnimation on opacity {
                                            running: visible
                                            loops: Animation.Infinite
                                            NumberAnimation { to: 0.35; duration: 450 }
                                            NumberAnimation { to: 1.0; duration: 450 }
                                        }
                                    }

                                    Text {
                                        visible: !Boolean(modelData.pending) && (modelData.delivery_status === "sent" || (modelData.delivery_status === "seen" && !chatRoot.allowReadReceipts))
                                        anchors.centerIn: parent
                                        text: "✓"
                                        color: (msgKind === "sticker" || msgKind === "gif" || msgKind === "clip") ? "#94A3B8" : "#E2F1FF"
                                        font.bold: true
                                        font.pixelSize: 12
                                    }

                                    Rectangle {
                                        visible: !Boolean(modelData.pending) && modelData.delivery_status === "delivered"
                                        anchors.centerIn: parent
                                        width: 15
                                        height: 15
                                        radius: 7.5
                                        color: "#EF4444"
                                        Text {
                                            anchors.centerIn: parent
                                            text: "✓"
                                            color: "#FFFFFF"
                                            font.bold: true
                                            font.pixelSize: 10
                                        }
                                    }

                                    Rectangle {
                                        visible: !Boolean(modelData.pending) && modelData.delivery_status === "seen" && chatRoot.allowReadReceipts
                                        anchors.centerIn: parent
                                        width: 16
                                        height: 16
                                        radius: 8
                                        color: "#3BA3EC"
                                        clip: true
                                        Image {
                                            visible: chatRoot.peerAvatar.length > 0
                                            anchors.fill: parent
                                            source: chatRoot.peerAvatar
                                            fillMode: Image.PreserveAspectCrop
                                        }
                                        Text {
                                            visible: chatRoot.peerAvatar.length === 0
                                            anchors.centerIn: parent
                                            text: chatRoot.peerDisplayName.slice(0, 1).toUpperCase()
                                            color: "#FFFFFF"
                                            font.bold: true
                                            font.pixelSize: 9
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Clickable Reaction Pills Row
                    Flow {
                        visible: msgRow.reactionGroups.length > 0
                        width: parent.width
                        spacing: 5
                        layoutDirection: isOutgoing ? Qt.RightToLeft : Qt.LeftToRight
                        Repeater {
                            model: msgRow.reactionGroups
                            delegate: Rectangle {
                                height: 24
                                width: rRow.implicitWidth + 14
                                radius: 12
                                color: modelData.mine ? "#E638A3F1" : "#E6232E3C"
                                border.width: 1
                                border.color: modelData.mine ? "#88FFFFFF" : "#26FFFFFF"
                                Row {
                                    id: rRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Text { text: modelData.emoji; font.pixelSize: 12 }
                                    Text {
                                        visible: modelData.count > 1
                                        text: String(modelData.count)
                                        color: "#FFFFFF"
                                        font.bold: true
                                        font.pixelSize: 11
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: telefam.toggleMessageReaction(msgRow.modelData.id || "", modelData.emoji)
                                }
                            }
                        }
                    }
                }
            }
        }

        // Sticker / GIF / Clip Bottom Sheet
        StickerPickerSheet {
            visible: chatRoot.stickerPickerOpen
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: bottomComposerArea.top
            anchors.margins: 14
            height: 310
            z: 8
            onCloseRequested: chatRoot.stickerPickerOpen = false
            onStickerChosen: function(stickerObj) {
                telefam.sendStickerMessage(stickerObj)
                chatRoot.stickerPickerOpen = false
            }
        }

        // Voice Recording Preview Bar (Tap to record -> Tap to pause & preview -> View-Once timer + Send)
        Rectangle {
            id: voicePreviewBar
            visible: telefam.isRecordingVoice
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: bottomComposerArea.top
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            anchors.bottomMargin: 8
            height: 54
            radius: 27
            color: telefam.isDarkTheme ? "#E61B232E" : "#F5FFFFFF"
            border.width: 1
            border.color: telefam.isDarkTheme ? "#2B3442" : "#CBD5E1"
            z: 7

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 10

                Button {
                    text: "✕"
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    flat: true
                    onClicked: telefam.cancelVoiceRecording()
                }

                Rectangle {
                    width: 10
                    height: 10
                    radius: 5
                    color: telefam.isPausedVoicePreview ? "#F59E0B" : "#EF4444"
                }

                Text {
                    text: (telefam.isPausedVoicePreview ? "Paused • " : "Recording • ") + Math.floor(telefam.voiceRecordingMs / 1000) + "s"
                    color: telefam.isDarkTheme ? "#FFFFFF" : "#111827"
                    font.bold: true
                    font.pixelSize: 13
                }

                Item { Layout.fillWidth: true }

                Button {
                    visible: telefam.isPausedVoicePreview
                    text: "▶ Preview"
                    Layout.preferredHeight: 32
                    onClicked: telefam.toggleVoicePreviewPlay()
                }

                Button {
                    Layout.preferredHeight: 32
                    background: Rectangle {
                        radius: 16
                        color: telefam.voiceViewOnce ? "#2995EE" : (telefam.isDarkTheme ? "#26303D" : "#E2E8F0")
                    }
                    contentItem: Text {
                        text: telefam.voiceViewOnce ? ("① " + telefam.voiceViewOnceTimerSec + "s") : "① Once"
                        color: telefam.voiceViewOnce ? "#FFFFFF" : (telefam.isDarkTheme ? "#CBD5E1" : "#334155")
                        font.bold: true
                        font.pixelSize: 11
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: telefam.setVoiceViewOnce(!telefam.voiceViewOnce)
                }

                ComboBox {
                    visible: telefam.voiceViewOnce
                    Layout.preferredWidth: 74
                    Layout.preferredHeight: 32
                    model: [5, 10, 15, 30]
                    currentIndex: Math.max(0, model.indexOf(telefam.voiceViewOnceTimerSec))
                    onActivated: telefam.setVoiceViewOnceTimerSec(model[currentIndex])
                }

                Button {
                    Layout.preferredHeight: 34
                    background: Rectangle { radius: 17; color: "#2995EE" }
                    contentItem: Text {
                        text: "Send"
                        color: "#FFFFFF"
                        font.bold: true
                        font.pixelSize: 12
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: telefam.sendRecordedVoiceNote()
                }
            }
        }

        // Composer Context Strip (Reply or Edit)
        Rectangle {
            id: composerContextBanner
            visible: Boolean((telefam.replyingToMessage && telefam.replyingToMessage.id) || (telefam.editingMessage && telefam.editingMessage.id))
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: bottomComposerArea.top
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            anchors.bottomMargin: 6
            height: visible ? 44 : 0
            radius: 12
            color: "#EB232E3C"
            border.width: 1
            border.color: "#29FFFFFF"
            z: 6

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 8
                spacing: 10

                Rectangle {
                    Layout.preferredWidth: 3
                    Layout.preferredHeight: 26
                    radius: 1.5
                    color: "#38A3F1"
                }

                Column {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        text: (telefam.editingMessage && telefam.editingMessage.id)
                              ? "Edit message"
                              : ("Replying to " + telefam.replyingToSenderName)
                        color: "#60A5FA"
                        font.bold: true
                        font.pixelSize: 11
                    }
                    Text {
                        width: parent.width
                        text: (telefam.editingMessage && telefam.editingMessage.id)
                              ? String(telefam.editingMessage.body || "")
                              : String((telefam.replyingToMessage && (telefam.replyingToMessage.preview_text || telefam.replyingToMessage.body)) || "Message")
                        color: "#FFFFFF"
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                }

                Button {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    flat: true
                    contentItem: Text {
                        text: "✕"
                        color: "#CBD5E1"
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: {
                        if (telefam.editingMessage && telefam.editingMessage.id) {
                            telefam.cancelEditMessage()
                            composerInput.text = ""
                        } else {
                            telefam.cancelReplyMessage()
                        }
                    }
                }
            }
        }

        // Bottom Floating Capsule Bar matching screenshot
        Item {
            id: bottomComposerArea
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            anchors.bottomMargin: 14
            height: 52
            z: 6

            RowLayout {
                anchors.fill: parent
                spacing: 8

                // Main capsule pill: 😊 + Message input + 🎁 + 📎
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 50
                    radius: 25
                    color: telefam.isDarkTheme ? "#CC222B36" : "#EBFFFFFF"
                    border.width: 1
                    border.color: telefam.isDarkTheme ? "#1FFFFFFF" : "#18000000"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 10
                        spacing: 4

                        Button {
                            Layout.preferredWidth: 38
                            Layout.preferredHeight: 38
                            flat: true
                            contentItem: Text {
                                text: "😊"
                                font.pixelSize: 20
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            onClicked: {
                                chatRoot.stickerPickerOpen = !chatRoot.stickerPickerOpen
                                if (chatRoot.stickerPickerOpen && telefam.stickerItems.length === 0) {
                                    telefam.loadStickers(true)
                                }
                            }
                        }

                        TextField {
                            id: composerInput
                            Layout.fillWidth: true
                            placeholderText: "Message"
                            placeholderTextColor: telefam.isDarkTheme ? "#8B9BAE" : "#64748B"
                            color: telefam.isDarkTheme ? "#FFFFFF" : "#111827"
                            font.pixelSize: 15
                            background: Item {}
                            onTextEdited: telefam.sendTypingIndicator(text.length > 0)
                            onAccepted: {
                                if (text.trim().length > 0) {
                                    telefam.sendE2EEMessage(text, "text")
                                    text = ""
                                    telefam.sendTypingIndicator(false)
                                }
                            }
                        }

                        Button {
                            Layout.preferredWidth: 36
                            Layout.preferredHeight: 36
                            flat: true
                            contentItem: Text {
                                text: "🎁"
                                font.pixelSize: 18
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            onClicked: {
                                chatRoot.comingSoonFeature = "Chat Gifts"
                                comingSoonChatDialog.open()
                            }
                        }

                        Button {
                            Layout.preferredWidth: 36
                            Layout.preferredHeight: 36
                            flat: true
                            contentItem: Text {
                                text: "📎"
                                font.pixelSize: 18
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            onClicked: {
                                chatRoot.comingSoonFeature = "File Attachments"
                                comingSoonChatDialog.open()
                            }
                        }
                    }
                }

                // Right circular Mic / Send button
                Button {
                    Layout.preferredWidth: 50
                    Layout.preferredHeight: 50
                    background: Rectangle {
                        radius: 25
                        color: telefam.isRecordingVoice ? "#EF4444" : "#35A0EA"
                    }
                    contentItem: Text {
                        text: composerInput.text.trim().length > 0 ? "➤" : (telefam.isRecordingVoice ? (telefam.isPausedVoicePreview ? "▶" : "⏸") : "🎤")
                        color: "#FFFFFF"
                        font.pixelSize: 19
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: {
                        if (composerInput.text.trim().length > 0) {
                            telefam.sendE2EEMessage(composerInput.text, "text")
                            composerInput.text = ""
                            telefam.sendTypingIndicator(false)
                        } else {
                            telefam.toggleVoiceRecording()
                        }
                    }
                }
            }
        }

        // Telegram-Style Dark Floating Long-Press / Right-Click Action Overlay
        Rectangle {
            visible: chatRoot.menuMessage !== null
            anchors.fill: parent
            color: "#8C000000"
            z: 25

            MouseArea {
                anchors.fill: parent
                onClicked: chatRoot.menuMessage = null
            }

            Column {
                anchors.centerIn: parent
                spacing: 4

                // Top dark emoji pill + circular ⌄ button
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: 48
                    width: quickEmojiRow.implicitWidth + 20
                    radius: 24
                    color: "#232E3C"
                    border.width: 1
                    border.color: "#26FFFFFF"

                    Row {
                        id: quickEmojiRow
                        anchors.centerIn: parent
                        spacing: 4

                        Repeater {
                            model: chatRoot.quickReactionEmojis
                            delegate: Button {
                                width: 34
                                height: 34
                                flat: true
                                background: Rectangle { radius: 17; color: hovered ? "#22FFFFFF" : "transparent" }
                                contentItem: Text {
                                    text: modelData
                                    font.pixelSize: 20
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }
                                onClicked: {
                                    var target = chatRoot.menuMessage
                                    chatRoot.menuMessage = null
                                    if (target) telefam.toggleMessageReaction(target.id || "", modelData)
                                }
                            }
                        }

                        Button {
                            width: 32
                            height: 32
                            anchors.verticalCenter: parent.verticalCenter
                            background: Rectangle { radius: 16; color: "#26FFFFFF" }
                            contentItem: Text {
                                text: "⌄"
                                color: "#FFFFFF"
                                font.bold: true
                                font.pixelSize: 15
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            onClicked: {
                                chatRoot.emojiPickerTargetMessage = chatRoot.menuMessage
                                chatRoot.menuMessage = null
                            }
                        }
                    }
                }

                // Thought-bubble descending connector dots
                Column {
                    anchors.right: menuActionCard.right
                    anchors.rightMargin: 28
                    spacing: 3
                    Rectangle { width: 10; height: 10; radius: 5; color: "#232E3C" }
                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 6; height: 6; radius: 3; color: "#232E3C" }
                }

                // Dark vertical menu card
                Rectangle {
                    id: menuActionCard
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 228
                    height: menuCardCol.implicitHeight + 12
                    radius: 16
                    color: "#232E3C"
                    border.width: 1
                    border.color: "#26FFFFFF"

                    Column {
                        id: menuCardCol
                        anchors.fill: parent
                        anchors.topMargin: 6
                        anchors.bottomMargin: 6
                        spacing: 0

                        Button {
                            width: parent.width; height: 44; flat: true
                            background: Rectangle { color: hovered ? "#18FFFFFF" : "transparent" }
                            contentItem: Row {
                                spacing: 12; leftPadding: 14
                                Text { text: "↩"; color: "#FFFFFF"; font.pixelSize: 16; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: "Reply"; color: "#FFFFFF"; font.pixelSize: 14; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                            }
                            onClicked: {
                                var m = chatRoot.menuMessage
                                chatRoot.menuMessage = null
                                if (m) telefam.startReplyToMessage(m)
                            }
                        }

                        Button {
                            visible: chatRoot.canCopyMsg(chatRoot.menuMessage)
                            width: parent.width; height: visible ? 44 : 0; flat: true
                            background: Rectangle { color: hovered ? "#18FFFFFF" : "transparent" }
                            contentItem: Row {
                                spacing: 12; leftPadding: 14
                                Text { text: "⧉"; color: "#FFFFFF"; font.pixelSize: 16; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: "Copy"; color: "#FFFFFF"; font.pixelSize: 14; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                            }
                            onClicked: {
                                var m = chatRoot.menuMessage
                                chatRoot.menuMessage = null
                                if (m) telefam.copyToClipboard(m.body || "", "Copied to clipboard")
                            }
                        }

                        Button {
                            visible: chatRoot.canForwardMsg(chatRoot.menuMessage)
                            width: parent.width; height: visible ? 44 : 0; flat: true
                            background: Rectangle { color: hovered ? "#18FFFFFF" : "transparent" }
                            contentItem: Row {
                                spacing: 12; leftPadding: 14
                                Text { text: "↪"; color: "#FFFFFF"; font.pixelSize: 16; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: "Forward"; color: "#FFFFFF"; font.pixelSize: 14; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                            }
                            onClicked: {
                                var m = chatRoot.menuMessage
                                chatRoot.menuMessage = null
                                if (m) {
                                    chatRoot.selectedForwardConvIds = ({})
                                    chatRoot.forwardSourceMessage = m
                                }
                            }
                        }

                        Button {
                            width: parent.width; height: 44; flat: true
                            background: Rectangle { color: hovered ? "#18FFFFFF" : "transparent" }
                            contentItem: Row {
                                spacing: 12; leftPadding: 14
                                Text { text: "📌"; color: "#FFFFFF"; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
                                Text {
                                    text: (chatRoot.menuMessage && chatRoot.pinnedMessageId === String(chatRoot.menuMessage.id || "")) ? "Unpin" : "Pin"
                                    color: "#FFFFFF"; font.pixelSize: 14; font.bold: true; anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                            onClicked: {
                                var m = chatRoot.menuMessage
                                chatRoot.menuMessage = null
                                if (m) telefam.pinOrUnpinMessage(chatRoot.convId, m)
                            }
                        }

                        Button {
                            visible: chatRoot.canEditMsg(chatRoot.menuMessage)
                            width: parent.width; height: visible ? 44 : 0; flat: true
                            background: Rectangle { color: hovered ? "#18FFFFFF" : "transparent" }
                            contentItem: Row {
                                spacing: 12; leftPadding: 14
                                Text { text: "✎"; color: "#FFFFFF"; font.pixelSize: 15; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: "Edit"; color: "#FFFFFF"; font.pixelSize: 14; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                            }
                            onClicked: {
                                var m = chatRoot.menuMessage
                                chatRoot.menuMessage = null
                                if (m) telefam.startEditMessage(m)
                            }
                        }

                        Button {
                            width: parent.width; height: 44; flat: true
                            background: Rectangle { color: hovered ? "#22EF4444" : "transparent" }
                            contentItem: Row {
                                spacing: 12; leftPadding: 14
                                Text { text: "🗑"; color: "#F87171"; font.pixelSize: 15; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: "Delete"; color: "#F87171"; font.pixelSize: 14; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                            }
                            onClicked: {
                                chatRoot.deleteTargetMessage = chatRoot.menuMessage
                                chatRoot.menuMessage = null
                            }
                        }
                    }
                }
            }
        }
    }

    // View Media, Links & Docs Modal
    Dialog {
        id: mediaDocsDialog
        title: "Shared Media, Links & Docs"
        modal: true
        anchors.centerIn: parent
        width: 440
        height: 420
        standardButtons: Dialog.Close

        ColumnLayout {
            anchors.fill: parent
            spacing: 10
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Button { text: "Media"; onClicked: telefam.loadMediaLinksDocs("image") }
                Button { text: "Links"; onClicked: telefam.loadMediaLinksDocs("link") }
                Button { text: "Docs"; onClicked: telefam.loadMediaLinksDocs("doc") }
                Button { text: "Voice"; onClicked: telefam.loadMediaLinksDocs("voice") }
            }
            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: telefam.mediaFilterItems
                delegate: Rectangle {
                    width: ListView.view.width
                    height: 48
                    radius: 10
                    color: telefam.isDarkTheme ? "#1E242E" : "#F8FAFC"
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 12
                        text: (modelData.kind || "item") + ": " + (modelData.body || modelData.preview_text || "")
                        color: telefam.isDarkTheme ? "#FFFFFF" : "#111827"
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    // Theme & Bubble Color Customizer Modal
    Dialog {
        id: chatThemeDialog
        title: "Chat Theme & Bubble Colors"
        modal: true
        anchors.centerIn: parent
        width: 460
        height: 400
        standardButtons: Dialog.Close

        ColumnLayout {
            anchors.fill: parent
            spacing: 12

            Text { text: "Select Chat Theme"; font.bold: true }
            GridView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                cellWidth: 96
                cellHeight: 84
                clip: true
                model: telefam.privacyThemes
                delegate: Item {
                    width: 96; height: 84
                    Rectangle {
                        anchors.fill: parent; anchors.margins: 4; radius: 12
                        border.width: chatRoot.effectiveThemeId === modelData.id ? 2 : 1
                        border.color: chatRoot.effectiveThemeId === modelData.id ? "#2995EE" : "#475569"
                        color: telefam.isDarkTheme ? (modelData.dark ? modelData.dark.wallpaperTop : "#121C27") : (modelData.light ? modelData.light.wallpaperTop : "#EEF3F8")
                        Column {
                            anchors.centerIn: parent
                            spacing: 2
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.emoji || "🎨"; font.pixelSize: 22 }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.name || ""; font.pixelSize: 11; color: telefam.isDarkTheme ? "#FFFFFF" : "#111827" }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: telefam.updateActiveConversationTheme(modelData.id, chatRoot.customBubbleColor)
                        }
                    }
                }
            }

            Text { text: "Bubble Accent Color"; font.bold: true }
            Row {
                spacing: 10
                Repeater {
                    model: ["", "#2995EE", "#C81010", "#7C3AED", "#059669", "#D97706", "#DB2777"]
                    delegate: Rectangle {
                        width: 30; height: 30; radius: 15
                        color: modelData.length > 0 ? modelData : "#64748B"
                        border.width: chatRoot.customBubbleColor === modelData ? 3 : 1
                        border.color: "#FFFFFF"
                        Text { visible: modelData.length === 0; anchors.centerIn: parent; text: "Auto"; font.pixelSize: 9; color: "#FFFFFF" }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: telefam.updateActiveConversationTheme(chatRoot.effectiveThemeId, modelData)
                        }
                    }
                }
            }
        }
    }

    Dialog {
        id: safetyNumberDialog
        title: "End-to-End Encryption"
        modal: true
        anchors.centerIn: parent
        width: 360
        standardButtons: Dialog.Ok
        Column {
            width: parent.width
            spacing: 8
            Text { text: "Messages and voice notes are encrypted with Signal Protocol X3DH + Double Ratchet and compressed at rest."; wrapMode: Text.Wrap; width: parent.width }
            Text { text: "Safety Number:\n" + telefam.currentChatSafetyNumber; font.bold: true; wrapMode: Text.Wrap; width: parent.width }
        }
    }

    Dialog {
        id: comingSoonChatDialog
        title: "Coming Soon"
        modal: true
        anchors.centerIn: parent
        width: 320
        standardButtons: Dialog.Ok
        Text {
            text: chatRoot.comingSoonFeature + " is coming soon to Telefam."
            wrapMode: Text.Wrap
            width: parent.width
        }
    }

    // Extended Emoji Reaction Picker Dialog
    Dialog {
        id: extendedEmojiDialog
        title: "React"
        modal: true
        visible: chatRoot.emojiPickerTargetMessage !== null
        anchors.centerIn: parent
        width: 340
        standardButtons: Dialog.Cancel
        onRejected: chatRoot.emojiPickerTargetMessage = null
        Grid {
            width: parent.width
            columns: 6
            spacing: 8
            Repeater {
                model: chatRoot.extendedReactionEmojis
                delegate: Button {
                    width: 44; height: 44; flat: true
                    contentItem: Text {
                        text: modelData
                        font.pixelSize: 24
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: {
                        var t = chatRoot.emojiPickerTargetMessage
                        chatRoot.emojiPickerTargetMessage = null
                        if (t) telefam.toggleMessageReaction(t.id || "", modelData)
                    }
                }
            }
        }
    }

    // Forward Target Picker Dialog
    Dialog {
        id: forwardPickerDialog
        title: "Forward to..."
        modal: true
        visible: chatRoot.forwardSourceMessage !== null
        anchors.centerIn: parent
        width: 380
        height: 400
        standardButtons: Dialog.Cancel | Dialog.Ok
        onRejected: chatRoot.forwardSourceMessage = null
        onAccepted: {
            var ids = []
            for (var k in chatRoot.selectedForwardConvIds) {
                if (chatRoot.selectedForwardConvIds[k]) ids.push(k)
            }
            var srcId = chatRoot.forwardSourceMessage ? String(chatRoot.forwardSourceMessage.id || "") : ""
            chatRoot.forwardSourceMessage = null
            chatRoot.selectedForwardConvIds = ({})
            if (srcId.length > 0 && ids.length > 0) {
                telefam.forwardMessageToConversations(srcId, ids)
            }
        }
        ListView {
            anchors.fill: parent
            clip: true
            spacing: 6
            model: telefam.filteredConversations
            delegate: Rectangle {
                readonly property bool isSel: Boolean(chatRoot.selectedForwardConvIds[modelData.id])
                width: ListView.view.width
                height: 48
                radius: 10
                color: isSel ? "#3338A3F1" : (telefam.isDarkTheme ? "#1E242E" : "#F8FAFC")
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 10
                    Text {
                        Layout.fillWidth: true
                        text: modelData.title || "Chat"
                        color: telefam.isDarkTheme ? "#FFFFFF" : "#111827"
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    Text {
                        text: isSel ? "✓" : ""
                        color: "#38A3F1"
                        font.bold: true
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        var copy = Object.assign({}, chatRoot.selectedForwardConvIds)
                        copy[modelData.id] = !isSel
                        chatRoot.selectedForwardConvIds = copy
                    }
                }
            }
        }
    }

    // Delete / Unsend Scoped Dialog (Zero-Watermark)
    Dialog {
        id: deleteScopedDialog
        title: "Delete Message"
        modal: true
        visible: chatRoot.deleteTargetMessage !== null
        anchors.centerIn: parent
        width: 340
        standardButtons: Dialog.Cancel
        onRejected: chatRoot.deleteTargetMessage = null
        ColumnLayout {
            width: parent.width
            spacing: 10
            readonly property bool canUnsendEveryone: {
                var m = chatRoot.deleteTargetMessage
                if (!m || Boolean(m.pending)) return false
                var myUid = String(telefam.myProfile.user_id || telefam.myProfile.id || "")
                return String(m.sender_id || "") === myUid
            }
            Text {
                Layout.fillWidth: true
                text: "Deleted messages are permanently removed without leaving any notice."
                color: telefam.isDarkTheme ? "#CBD5E1" : "#475569"
                wrapMode: Text.Wrap
                font.pixelSize: 12
            }
            Button {
                visible: parent.canUnsendEveryone
                Layout.fillWidth: true
                text: "Delete for everyone"
                onClicked: {
                    var mid = chatRoot.deleteTargetMessage ? String(chatRoot.deleteTargetMessage.id || "") : ""
                    chatRoot.deleteTargetMessage = null
                    if (mid.length > 0) telefam.deleteMessageScoped(mid, "everyone")
                }
            }
            Button {
                Layout.fillWidth: true
                text: "Delete for me"
                onClicked: {
                    var mid = chatRoot.deleteTargetMessage ? String(chatRoot.deleteTargetMessage.id || "") : ""
                    chatRoot.deleteTargetMessage = null
                    if (mid.length > 0) telefam.deleteMessageScoped(mid, "me")
                }
            }
        }
    }

    SmartActionBottomSheet {
        detection: chatRoot.activeSmartDetection
        onCloseRequested: chatRoot.activeSmartDetection = null
        onOpenInAppBrowserRequested: function(url) {
            telefam.openInAppBrowser(url)
        }
    }

    TelefamInAppBrowser {}
}
