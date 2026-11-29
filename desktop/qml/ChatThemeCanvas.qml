import QtQuick

Item {
    id: root
    property var themeSpec: telefam.chatThemeById(telefam.activeChatThemeId)
    property bool isDark: telefam.isDarkTheme
    property bool compactPreview: false

    readonly property var palette: {
        var spec = themeSpec || {}
        return isDark ? (spec.dark || {}) : (spec.light || {})
    }
    readonly property string doodleStyle: (themeSpec && themeSpec.doodle_style) ? themeSpec.doodle_style : "classic_icons"

    onThemeSpecChanged: doodleCanvas.requestPaint()
    onIsDarkChanged: doodleCanvas.requestPaint()
    onCompactPreviewChanged: doodleCanvas.requestPaint()
    onWidthChanged: doodleCanvas.requestPaint()
    onHeightChanged: doodleCanvas.requestPaint()

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: palette.wallpaperTop || (isDark ? "#121C27" : "#EEF3F8") }
            GradientStop { position: 1.0; color: palette.wallpaperBottom || (isDark ? "#0D151F" : "#E1EAF4") }
        }
    }

    Canvas {
        id: doodleCanvas
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative

        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            if (width <= 4 || height <= 4) return

            var strokeHex = palette.patternStroke || "#88A4C2"
            var accentHex = palette.patternAccent || "#5D89B8"
            var strokeAlpha = isDark ? 0.50 : 0.32
            var accentAlpha = isDark ? 0.42 : 0.26
            var step = compactPreview ? 50 : 108
            var cols = Math.floor(width / step) + 2
            var rows = Math.floor(height / step) + 2
            var lw = compactPreview ? 1.2 : 1.75
            var rSize = step * 0.27

            ctx.lineCap = "round"
            ctx.lineJoin = "round"
            ctx.lineWidth = lw

            for (var row = 0; row <= rows; row++) {
                for (var col = 0; col <= cols; col++) {
                    var cx = col * step + (row % 2 === 1 ? step * 0.45 : 14)
                    var cy = row * step + 16
                    var seed = (row * 7 + col * 13) % 5
                    var usePrimary = (row + col) % 2 === 0
                    ctx.strokeStyle = usePrimary ? strokeHex : accentHex
                    ctx.fillStyle = ctx.strokeStyle
                    ctx.globalAlpha = usePrimary ? strokeAlpha : accentAlpha

                    drawMotif(ctx, doodleStyle, cx, cy, rSize, seed)
                }
            }
            ctx.globalAlpha = 1.0
        }

        function drawMotif(ctx, style, cx, cy, r, seed) {
            if (style === "classic_icons") {
                if (seed === 0) {
                    ctx.beginPath()
                    ctx.arc(cx, cy, r * 0.52, 0.2 * Math.PI, 1.8 * Math.PI)
                    ctx.lineTo(cx - r * 0.45, cy + r * 0.62)
                    ctx.closePath()
                    ctx.stroke()
                } else if (seed === 1) {
                    ctx.beginPath()
                    ctx.arc(cx, cy, r * 0.52, 0, Math.PI * 2)
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.arc(cx - r * 0.16, cy - r * 0.1, r * 0.06, 0, Math.PI * 2)
                    ctx.arc(cx + r * 0.16, cy - r * 0.1, r * 0.06, 0, Math.PI * 2)
                    ctx.fill()
                    ctx.beginPath()
                    ctx.arc(cx, cy + r * 0.05, r * 0.25, 0.1 * Math.PI, 0.9 * Math.PI)
                    ctx.stroke()
                } else if (seed === 2) {
                    drawStar(ctx, cx, cy, r * 0.56)
                } else if (seed === 3) {
                    drawHeart(ctx, cx, cy, r * 0.52)
                } else {
                    ctx.beginPath()
                    ctx.arc(cx, cy, r * 0.56, 0.25 * Math.PI, 1.75 * Math.PI)
                    ctx.stroke()
                }
            } else if (style === "nature_meadow") {
                if (seed === 0 || seed === 2) {
                    for (var i = 0; i < 6; i++) {
                        var ang = i * Math.PI / 3
                        ctx.beginPath()
                        ctx.arc(cx + Math.cos(ang) * r * 0.34, cy + Math.sin(ang) * r * 0.34, r * 0.2, 0, Math.PI * 2)
                        ctx.stroke()
                    }
                    ctx.beginPath()
                    ctx.arc(cx, cy, r * 0.13, 0, Math.PI * 2)
                    ctx.stroke()
                } else if (seed === 1) {
                    ctx.beginPath()
                    ctx.moveTo(cx - r * 0.55, cy + r * 0.4)
                    ctx.quadraticCurveTo(cx, cy - r * 0.75, cx + r * 0.55, cy - r * 0.2)
                    ctx.quadraticCurveTo(cx + r * 0.05, cy + r * 0.65, cx - r * 0.55, cy + r * 0.4)
                    ctx.stroke()
                } else {
                    ctx.beginPath()
                    ctx.arc(cx, cy, r * 0.45, 0, Math.PI * 2)
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.moveTo(cx, cy - r * 0.45)
                    ctx.lineTo(cx, cy + r * 0.45)
                    ctx.stroke()
                }
            } else if (style === "winter_snow") {
                if (seed % 2 === 0) {
                    for (var k = 0; k < 6; k++) {
                        var a = k * Math.PI / 3
                        ctx.beginPath()
                        ctx.moveTo(cx, cy)
                        ctx.lineTo(cx + Math.cos(a) * r * 0.72, cy + Math.sin(a) * r * 0.72)
                        ctx.stroke()
                    }
                } else if (seed === 1) {
                    ctx.beginPath()
                    ctx.arc(cx, cy - r * 0.3, r * 0.24, 0, Math.PI * 2)
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.arc(cx, cy + r * 0.28, r * 0.36, 0, Math.PI * 2)
                    ctx.stroke()
                } else {
                    drawDiamond(ctx, cx, cy, r * 0.55)
                }
            } else if (style === "ocean_crystal") {
                if (seed === 0 || seed === 3) {
                    drawDiamond(ctx, cx, cy, r * 0.6)
                } else if (seed === 1) {
                    ctx.beginPath()
                    ctx.moveTo(cx - r * 0.7, cy)
                    ctx.quadraticCurveTo(cx - r * 0.35, cy - r * 0.3, cx, cy)
                    ctx.quadraticCurveTo(cx + r * 0.35, cy + r * 0.3, cx + r * 0.7, cy)
                    ctx.stroke()
                } else {
                    ctx.beginPath()
                    ctx.arc(cx, cy, r * 0.34, 0, Math.PI * 2)
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.arc(cx + r * 0.45, cy - r * 0.38, r * 0.16, 0, Math.PI * 2)
                    ctx.stroke()
                }
            } else if (style === "math_chalkboard") {
                var formulas = ["E=mc²", "f(x)", "πr²", "∫dx", "a²+b²"]
                ctx.font = "italic bold " + (compactPreview ? 8 : 13) + "px sans-serif"
                ctx.fillText(formulas[seed % formulas.length], cx - r * 0.65, cy + r * 0.2)
            } else if (style === "floral_crystal") {
                if (seed === 0 || seed === 2) {
                    ctx.beginPath()
                    ctx.moveTo(cx, cy - r * 0.55)
                    ctx.lineTo(cx + r * 0.22, cy - r * 0.12)
                    ctx.lineTo(cx + r * 0.22, cy + r * 0.35)
                    ctx.lineTo(cx, cy + r * 0.52)
                    ctx.lineTo(cx - r * 0.22, cy + r * 0.35)
                    ctx.lineTo(cx - r * 0.22, cy - r * 0.12)
                    ctx.closePath()
                    ctx.stroke()
                } else if (seed === 1) {
                    drawStar(ctx, cx, cy, r * 0.5)
                } else {
                    ctx.beginPath()
                    ctx.moveTo(cx - r * 0.34, cy - r * 0.35)
                    ctx.lineTo(cx, cy + r * 0.3)
                    ctx.lineTo(cx + r * 0.34, cy - r * 0.35)
                    ctx.quadraticCurveTo(cx, cy + r * 0.6, cx - r * 0.34, cy - r * 0.35)
                    ctx.stroke()
                }
            } else if (style === "hearts_kawaii") {
                if (seed === 0 || seed === 3) {
                    drawHeart(ctx, cx, cy, r * 0.58)
                } else if (seed === 1) {
                    ctx.beginPath()
                    ctx.arc(cx, cy + r * 0.12, r * 0.34, 0, Math.PI * 2)
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.ellipse(cx - r * 0.18, cy - r * 0.45, r * 0.12, r * 0.28, 0, 0, Math.PI * 2)
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.ellipse(cx + r * 0.18, cy - r * 0.45, r * 0.12, r * 0.28, 0, 0, Math.PI * 2)
                    ctx.stroke()
                } else {
                    drawStar(ctx, cx, cy, r * 0.46)
                }
            } else if (style === "festive_hearth") {
                if (seed === 0 || seed === 2) {
                    ctx.beginPath()
                    ctx.moveTo(cx, cy - r * 0.65)
                    ctx.lineTo(cx + r * 0.5, cy + r * 0.35)
                    ctx.lineTo(cx - r * 0.5, cy + r * 0.35)
                    ctx.closePath()
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.moveTo(cx, cy + r * 0.35)
                    ctx.lineTo(cx, cy + r * 0.6)
                    ctx.stroke()
                } else if (seed === 1) {
                    ctx.strokeRect(cx - r * 0.4, cy - r * 0.35, r * 0.8, r * 0.72)
                    ctx.beginPath()
                    ctx.moveTo(cx, cy - r * 0.35)
                    ctx.lineTo(cx, cy + r * 0.37)
                    ctx.moveTo(cx - r * 0.4, cy)
                    ctx.lineTo(cx + r * 0.4, cy)
                    ctx.stroke()
                } else {
                    drawStar(ctx, cx, cy, r * 0.48)
                }
            } else if (style === "retro_arcade") {
                if (seed === 0 || seed === 3) {
                    ctx.strokeRect(cx - r * 0.56, cy - r * 0.32, r * 1.12, r * 0.64)
                    ctx.beginPath()
                    ctx.moveTo(cx - r * 0.32, cy)
                    ctx.lineTo(cx - r * 0.12, cy)
                    ctx.moveTo(cx - r * 0.22, cy - r * 0.1)
                    ctx.lineTo(cx - r * 0.22, cy + r * 0.1)
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.arc(cx + r * 0.26, cy - r * 0.08, r * 0.08, 0, Math.PI * 2)
                    ctx.arc(cx + r * 0.36, cy + r * 0.1, r * 0.08, 0, Math.PI * 2)
                    ctx.stroke()
                } else if (seed === 1) {
                    ctx.strokeRect(cx - r * 0.45, cy - r * 0.45, r * 0.42, r * 0.42)
                    ctx.strokeRect(cx - r * 0.03, cy - r * 0.45, r * 0.42, r * 0.42)
                    ctx.strokeRect(cx - r * 0.03, cy - r * 0.03, r * 0.42, r * 0.42)
                } else {
                    ctx.beginPath()
                    ctx.arc(cx, cy, r * 0.48, 0.2 * Math.PI, 1.8 * Math.PI)
                    ctx.lineTo(cx, cy)
                    ctx.closePath()
                    ctx.stroke()
                }
            } else {
                // telefam_sparkles
                if (seed === 0 || seed === 3) {
                    drawHeart(ctx, cx, cy, r * 0.55)
                } else if (seed === 1) {
                    drawStar(ctx, cx, cy, r * 0.55)
                } else {
                    ctx.beginPath()
                    ctx.arc(cx, cy, r * 0.42, 0, Math.PI * 2)
                    ctx.stroke()
                }
            }
        }

        function drawStar(ctx, cx, cy, r) {
            ctx.beginPath()
            ctx.moveTo(cx, cy - r)
            ctx.quadraticCurveTo(cx, cy, cx + r, cy)
            ctx.quadraticCurveTo(cx, cy, cx, cy + r)
            ctx.quadraticCurveTo(cx, cy, cx - r, cy)
            ctx.quadraticCurveTo(cx, cy, cx, cy - r)
            ctx.stroke()
        }

        function drawDiamond(ctx, cx, cy, r) {
            ctx.beginPath()
            ctx.moveTo(cx, cy - r)
            ctx.lineTo(cx + r * 0.72, cy)
            ctx.lineTo(cx, cy + r)
            ctx.lineTo(cx - r * 0.72, cy)
            ctx.closePath()
            ctx.stroke()
        }

        function drawHeart(ctx, cx, cy, r) {
            ctx.beginPath()
            ctx.moveTo(cx, cy + r * 0.75)
            ctx.bezierCurveTo(cx - r * 1.15, cy + r * 0.1, cx - r * 0.9, cy - r * 0.85, cx, cy - r * 0.25)
            ctx.bezierCurveTo(cx + r * 0.9, cy - r * 0.85, cx + r * 1.15, cy + r * 0.1, cx, cy + r * 0.75)
            ctx.stroke()
        }
    }
}
