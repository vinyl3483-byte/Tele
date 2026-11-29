import QtQuick

Item {
    id: root
    property string animPreset: "pigeon_wave"
    property string emoji: "🕊️"
    property color primaryColor: "#4C9EEB"
    property color secondaryColor: "#8B5CF6"
    property color accentColor: "#22C55E"
    property bool running: true
    property real phase: 0.0

    NumberAnimation on phase {
        from: 0.0
        to: Math.PI * 2.0
        duration: 1500
        loops: Animation.Infinite
        running: root.running && root.visible
        onStopped: root.phase = 0.0
    }

    onPhaseChanged: stickerCanvas.requestPaint()
    onAnimPresetChanged: stickerCanvas.requestPaint()
    onPrimaryColorChanged: stickerCanvas.requestPaint()
    onSecondaryColorChanged: stickerCanvas.requestPaint()
    onAccentColorChanged: stickerCanvas.requestPaint()

    Canvas {
        id: stickerCanvas
        anchors.fill: parent
        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            var s = Math.min(width, height)
            if (s <= 4) return
            var cx = width * 0.5
            var cy = height * 0.54
            var p = root.phase

            if (root.animPreset === "pigeon_wave") {
                ctx.save()
                ctx.translate(cx, cy + Math.sin(p) * (s * 0.025))

                // Purple shirt / torso
                ctx.fillStyle = "#8B3DFF"
                ctx.strokeStyle = "#FFFFFF"
                ctx.lineWidth = Math.max(1.5, s * 0.022)
                ctx.beginPath()
                ctx.moveTo(-s * 0.24, s * 0.34)
                ctx.quadraticCurveTo(-s * 0.28, s * 0.06, -s * 0.14, -s * 0.02)
                ctx.lineTo(s * 0.16, -s * 0.02)
                ctx.quadraticCurveTo(s * 0.28, s * 0.08, s * 0.24, s * 0.34)
                ctx.closePath()
                ctx.fill()
                ctx.stroke()

                // Right wing resting
                ctx.fillStyle = "#5B9BD5"
                ctx.beginPath()
                ctx.ellipse(s * 0.18, s * 0.14, s * 0.07, s * 0.17, -0.22, 0, Math.PI * 2)
                ctx.fill()
                ctx.stroke()

                // Pigeon head & neck
                ctx.fillStyle = "#4A8FD2"
                ctx.beginPath()
                ctx.ellipse(0, -s * 0.14, s * 0.16, s * 0.21, 0, 0, Math.PI * 2)
                ctx.fill()
                ctx.stroke()

                // Lighter chest highlight
                ctx.fillStyle = "#74B0E8"
                ctx.beginPath()
                ctx.ellipse(s * 0.02, -s * 0.08, s * 0.09, s * 0.11, 0, 0, Math.PI * 2)
                ctx.fill()

                // Eyes (orange iris + black pupil)
                var eyePositions = [-s * 0.055, s * 0.055]
                for (var i = 0; i < 2; ++i) {
                    ctx.fillStyle = "#F59E0B"
                    ctx.beginPath()
                    ctx.arc(eyePositions[i], -s * 0.20, s * 0.042, 0, Math.PI * 2)
                    ctx.fill()
                    ctx.fillStyle = "#111827"
                    ctx.beginPath()
                    ctx.arc(eyePositions[i], -s * 0.20, s * 0.021, 0, Math.PI * 2)
                    ctx.fill()
                    ctx.fillStyle = "#FFFFFF"
                    ctx.beginPath()
                    ctx.arc(eyePositions[i] + s * 0.01, -s * 0.21, s * 0.008, 0, Math.PI * 2)
                    ctx.fill()
                }

                // Beak + cere
                ctx.fillStyle = "#CBD5E1"
                ctx.beginPath()
                ctx.ellipse(0, -s * 0.15, s * 0.04, s * 0.024, 0, 0, Math.PI * 2)
                ctx.fill()
                ctx.fillStyle = "#334155"
                ctx.beginPath()
                ctx.moveTo(-s * 0.032, -s * 0.13)
                ctx.lineTo(s * 0.032, -s * 0.13)
                ctx.lineTo(0, -s * 0.075)
                ctx.closePath()
                ctx.fill()

                // Green scarf with hanging tail
                ctx.fillStyle = "#16A34A"
                ctx.strokeStyle = "#FFFFFF"
                ctx.beginPath()
                ctx.ellipse(0, s * 0.01, s * 0.19, s * 0.055, 0, 0, Math.PI * 2)
                ctx.fill()
                ctx.stroke()

                ctx.beginPath()
                ctx.moveTo(-s * 0.04, s * 0.03)
                ctx.quadraticCurveTo(s * 0.08, s * 0.16, s * 0.11, s * 0.29)
                ctx.lineTo(s * 0.01, s * 0.30)
                ctx.quadraticCurveTo(-s * 0.03, s * 0.16, -s * 0.09, s * 0.04)
                ctx.closePath()
                ctx.fill()
                ctx.stroke()

                // Waving hand/wing on left
                ctx.save()
                ctx.translate(-s * 0.20, s * 0.10)
                ctx.rotate(-0.35 + Math.sin(p * 2.0) * 0.38)
                ctx.fillStyle = "#62A3DF"
                ctx.strokeStyle = "#FFFFFF"
                ctx.beginPath()
                ctx.ellipse(0, -s * 0.11, s * 0.055, s * 0.125, -0.1, 0, Math.PI * 2)
                ctx.fill()
                ctx.stroke()
                ctx.restore()

                ctx.restore()
            } else {
                // Dynamic transparent autoplay sticker/gif/clip emblem animation
                ctx.save()
                var bob = Math.sin(p) * (s * 0.04)
                var scalePulse = 1.0 + Math.sin(p * 2.0) * 0.06
                ctx.translate(cx, cy - s * 0.04 + bob)
                ctx.scale(scalePulse, scalePulse)

                // Soft glowing aurora ring (no opaque card background)
                var grad = ctx.createRadialGradient(0, 0, s * 0.05, 0, 0, s * 0.42)
                grad.addColorStop(0.0, Qt.rgba(root.primaryColor.r, root.primaryColor.g, root.primaryColor.b, 0.36))
                grad.addColorStop(0.65, Qt.rgba(root.secondaryColor.r, root.secondaryColor.g, root.secondaryColor.b, 0.20))
                grad.addColorStop(1.0, "rgba(0,0,0,0)")
                ctx.fillStyle = grad
                ctx.beginPath()
                ctx.arc(0, 0, s * 0.42, 0, Math.PI * 2)
                ctx.fill()

                // Orbiting sparkle dots
                for (var k = 0; k < 4; ++k) {
                    var ang = p + k * (Math.PI * 0.5)
                    var sx = Math.cos(ang) * (s * 0.31)
                    var sy = Math.sin(ang) * (s * 0.28)
                    ctx.fillStyle = k % 2 === 0 ? root.accentColor : root.primaryColor
                    ctx.beginPath()
                    ctx.arc(sx, sy, s * 0.032, 0, Math.PI * 2)
                    ctx.fill()
                }

                // Crisp central animated sticker glyph
                ctx.font = Math.round(s * 0.48) + "px sans-serif"
                ctx.textAlign = "center"
                ctx.textBaseline = "middle"
                ctx.fillText(root.emoji || "✨", 0, s * 0.03)
                ctx.restore()
            }
        }
    }
}
