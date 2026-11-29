import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: otherRoot

    readonly property color brandRed: "#C81010"
    readonly property color brandRedDeep: "#9B0A0A"
    readonly property color bodyBg: telefam.isDarkTheme ? "#121316" : "#FFFFFF"
    readonly property color cardBg: telefam.isDarkTheme ? "#1B1D22" : "#FFFFFF"
    readonly property color subtleBg: telefam.isDarkTheme ? "#22252C" : "#F3F4F6"
    readonly property color borderCol: telefam.isDarkTheme ? "#2B2F38" : "#E5E7EB"
    readonly property color inkCol: telefam.isDarkTheme ? "#FFFFFF" : "#111827"
    readonly property color subCol: telefam.isDarkTheme ? "#9CA3AF" : "#6B7280"

    property int bgSlideIndex: 0
    property bool armedPullRefresh: false
    property int viewerPhotoIndex: 0
    property string comingSoonTitle: "Coming Soon"

    readonly property var prof: telefam.otherProfile || ({})
    readonly property string targetUserId: prof.user_id || ""
    readonly property string realFullName: prof.full_name || ""
    readonly property string usernameVal: prof.username || ""
    readonly property string shownName: telefam.displayNameForUser(
        targetUserId,
        realFullName.length > 0 ? realFullName : (usernameVal.length > 0 ? "@" + usernameVal : "Telefam User")
    )
    readonly property bool hasNickname: targetUserId.length > 0 && ((telefam.viewerNicknames[targetUserId] || "").trim().length > 0)
    readonly property string bioVal: prof.bio || ""
    readonly property string locationVal: prof.location || ""
    readonly property bool isBlocked: !!prof.is_blocked
    readonly property bool isBlockedBy: !!prof.is_blocked_by
    readonly property bool isMuted: !!prof.is_muted
    readonly property string relationshipVal: prof.relationship || (prof.is_following ? (prof.follows_me ? "friends" : "following") : (prof.follows_me ? "follow_back" : "follow"))
    readonly property var slideList: telefam.otherBackgroundSlides || []

    readonly property var reportCategories: [
        {
            key: "spam",
            title: "Spam or misleading activity",
            subs: ["Repetitive unwanted messages", "Bot or automated account", "Deceptive links or engagement farming"]
        },
        {
            key: "harassment",
            title: "Harassment or bullying",
            subs: ["Targeted insults or intimidation", "Unwanted repeated contact", "Encouraging others to harass"]
        },
        {
            key: "impersonation",
            title: "Impersonation",
            subs: ["Pretending to be me", "Pretending to be someone I know", "Fake public figure or brand account"]
        },
        {
            key: "hate_speech",
            title: "Hate speech or symbols",
            subs: ["Slurs or dehumanizing language", "Promoting discrimination or hatred", "Hateful imagery or symbols"]
        },
        {
            key: "violence",
            title: "Violence or dangerous behavior",
            subs: ["Threats of physical harm", "Promoting self-harm or dangerous acts", "Graphic violence"]
        },
        {
            key: "nudity_or_sexual_content",
            title: "Nudity or sexual content",
            subs: ["Explicit adult content", "Non-consensual intimate imagery", "Sexual solicitation"]
        },
        {
            key: "scam_or_fraud",
            title: "Scam or fraud",
            subs: ["Financial or investment scam", "Phishing or credential theft", "Fake giveaway or impersonated support"]
        },
        {
            key: "other",
            title: "Other",
            subs: ["Privacy violation", "Minor safety concern", "Something else"]
        }
    ]

    function currentReportSubReasons() {
        for (var i = 0; i < reportCategories.length; ++i) {
            if (reportCategories[i].key === telefam.otherReportCategory) {
                return reportCategories[i].subs
            }
        }
        return []
    }

    function currentReportCategoryTitle() {
        for (var i = 0; i < reportCategories.length; ++i) {
            if (reportCategories[i].key === telefam.otherReportCategory) {
                return reportCategories[i].title
            }
        }
        return telefam.otherReportCategory
    }

    function computeInitials(name) {
        if (!name) return "TF"
        var parts = name.trim().split(/\s+/).filter(function(p) { return p.length > 0 })
        if (parts.length >= 2) return (parts[0][0] + parts[1][0]).toUpperCase()
        if (parts.length === 1) return parts[0].substring(0, 2).toUpperCase()
        return "TF"
    }

    onSlideListChanged: {
        if (slideList.length === 0 || bgSlideIndex >= slideList.length) {
            bgSlideIndex = 0
        }
    }

    onTargetUserIdChanged: {
        bgSlideIndex = 0
        viewerPhotoIndex = 0
        otherFlick.contentY = 0
    }

    Connections {
        target: telefam
        function onOtherProfileChanged() {
            viewerPhotoIndex = 0
        }
    }

    focus: visible
    Keys.onEscapePressed: {
        if (avatarLightboxDialog.visible) {
            avatarLightboxDialog.close()
        } else if (nicknameDialog.visible) {
            nicknameDialog.close()
        } else if (blockConfirmDialog.visible) {
            blockConfirmDialog.close()
        } else if (telefam.otherReportOpen) {
            telefam.closeOtherReport()
        } else if (telefam.otherConnectionsMode.length > 0) {
            telefam.closeOtherConnections()
        } else if (otherViewerDialog.hasItem) {
            telefam.closeOtherGridViewer()
        } else {
            telefam.closeTopOtherProfile()
        }
    }

    // 5-second auto crossfade slideshow across up to 5 background photos
    Timer {
        id: otherBgTimer
        interval: 5000
        repeat: true
        running: otherRoot.visible && otherRoot.slideList.length > 1
        onTriggered: {
            if (otherRoot.slideList.length > 1) {
                otherRoot.bgSlideIndex = (otherRoot.bgSlideIndex + 1) % otherRoot.slideList.length
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: bodyBg
    }

    // Scrollable main surface
    Flickable {
        id: otherFlick
        anchors.fill: parent
        contentWidth: width
        contentHeight: mainColumn.implicitHeight + 52
        clip: true
        boundsBehavior: Flickable.DragAndOverscrollBounds
        flickableDirection: Flickable.VerticalFlick

        readonly property real scrollOffset: Math.max(0, contentY)
        readonly property real collapseProgress: Math.min(1.0, scrollOffset / 180.0)

        onContentYChanged: {
            if (dragging && contentY < -58) {
                otherRoot.armedPullRefresh = true
            }
        }

        onDraggingChanged: {
            if (!dragging && otherRoot.armedPullRefresh) {
                otherRoot.armedPullRefresh = false
                telefam.refreshOtherProfile(true)
            }
        }

        ScrollBar.vertical: ScrollBar {
            policy: ScrollBar.AsNeeded
        }

        Column {
            id: mainColumn
            width: otherFlick.width
            spacing: 0

            // Top Cover Hero (NO crimson wave, arched bottom cutout, < back & 3-dots menu)
            Item {
                id: heroContainer
                width: parent.width
                readonly property real baseCoverHeight: 260
                height: Math.max(145, baseCoverHeight - otherFlick.collapseProgress * 90)
                clip: true

                // Scenic sunset mountain fallback when blocked or no background uploaded
                Rectangle {
                    anchors.fill: parent
                    visible: otherRoot.slideList.length === 0
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#521426" }
                        GradientStop { position: 0.55; color: "#9E2A2B" }
                        GradientStop { position: 1.0; color: "#1A2238" }
                    }

                    Canvas {
                        anchors.fill: parent
                        opacity: 0.45
                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            var grad = ctx.createRadialGradient(width * 0.36, height * 0.54, 10, width * 0.36, height * 0.54, width * 0.45)
                            grad.addColorStop(0.0, "rgba(255, 200, 90, 0.78)")
                            grad.addColorStop(0.45, "rgba(245, 110, 60, 0.32)")
                            grad.addColorStop(1.0, "rgba(0, 0, 0, 0)")
                            ctx.fillStyle = grad
                            ctx.fillRect(0, 0, width, height)
                        }
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                    }
                }

                // Up to 5 Background Photos with 5s Animated Crossfade
                Repeater {
                    model: otherRoot.slideList
                    delegate: Image {
                        anchors.fill: parent
                        source: modelData.url || ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        opacity: index === otherRoot.bgSlideIndex ? 1.0 : 0.0
                        y: -otherFlick.scrollOffset * 0.18
                        Behavior on opacity {
                            NumberAnimation {
                                duration: 900
                                easing.type: Easing.InOutQuad
                            }
                        }
                    }
                }

                // Subtle top scrim for floating icon legibility
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 84
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#73000000" }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                // Subtle bottom scrim
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 76
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 1.0; color: "#52000000" }
                    }
                }

                // Slideshow indicator dots when >1 background photo
                Row {
                    visible: otherRoot.slideList.length > 1
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: 28
                    anchors.bottomMargin: 40
                    spacing: 6

                    Repeater {
                        model: otherRoot.slideList.length
                        delegate: Rectangle {
                            width: index === otherRoot.bgSlideIndex ? 16 : 6
                            height: 6
                            radius: 3
                            color: index === otherRoot.bgSlideIndex ? "#FFFFFF" : "#80FFFFFF"
                            Behavior on width { NumberAnimation { duration: 240 } }
                        }
                    }
                }

                // Arched Surface Cutout at bottom of Cover Banner matching reference
                Canvas {
                    id: otherArchCutoutCanvas
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 36
                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        ctx.beginPath()
                        ctx.moveTo(0, height)
                        ctx.lineTo(0, height * 0.42)
                        ctx.quadraticCurveTo(width * 0.48, -height * 0.22, width, height * 0.68)
                        ctx.lineTo(width, height)
                        ctx.closePath()
                        ctx.fillStyle = otherRoot.bodyBg
                        ctx.fill()
                    }
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    Connections {
                        target: telefam
                        function onThemeChanged() { otherArchCutoutCanvas.requestPaint() }
                    }
                }

                // Top-left Back Button
                Button {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.topMargin: 16
                    anchors.leftMargin: 20
                    width: 44
                    height: 44
                    hoverEnabled: true
                    ToolTip.visible: hovered
                    ToolTip.text: "Back"
                    background: Rectangle {
                        radius: 22
                        color: parent.hovered ? "#8A000000" : "#5E000000"
                    }
                    contentItem: Image {
                        anchors.centerIn: parent
                        source: "qrc:/telefam/icons/ic_back_white.svg"
                        sourceSize.width: 20
                        sourceSize.height: 20
                        fillMode: Image.PreserveAspectFit
                    }
                    onClicked: telefam.closeTopOtherProfile()
                }

                // Top-right 3-Dots More Menu + Refresh button
                Row {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: 16
                    anchors.rightMargin: 20
                    spacing: 10

                    Button {
                        width: 44
                        height: 44
                        hoverEnabled: true
                        ToolTip.visible: hovered
                        ToolTip.text: "Refresh profile"
                        background: Rectangle {
                            radius: 22
                            color: parent.hovered ? "#8A000000" : "#5E000000"
                        }
                        contentItem: Canvas {
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                ctx.strokeStyle = "#FFFFFF"
                                ctx.lineWidth = 1.8
                                ctx.lineCap = "round"
                                ctx.beginPath()
                                ctx.arc(9, 9, 5.5, 0.3, Math.PI * 1.82)
                                ctx.stroke()
                                ctx.beginPath()
                                ctx.moveTo(11.8, 3.2)
                                ctx.lineTo(14.5, 5.2)
                                ctx.lineTo(11.3, 6.2)
                                ctx.stroke()
                            }
                        }
                        onClicked: telefam.refreshOtherProfile(true)
                    }

                    Button {
                        id: heroMoreBtn
                        width: 44
                        height: 44
                        hoverEnabled: true
                        ToolTip.visible: hovered
                        ToolTip.text: "Options"
                        background: Rectangle {
                            radius: 22
                            color: parent.hovered ? "#8A000000" : "#5E000000"
                        }
                        contentItem: Image {
                            anchors.centerIn: parent
                            source: "qrc:/telefam/icons/ic_more.svg"
                            sourceSize.width: 20
                            sourceSize.height: 20
                            fillMode: Image.PreserveAspectFit
                        }
                        onClicked: optionsMenu.open()

                        Menu {
                            id: optionsMenu
                            y: heroMoreBtn.height + 4

                            MenuItem {
                                text: otherRoot.hasNickname ? "Edit nickname" : "Give nickname"
                                onTriggered: {
                                    nicknameInput.text = telefam.viewerNicknames[otherRoot.targetUserId] || ""
                                    nicknameDialog.open()
                                }
                            }
                            MenuItem {
                                text: "Copy profile link"
                                onTriggered: {
                                    var h = otherRoot.usernameVal.length > 0 ? otherRoot.usernameVal : otherRoot.targetUserId
                                    telefam.copyToClipboard("https://telefam.app/@" + h, "Profile link copied")
                                }
                            }
                            MenuSeparator {}
                            MenuItem {
                                text: otherRoot.isMuted ? "Unmute user" : "Mute user"
                                enabled: !telefam.otherUpdatingSafety
                                onTriggered: telefam.toggleOtherMute()
                            }
                            MenuItem {
                                text: otherRoot.isBlocked ? "Unblock user" : "Block user"
                                enabled: !telefam.otherUpdatingSafety
                                onTriggered: {
                                    if (otherRoot.isBlocked) {
                                        telefam.toggleOtherBlock()
                                    } else {
                                        blockConfirmDialog.open()
                                    }
                                }
                            }
                            MenuItem {
                                text: "Report user"
                                onTriggered: telefam.openOtherReport()
                            }
                        }
                    }
                }
            }

            // Pull-to-refresh indicator
            Rectangle {
                visible: telefam.otherRefreshing || otherRoot.armedPullRefresh
                anchors.horizontalCenter: parent.horizontalCenter
                width: refreshStatusRow.implicitWidth + 28
                height: 32
                radius: 16
                color: cardBg
                border.color: borderCol
                border.width: 1
                Row {
                    id: refreshStatusRow
                    anchors.centerIn: parent
                    spacing: 8
                    BusyIndicator {
                        running: true
                        width: 16
                        height: 16
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: telefam.otherRefreshing ? "Refreshing..." : "Release to refresh"
                        color: inkCol
                        font.pixelSize: 12
                        font.bold: true
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            // Centered Desktop-Adapted Profile Body Container
            Column {
                id: contentSheet
                width: Math.min(parent.width - 40, 960)
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 14

                // Header Row: Overlapping Clickable Avatar (left) + Display Name & Click-to-Copy @username (right) matching reference layout
                RowLayout {
                    width: parent.width
                    spacing: 20

                    Item {
                        id: avatarGroup
                        readonly property real avatarScale: 1.0 - otherFlick.collapseProgress * 0.25
                        Layout.preferredWidth: 132
                        Layout.preferredHeight: 92

                        Item {
                            width: 132
                            height: 132
                            anchors.left: parent.left
                            anchors.bottom: parent.bottom
                            transform: Scale {
                                origin.x: 66
                                origin.y: 132
                                xScale: avatarGroup.avatarScale
                                yScale: avatarGroup.avatarScale
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: 66
                                color: bodyBg
                            }

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 4
                                radius: 62
                                color: telefam.isDarkTheme ? "#2B1517" : "#FCE8E8"
                                clip: true

                                Image {
                                    anchors.fill: parent
                                    visible: telefam.otherLocalAvatarUrl.length > 0
                                    source: telefam.otherLocalAvatarUrl
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: false
                                }

                                Text {
                                    visible: telefam.otherLocalAvatarUrl.length === 0
                                    anchors.centerIn: parent
                                    text: otherRoot.computeInitials(otherRoot.shownName)
                                    color: brandRed
                                    font.bold: true
                                    font.pixelSize: 34
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (!otherRoot.isBlocked && !otherRoot.isBlockedBy) {
                                            avatarLightboxDialog.open()
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Name + Nickname hint + Click-to-Copy @username
                    Column {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignBottom
                        spacing: 3

                        RowLayout {
                            width: parent.width
                            spacing: 8

                            Text {
                                text: otherRoot.shownName
                                color: inkCol
                                font.pixelSize: 25
                                font.bold: true
                                elide: Text.ElideRight
                                Layout.maximumWidth: parent.width - (nickBadge.visible ? nickBadge.width + 12 : 0)
                            }

                            Rectangle {
                                id: nickBadge
                                visible: otherRoot.hasNickname && otherRoot.realFullName.length > 0 && otherRoot.shownName !== otherRoot.realFullName
                                height: 22
                                width: nickBadgeLbl.implicitWidth + 14
                                radius: 11
                                color: subtleBg
                                border.width: 1
                                border.color: borderCol
                                Text {
                                    id: nickBadgeLbl
                                    anchors.centerIn: parent
                                    text: "Nickname"
                                    color: subCol
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }
                        }

                        Row {
                            visible: otherRoot.usernameVal.length > 0
                            spacing: 10

                            Rectangle {
                                height: 28
                                width: otherUnText.implicitWidth + 14
                                radius: 8
                                color: otherUnMouse.containsMouse ? subtleBg : "transparent"

                                Text {
                                    id: otherUnText
                                    anchors.centerIn: parent
                                    text: "@" + otherRoot.usernameVal
                                    color: subCol
                                    font.pixelSize: 15
                                    font.weight: Font.Medium
                                }

                                MouseArea {
                                    id: otherUnMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: telefam.copyToClipboard("@" + otherRoot.usernameVal, "Username copied")
                                }
                            }

                            Text {
                                visible: otherRoot.hasNickname && otherRoot.realFullName.length > 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Account: " + otherRoot.realFullName
                                color: subCol
                                font.pixelSize: 12
                            }

                            Text {
                                visible: otherRoot.locationVal.length > 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: "• " + otherRoot.locationVal
                                color: subCol
                                font.pixelSize: 13
                            }
                        }
                    }
                }

                // Centered Bio matching reference
                Text {
                    visible: otherRoot.bioVal.length > 0 && !otherRoot.isBlocked && !otherRoot.isBlockedBy
                    width: Math.min(parent.width, 660)
                    anchors.horizontalCenter: parent.horizontalCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: otherRoot.bioVal
                    color: inkCol
                    font.pixelSize: 14
                    lineHeight: 1.35
                    wrapMode: Text.Wrap
                }

                // Blocked / Unavailable Banner if applicable
                Rectangle {
                    visible: otherRoot.isBlocked || otherRoot.isBlockedBy || (telefam.otherErrorMessage.length > 0 && !telefam.otherProfileLoading && otherRoot.realFullName.length === 0)
                    width: Math.min(parent.width, 540)
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: 44
                    radius: 12
                    color: telefam.isDarkTheme ? "#2B1618" : "#FEF2F2"
                    border.width: 1
                    border.color: telefam.isDarkTheme ? "#5B2126" : "#FECACA"

                    Text {
                        anchors.centerIn: parent
                        text: otherRoot.isBlocked
                              ? "You blocked this account"
                              : (otherRoot.isBlockedBy ? "Profile unavailable" : telefam.otherErrorMessage)
                        color: brandRed
                        font.pixelSize: 13
                        font.bold: true
                    }
                }

                // Centered 3-Column Metrics Row: Followers | Following | Subscribers
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 28
                    topPadding: 4
                    bottomPadding: 4

                    // Followers (Clickable)
                    Column {
                        spacing: 2
                        width: Math.max(82, flwCountTxt.implicitWidth, flwLblTxt.implicitWidth)
                        Text {
                            id: flwCountTxt
                            text: telefam.formatFeedCount(Number(otherRoot.prof.followers_count || 0))
                            color: inkCol
                            font.bold: true
                            font.pixelSize: 19
                            anchors.horizontalCenter: parent.horizontalCenter
                        }
                        Text {
                            id: flwLblTxt
                            text: "Followers"
                            color: subCol
                            font.pixelSize: 13
                            anchors.horizontalCenter: parent.horizontalCenter
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (!otherRoot.isBlocked && !otherRoot.isBlockedBy) {
                                    telefam.openOtherConnections("followers")
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: 1
                        height: 36
                        color: borderCol
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    // Following (Clickable)
                    Column {
                        spacing: 2
                        width: Math.max(82, flgCountTxt.implicitWidth, flgLblTxt.implicitWidth)
                        Text {
                            id: flgCountTxt
                            text: telefam.formatFeedCount(Number(otherRoot.prof.following_count || 0))
                            color: inkCol
                            font.bold: true
                            font.pixelSize: 19
                            anchors.horizontalCenter: parent.horizontalCenter
                        }
                        Text {
                            id: flgLblTxt
                            text: "Following"
                            color: subCol
                            font.pixelSize: 13
                            anchors.horizontalCenter: parent.horizontalCenter
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (!otherRoot.isBlocked && !otherRoot.isBlockedBy) {
                                    telefam.openOtherConnections("following")
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: 1
                        height: 36
                        color: borderCol
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    // Subscribers
                    Column {
                        spacing: 2
                        width: Math.max(82, subCountTxt.implicitWidth, subLblTxt.implicitWidth)
                        Text {
                            id: subCountTxt
                            text: telefam.formatFeedCount(Number(otherRoot.prof.subscribers_count || 0))
                            color: inkCol
                            font.bold: true
                            font.pixelSize: 19
                            anchors.horizontalCenter: parent.horizontalCenter
                        }
                        Text {
                            id: subLblTxt
                            text: "Subscribers"
                            color: subCol
                            font.pixelSize: 13
                            anchors.horizontalCenter: parent.horizontalCenter
                        }
                    }
                }

                // 3 Primary Action Pills Row: Follow | Message | Subscribe
                RowLayout {
                    width: Math.min(parent.width, 620)
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 12

                    // Follow / Following / Friends / Follow back / Unblock
                    Button {
                        id: followActionBtn
                        Layout.fillWidth: true
                        Layout.preferredHeight: 46
                        enabled: !telefam.otherUpdatingFollow && !telefam.otherUpdatingSafety && !otherRoot.isBlockedBy
                        hoverEnabled: true

                        readonly property bool isFollowingState: otherRoot.relationshipVal === "following" || otherRoot.relationshipVal === "friends"

                        background: Rectangle {
                            radius: 23
                            color: (followActionBtn.isFollowingState && !otherRoot.isBlocked)
                                   ? (followActionBtn.hovered ? subtleBg : cardBg)
                                   : (followActionBtn.hovered ? brandRedDeep : brandRed)
                            border.width: (followActionBtn.isFollowingState && !otherRoot.isBlocked) ? 1 : 0
                            border.color: borderCol
                        }

                        contentItem: Row {
                            anchors.centerIn: parent
                            spacing: 7
                            Image {
                                visible: !otherRoot.isBlocked
                                source: followActionBtn.isFollowingState
                                        ? "qrc:/telefam/icons/ic_friends_red.svg"
                                        : "qrc:/telefam/icons/ic_person_add_white.svg"
                                sourceSize.width: 17
                                sourceSize.height: 17
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: {
                                    if (otherRoot.isBlocked) return "Unblock"
                                    if (otherRoot.relationshipVal === "friends") return "Friends"
                                    if (otherRoot.relationshipVal === "following") return "Following"
                                    if (otherRoot.relationshipVal === "follow_back") return "Follow back"
                                    return "Follow"
                                }
                                color: (followActionBtn.isFollowingState && !otherRoot.isBlocked) ? inkCol : "#FFFFFF"
                                font.bold: true
                                font.pixelSize: 14
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        onClicked: telefam.toggleOtherFollow()
                    }

                    // Message Pill (Direct E2EE Chat)
                    Button {
                        id: messageBtn
                        Layout.fillWidth: true
                        Layout.preferredHeight: 46
                        enabled: !otherRoot.isBlocked && !otherRoot.isBlockedBy && otherRoot.targetUserId.length > 0
                        hoverEnabled: true
                        background: Rectangle {
                            radius: 23
                            color: messageBtn.hovered ? subtleBg : cardBg
                            border.width: 1
                            border.color: borderCol
                        }
                        contentItem: Row {
                            anchors.centerIn: parent
                            spacing: 7
                            Image {
                                source: telefam.isDarkTheme
                                        ? "qrc:/telefam/icons/ic_message_dots_white.svg"
                                        : "qrc:/telefam/icons/ic_message_dots.svg"
                                sourceSize.width: 17
                                sourceSize.height: 17
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: "Message"
                                color: inkCol
                                font.bold: true
                                font.pixelSize: 14
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                        onClicked: telefam.openDirectChat(otherRoot.targetUserId)
                    }

                    // Subscribe Pill with Crown (Coming Soon)
                    Button {
                        id: subscribeBtn
                        Layout.fillWidth: true
                        Layout.preferredHeight: 46
                        hoverEnabled: true
                        background: Rectangle {
                            radius: 23
                            color: subscribeBtn.hovered ? brandRedDeep : brandRed
                        }
                        contentItem: Row {
                            anchors.centerIn: parent
                            spacing: 7
                            Image {
                                source: "qrc:/telefam/icons/ic_crown.svg"
                                sourceSize.width: 17
                                sourceSize.height: 17
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: "Subscribe"
                                color: "#FFFFFF"
                                font.bold: true
                                font.pixelSize: 14
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                        onClicked: {
                            otherRoot.comingSoonTitle = "Creator Subscriptions"
                            comingSoonDialog.open()
                        }
                    }
                }

                // 2 Category Pills: Posts | Reposts (with crimson underline bar)
                Row {
                    width: parent.width
                    spacing: 12
                    topPadding: 6

                    Repeater {
                        model: [
                            { key: "posts", label: "Posts" },
                            { key: "reposts", label: "Reposts" }
                        ]
                        delegate: Column {
                            readonly property bool isSelected: telefam.otherActiveCategory === modelData.key
                            spacing: 6

                            Button {
                                id: otherCatPill
                                height: 40
                                width: Math.max(122, otherCatRow.implicitWidth + 36)
                                hoverEnabled: true

                                background: Rectangle {
                                    radius: 20
                                    color: isSelected ? brandRed : (otherCatPill.hovered ? subtleBg : cardBg)
                                    border.width: isSelected ? 0 : 1
                                    border.color: borderCol
                                }

                                contentItem: Row {
                                    id: otherCatRow
                                    anchors.centerIn: parent
                                    spacing: 8

                                    Canvas {
                                        id: otherCatIcon
                                        width: 15
                                        height: 15
                                        anchors.verticalCenter: parent.verticalCenter
                                        onPaint: {
                                            var ctx = getContext("2d")
                                            ctx.clearRect(0, 0, width, height)
                                            var c = isSelected ? "#FFFFFF" : otherRoot.inkCol
                                            ctx.strokeStyle = c
                                            ctx.fillStyle = c
                                            ctx.lineWidth = 1.6
                                            ctx.lineCap = "round"
                                            ctx.lineJoin = "round"

                                            if (modelData.key === "posts") {
                                                ctx.beginPath()
                                                ctx.roundedRect(1.5, 1.5, 5, 5, 1.2, 1.2)
                                                ctx.roundedRect(8.5, 1.5, 5, 5, 1.2, 1.2)
                                                ctx.roundedRect(1.5, 8.5, 5, 5, 1.2, 1.2)
                                                ctx.roundedRect(8.5, 8.5, 5, 5, 1.2, 1.2)
                                                ctx.fill()
                                            } else {
                                                ctx.beginPath()
                                                ctx.moveTo(10.5, 2); ctx.lineTo(13, 4.5); ctx.lineTo(10.5, 7)
                                                ctx.moveTo(2, 7.5); ctx.lineTo(2, 5.5); ctx.arcTo(2, 4.5, 3, 4.5, 1.2); ctx.lineTo(12.5, 4.5)
                                                ctx.moveTo(4.5, 13.5); ctx.lineTo(2, 11); ctx.lineTo(4.5, 8.5)
                                                ctx.moveTo(13, 8); ctx.lineTo(13, 10); ctx.arcTo(13, 11, 12, 11, 1.2); ctx.lineTo(2.5, 11)
                                                ctx.stroke()
                                            }
                                        }
                                        Connections {
                                            target: telefam
                                            function onOtherProfileChanged() { otherCatIcon.requestPaint() }
                                            function onThemeChanged() { otherCatIcon.requestPaint() }
                                        }
                                    }

                                    Text {
                                        text: modelData.label
                                        color: isSelected ? "#FFFFFF" : inkCol
                                        font.bold: isSelected
                                        font.pixelSize: 13
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                onClicked: telefam.selectOtherCategory(modelData.key)
                            }

                            Rectangle {
                                width: otherCatPill.width - 24
                                height: 3
                                radius: 1.5
                                anchors.horizontalCenter: parent.horizontalCenter
                                color: isSelected ? brandRed : "transparent"
                            }
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: borderCol
                }

                // Loading indicator while profile/items fetch
                BusyIndicator {
                    visible: (telefam.otherItemsLoading || telefam.otherProfileLoading) && telefam.otherActiveItems.length === 0
                    running: visible
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                // Empty State
                Column {
                    visible: !telefam.otherItemsLoading && !telefam.otherProfileLoading && telefam.otherActiveItems.length === 0
                    width: parent.width
                    topPadding: 36
                    bottomPadding: 36
                    spacing: 8

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: {
                            if (otherRoot.isBlocked || otherRoot.isBlockedBy) return "Posts are hidden"
                            if (telefam.otherActiveCategory === "reposts") return "No reposts yet"
                            return "No posts yet"
                        }
                        color: inkCol
                        font.bold: true
                        font.pixelSize: 16
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: otherRoot.isBlocked
                              ? "Unblock this user to view their posts."
                              : ("@" + (otherRoot.usernameVal || "user") + " has no " + telefam.otherActiveCategory + " yet.")
                        color: subCol
                        font.pixelSize: 13
                    }
                }

                // Responsive Desktop Grid (2–4 columns) with subtle scroll & hover animation
                GridLayout {
                    id: otherMediaGrid
                    visible: !otherRoot.isBlocked && !otherRoot.isBlockedBy && telefam.otherActiveItems.length > 0
                    width: parent.width
                    columns: width >= 820 ? 4 : (width >= 540 ? 3 : 2)
                    columnSpacing: 10
                    rowSpacing: 10

                    readonly property real tileWidth: (width - columnSpacing * (columns - 1)) / columns

                    Repeater {
                        model: telefam.otherActiveItems
                        delegate: Rectangle {
                            id: otherTile
                            Layout.preferredWidth: otherMediaGrid.tileWidth
                            Layout.preferredHeight: Math.round(otherMediaGrid.tileWidth * 1.15)
                            radius: 12
                            color: telefam.isDarkTheme ? "#1D2028" : "#ECEEF2"
                            clip: true
                            border.width: 2
                            border.color: "transparent"

                            readonly property string thumbSrc: {
                                if (modelData.resolved_thumbnail_url && modelData.resolved_thumbnail_url.length > 0) {
                                    return modelData.resolved_thumbnail_url
                                }
                                if (modelData.resolved_media_urls && modelData.resolved_media_urls.length > 0) {
                                    return modelData.resolved_media_urls[0]
                                }
                                return ""
                            }
                            readonly property bool isVideoItem: modelData.post_type === "video" || (modelData.video && modelData.video.video_id)

                            scale: tileMouse.containsMouse ? 1.02 : 1.0
                            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                            Image {
                                anchors.fill: parent
                                visible: otherTile.thumbSrc.length > 0
                                source: otherTile.thumbSrc
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }

                            Rectangle {
                                anchors.fill: parent
                                visible: otherTile.thumbSrc.length === 0
                                color: modelData.bg_color_hex && modelData.bg_color_hex.length > 0 ? modelData.bg_color_hex : "#C81010"

                                Text {
                                    anchors.centerIn: parent
                                    width: parent.width - 24
                                    text: modelData.body || ""
                                    color: "#FFFFFF"
                                    font.bold: true
                                    font.pixelSize: 14
                                    horizontalAlignment: Text.AlignHCenter
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 4
                                    elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 56
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: "transparent" }
                                    GradientStop { position: 1.0; color: "#A6000000" }
                                }
                            }

                            Image {
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 10
                                source: otherTile.isVideoItem
                                        ? "qrc:/telefam/icons/ic_play.svg"
                                        : "qrc:/telefam/icons/ic_photos_tab.svg"
                                sourceSize.width: 18
                                sourceSize.height: 18
                                fillMode: Image.PreserveAspectFit
                            }

                            Row {
                                anchors.left: parent.left
                                anchors.bottom: parent.bottom
                                anchors.margins: 10
                                spacing: 5

                                Image {
                                    source: "qrc:/telefam/icons/ic_heart_white.svg"
                                    sourceSize.width: 15
                                    sourceSize.height: 15
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: telefam.formatFeedCount(Number(modelData.likes_count || 0))
                                    color: "#FFFFFF"
                                    font.bold: true
                                    font.pixelSize: 13
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: tileMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: telefam.openOtherGridItem(modelData)
                                onEntered: otherTile.border.color = brandRed
                                onExited: otherTile.border.color = "transparent"
                            }
                        }
                    }
                }
            }
        }
    }

    // Sticky compact top header when scrolled downwards
    Rectangle {
        visible: otherFlick.collapseProgress > 0.72
        opacity: Math.min(1.0, (otherFlick.collapseProgress - 0.72) / 0.28)
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 58
        color: cardBg
        z: 5

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: borderCol
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            spacing: 12

            Button {
                Layout.preferredWidth: 38
                Layout.preferredHeight: 38
                hoverEnabled: true
                background: Rectangle {
                    radius: 19
                    color: parent.hovered ? subtleBg : "transparent"
                }
                contentItem: Canvas {
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        ctx.strokeStyle = otherRoot.inkCol
                        ctx.lineWidth = 2
                        ctx.lineCap = "round"
                        ctx.lineJoin = "round"
                        ctx.beginPath()
                        ctx.moveTo(10.5, 3)
                        ctx.lineTo(5.5, 8)
                        ctx.lineTo(10.5, 13)
                        ctx.stroke()
                    }
                }
                onClicked: telefam.closeTopOtherProfile()
            }

            Rectangle {
                Layout.preferredWidth: 34
                Layout.preferredHeight: 34
                radius: 17
                color: telefam.isDarkTheme ? "#2B1517" : "#FCE8E8"
                clip: true
                Image {
                    anchors.fill: parent
                    visible: telefam.otherLocalAvatarUrl.length > 0
                    source: telefam.otherLocalAvatarUrl
                    fillMode: Image.PreserveAspectCrop
                }
                Text {
                    visible: telefam.otherLocalAvatarUrl.length === 0
                    anchors.centerIn: parent
                    text: otherRoot.computeInitials(otherRoot.shownName)
                    color: brandRed
                    font.bold: true
                    font.pixelSize: 12
                }
            }

            Column {
                Layout.fillWidth: true
                Text {
                    text: otherRoot.shownName
                    color: inkCol
                    font.bold: true
                    font.pixelSize: 14
                    elide: Text.ElideRight
                    width: parent.width
                }
                Text {
                    visible: otherRoot.usernameVal.length > 0
                    text: "@" + otherRoot.usernameVal
                    color: subCol
                    font.pixelSize: 11
                }
            }

            Button {
                Layout.preferredHeight: 34
                Layout.preferredWidth: 96
                enabled: !telefam.otherUpdatingFollow && !otherRoot.isBlockedBy
                background: Rectangle {
                    radius: 17
                    color: (otherRoot.relationshipVal === "following" || otherRoot.relationshipVal === "friends") && !otherRoot.isBlocked
                           ? subtleBg
                           : brandRed
                }
                contentItem: Text {
                    text: {
                        if (otherRoot.isBlocked) return "Unblock"
                        if (otherRoot.relationshipVal === "friends") return "Friends"
                        if (otherRoot.relationshipVal === "following") return "Following"
                        if (otherRoot.relationshipVal === "follow_back") return "Follow back"
                        return "Follow"
                    }
                    color: (otherRoot.relationshipVal === "following" || otherRoot.relationshipVal === "friends") && !otherRoot.isBlocked ? inkCol : "#FFFFFF"
                    font.bold: true
                    font.pixelSize: 12
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                onClicked: telefam.toggleOtherFollow()
            }

            Button {
                Layout.preferredHeight: 34
                text: "Refresh"
                onClicked: telefam.refreshOtherProfile(true)
            }
        }
    }

    // 1. Clickable Avatar Lightbox Modal
    Dialog {
        id: avatarLightboxDialog
        title: otherRoot.shownName
        modal: true
        anchors.centerIn: parent
        width: 440
        height: 460
        standardButtons: Dialog.Close

        Item {
            anchors.fill: parent
            Rectangle {
                anchors.centerIn: parent
                width: Math.min(parent.width - 20, 340)
                height: width
                radius: width / 2
                color: telefam.isDarkTheme ? "#2B1517" : "#FCE8E8"
                clip: true

                Image {
                    anchors.fill: parent
                    visible: telefam.otherLocalAvatarUrl.length > 0
                    source: telefam.otherLocalAvatarUrl
                    fillMode: Image.PreserveAspectCrop
                }

                Text {
                    visible: telefam.otherLocalAvatarUrl.length === 0
                    anchors.centerIn: parent
                    text: otherRoot.computeInitials(otherRoot.shownName)
                    color: brandRed
                    font.bold: true
                    font.pixelSize: 72
                }
            }
        }
    }

    // 2. Give Nickname Dialog (Per-viewer only; never modifies other account's full_name)
    Dialog {
        id: nicknameDialog
        title: "Give nickname"
        modal: true
        anchors.centerIn: parent
        width: 400
        standardButtons: Dialog.Cancel | Dialog.Save

        ColumnLayout {
            width: parent.width
            spacing: 10

            Text {
                text: "Only you will see this nickname instead of " + (otherRoot.realFullName.length > 0 ? otherRoot.realFullName : ("@" + otherRoot.usernameVal)) + "'s display name."
                color: subCol
                font.pixelSize: 12
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }

            TextField {
                id: nicknameInput
                Layout.fillWidth: true
                Layout.preferredHeight: 42
                maximumLength: 40
                placeholderText: "Enter nickname (leave blank to clear)"
                onAccepted: {
                    telefam.setOtherUserNickname(nicknameInput.text)
                    nicknameDialog.close()
                }
            }

            Button {
                visible: otherRoot.hasNickname
                text: "Reset to original name"
                flat: true
                onClicked: {
                    telefam.setOtherUserNickname("")
                    nicknameDialog.close()
                }
            }
        }

        onAccepted: telefam.setOtherUserNickname(nicknameInput.text)
    }

    // 3. Block Confirmation Dialog
    Dialog {
        id: blockConfirmDialog
        title: "Block " + otherRoot.shownName + "?"
        modal: true
        anchors.centerIn: parent
        width: 390
        standardButtons: Dialog.Cancel | Dialog.Ok

        Text {
            width: parent.width
            text: "They will no longer be able to view your profile or follow you, and their content will be hidden from your feeds."
            color: subCol
            font.pixelSize: 13
            wrapMode: Text.Wrap
        }

        onAccepted: telefam.toggleOtherBlock()
    }

    // 4. Coming Soon Dialog (Message / Subscribe)
    Dialog {
        id: comingSoonDialog
        title: otherRoot.comingSoonTitle
        modal: true
        anchors.centerIn: parent
        width: 360
        standardButtons: Dialog.Ok

        Text {
            width: parent.width
            text: otherRoot.comingSoonTitle + " is coming soon."
            color: inkCol
            font.pixelSize: 14
            wrapMode: Text.Wrap
        }
    }

    // 5. Multi-Step Report User Dialog (Step 1 Category -> Step 2 Sub-reason & Details -> Step 3 Confirmation)
    Dialog {
        id: reportUserDialog
        visible: telefam.otherReportOpen
        title: telefam.otherReportStep === 3 ? "Report submitted" : ("Report " + telefam.otherReportTargetLabel)
        modal: true
        anchors.centerIn: parent
        width: 460
        height: 490
        standardButtons: Dialog.NoButton
        onRejected: telefam.closeOtherReport()

        ColumnLayout {
            anchors.fill: parent
            spacing: 10

            // Step indicator
            Row {
                visible: telefam.otherReportStep < 3
                spacing: 6
                Text {
                    text: "Step " + telefam.otherReportStep + " of 2"
                    color: brandRed
                    font.bold: true
                    font.pixelSize: 12
                }
                Text {
                    text: telefam.otherReportStep === 1 ? "· Select a reason" : ("· " + otherRoot.currentReportCategoryTitle())
                    color: subCol
                    font.pixelSize: 12
                }
            }

            // Step 1: Select category
            ListView {
                visible: telefam.otherReportStep === 1
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: otherRoot.reportCategories
                delegate: Rectangle {
                    width: ListView.view.width
                    height: 46
                    radius: 10
                    color: step1Mouse.containsMouse ? subtleBg : cardBg
                    border.width: 1
                    border.color: borderCol

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        Text {
                            text: modelData.title
                            color: inkCol
                            font.pixelSize: 13
                            font.bold: true
                            Layout.fillWidth: true
                        }
                        Image {
                            source: "qrc:/telefam/icons/ic_chevron_right.svg"
                            sourceSize.width: 13
                            sourceSize.height: 13
                        }
                    }

                    MouseArea {
                        id: step1Mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: telefam.selectOtherReportCategory(modelData.key)
                    }
                }
            }

            // Step 2: Sub-reason & additional details
            ColumnLayout {
                visible: telefam.otherReportStep === 2
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 8

                Text {
                    text: "Choose specific detail (optional):"
                    color: subCol
                    font.pixelSize: 12
                }

                Repeater {
                    model: otherRoot.currentReportSubReasons()
                    delegate: Rectangle {
                        readonly property bool chosen: telefam.otherReportSubReason === modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 40
                        radius: 10
                        color: chosen ? (telefam.isDarkTheme ? "#2B1517" : "#FEF2F2") : cardBg
                        border.width: 1
                        border.color: chosen ? brandRed : borderCol

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            Text {
                                text: modelData
                                color: inkCol
                                font.pixelSize: 13
                                font.bold: chosen
                                Layout.fillWidth: true
                            }
                            Rectangle {
                                width: 16; height: 16; radius: 8
                                color: chosen ? brandRed : "transparent"
                                border.width: 1.5
                                border.color: chosen ? brandRed : borderCol
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: telefam.selectOtherReportSubReason(modelData)
                        }
                    }
                }

                Text {
                    text: "Additional details (optional):"
                    color: subCol
                    font.pixelSize: 12
                }

                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    TextArea {
                        id: reportDetailsArea
                        placeholderText: "Provide context to help moderation..."
                        wrapMode: TextArea.Wrap
                        text: telefam.otherReportDetails
                        onTextChanged: {
                            if (text !== telefam.otherReportDetails) {
                                telefam.setOtherReportDetails(text)
                            }
                        }
                    }
                }

                Text {
                    visible: telefam.otherReportError.length > 0
                    text: telefam.otherReportError
                    color: brandRed
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }
            }

            // Step 3: Confirmation
            ColumnLayout {
                visible: telefam.otherReportStep === 3
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 12

                Item { Layout.fillHeight: true }
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    width: 60; height: 60; radius: 30
                    color: "#2216A34A"
                    Image {
                        anchors.centerIn: parent
                        source: "qrc:/telefam/icons/ic_check.svg"
                        sourceSize.width: 26
                        sourceSize.height: 26
                    }
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Thank you for your report"
                    color: inkCol
                    font.bold: true
                    font.pixelSize: 16
                }
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: "Our safety team will review this account against Telefam community guidelines."
                    color: subCol
                    font.pixelSize: 13
                    wrapMode: Text.Wrap
                }
                Item { Layout.fillHeight: true }
            }

            // Dialog footer actions
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Button {
                    visible: telefam.otherReportStep === 2
                    text: "Back"
                    onClicked: telefam.backOtherReportStep()
                }
                Item { Layout.fillWidth: true }
                Button {
                    visible: telefam.otherReportStep < 3
                    text: "Cancel"
                    onClicked: telefam.closeOtherReport()
                }
                Button {
                    visible: telefam.otherReportStep === 2
                    enabled: !telefam.otherReportSubmitting
                    Layout.preferredHeight: 38
                    Layout.preferredWidth: 130
                    background: Rectangle {
                        radius: 19
                        color: telefam.otherReportSubmitting ? subCol : brandRed
                    }
                    contentItem: Text {
                        text: telefam.otherReportSubmitting ? "Submitting..." : "Submit Report"
                        color: "#FFFFFF"
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: telefam.submitOtherReport()
                }
                Button {
                    visible: telefam.otherReportStep === 3
                    Layout.preferredHeight: 38
                    Layout.preferredWidth: 100
                    background: Rectangle { radius: 19; color: brandRed }
                    contentItem: Text {
                        text: "Done"
                        color: "#FFFFFF"
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: telefam.closeOtherReport()
                }
            }
        }
    }

    // 6. Followers / Following Connections Modal (tapping a user pushes onto OtherProfileStack)
    Dialog {
        id: otherConnectionsDialog
        visible: telefam.otherConnectionsMode.length > 0
        title: telefam.otherConnectionsMode === "followers" ? "Followers" : "Following"
        modal: true
        anchors.centerIn: parent
        width: 460
        height: 520
        standardButtons: Dialog.Close
        onRejected: telefam.closeOtherConnections()
        onClosed: telefam.closeOtherConnections()

        ColumnLayout {
            anchors.fill: parent
            spacing: 10

            BusyIndicator {
                visible: telefam.otherConnectionsLoading && telefam.otherConnectionsUsers.length === 0
                running: visible
                Layout.alignment: Qt.AlignHCenter
            }

            Text {
                visible: !telefam.otherConnectionsLoading && telefam.otherConnectionsUsers.length === 0
                text: telefam.otherConnectionsMode === "followers" ? "No followers yet" : "Not following anyone yet"
                color: subCol
                Layout.alignment: Qt.AlignHCenter
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 8
                model: telefam.otherConnectionsUsers
                delegate: Rectangle {
                    width: ListView.view.width
                    height: 68
                    radius: 12
                    color: cardBg
                    border.width: 1
                    border.color: borderCol

                    readonly property string uShownName: telefam.displayNameForUser(modelData.user_id || "", modelData.full_name || "")

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 12

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            RowLayout {
                                anchors.fill: parent
                                spacing: 12

                                Rectangle {
                                    Layout.preferredWidth: 42
                                    Layout.preferredHeight: 42
                                    radius: 21
                                    color: telefam.isDarkTheme ? "#162B3D" : "#EAF2FA"
                                    Text {
                                        anchors.centerIn: parent
                                        text: otherRoot.computeInitials(uShownName)
                                        color: telefam.isDarkTheme ? "#5FA8E8" : "#1D4ED8"
                                        font.bold: true
                                        font.pixelSize: 13
                                    }
                                }

                                Column {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        text: uShownName
                                        color: inkCol
                                        font.bold: true
                                        font.pixelSize: 14
                                        elide: Text.ElideRight
                                        width: parent.width
                                    }
                                    Text {
                                        text: "@" + (modelData.username || "")
                                        color: subCol
                                        font.pixelSize: 12
                                        elide: Text.ElideRight
                                        width: parent.width
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    var uid = modelData.user_id || ""
                                    telefam.closeOtherConnections()
                                    if (uid.length > 0) {
                                        telefam.openUserProfile(uid)
                                    }
                                }
                            }
                        }

                        Button {
                            id: otherConnFollowBtn
                            visible: !(modelData.is_self)
                            readonly property string rel: modelData.relationship || "follow"
                            Layout.preferredHeight: 34
                            Layout.preferredWidth: Math.max(90, otherRelTxt.implicitWidth + 24)
                            background: Rectangle {
                                radius: 17
                                color: otherConnFollowBtn.rel === "friends"
                                       ? (telefam.isDarkTheme ? "#1E1315" : "#FFF5F5")
                                       : (otherConnFollowBtn.rel === "following" ? "transparent" : brandRed)
                                border.width: (otherConnFollowBtn.rel === "friends" || otherConnFollowBtn.rel === "following") ? 1 : 0
                                border.color: otherConnFollowBtn.rel === "friends" ? brandRed : borderCol
                            }
                            contentItem: Text {
                                id: otherRelTxt
                                text: {
                                    if (otherConnFollowBtn.rel === "friends") return "Friends"
                                    if (otherConnFollowBtn.rel === "following") return "Following"
                                    if (otherConnFollowBtn.rel === "follow_back") return "Follow back"
                                    return "Follow"
                                }
                                color: otherConnFollowBtn.rel === "friends" ? brandRed : (otherConnFollowBtn.rel === "following" ? subCol : "#FFFFFF")
                                font.bold: true
                                font.pixelSize: 12
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            onClicked: telefam.toggleOtherConnectionFollow(modelData.user_id || "")
                        }
                    }
                }
            }
        }
    }

    // 7. Photo / Text Post Viewer Modal
    Dialog {
        id: otherViewerDialog
        readonly property var curItem: telefam.otherActiveViewerItem || ({})
        readonly property bool hasItem: !!(curItem && curItem.post_id && curItem.post_id.length > 0)
        readonly property var mediaUrls: (curItem && curItem.resolved_media_urls) ? curItem.resolved_media_urls : []
        visible: hasItem
        title: otherRoot.shownName
        modal: true
        anchors.centerIn: parent
        width: 560
        height: 540
        standardButtons: Dialog.Close
        onRejected: telefam.closeOtherGridViewer()
        onClosed: telefam.closeOtherGridViewer()

        ColumnLayout {
            anchors.fill: parent
            spacing: 10

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 12
                color: otherViewerDialog.mediaUrls.length > 0
                       ? "#000000"
                       : (otherViewerDialog.curItem.bg_color_hex || "#C81010")
                clip: true

                Image {
                    anchors.fill: parent
                    visible: otherViewerDialog.mediaUrls.length > 0
                    source: {
                        if (otherViewerDialog.mediaUrls.length === 0) return ""
                        var idx = Math.max(0, Math.min(otherRoot.viewerPhotoIndex, otherViewerDialog.mediaUrls.length - 1))
                        return otherViewerDialog.mediaUrls[idx]
                    }
                    fillMode: Image.PreserveAspectFit
                }

                Text {
                    anchors.centerIn: parent
                    visible: otherViewerDialog.mediaUrls.length === 0
                    width: parent.width - 40
                    text: otherViewerDialog.curItem.body || ""
                    color: "#FFFFFF"
                    font.bold: true
                    font.pixelSize: 20
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                }

                Row {
                    visible: otherViewerDialog.mediaUrls.length > 1
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottomMargin: 10
                    spacing: 10
                    Button {
                        text: "<"
                        enabled: otherRoot.viewerPhotoIndex > 0
                        onClicked: otherRoot.viewerPhotoIndex--
                    }
                    Text {
                        text: (otherRoot.viewerPhotoIndex + 1) + " / " + otherViewerDialog.mediaUrls.length
                        color: "#FFFFFF"
                        font.bold: true
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Button {
                        text: ">"
                        enabled: otherRoot.viewerPhotoIndex < otherViewerDialog.mediaUrls.length - 1
                        onClicked: otherRoot.viewerPhotoIndex++
                    }
                }
            }

            Text {
                visible: otherViewerDialog.mediaUrls.length > 0 && (otherViewerDialog.curItem.body || "").length > 0
                text: otherViewerDialog.curItem.body || ""
                color: inkCol
                font.pixelSize: 13
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Button {
                    text: (otherViewerDialog.curItem.is_liked ? "Liked (" : "Like (") + telefam.formatFeedCount(Number(otherViewerDialog.curItem.likes_count || 0)) + ")"
                    onClicked: telefam.toggleOtherPostLike(otherViewerDialog.curItem.post_id || "")
                }

                Button {
                    text: otherViewerDialog.curItem.is_saved ? "Saved" : "Save"
                    onClicked: telefam.toggleOtherPostSave(otherViewerDialog.curItem.post_id || "")
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: telefam.formatFeedCount(Number(otherViewerDialog.curItem.views_count || 0)) + " views"
                    color: subCol
                    font.pixelSize: 12
                }
            }
        }
    }
}
