import QtQuick 2.15
import QtQuick.Window 2.15

Item {
    id: mood
    property int variant: 0
    property string label
    implicitWidth: 120
    implicitHeight: width * 1.26

    Canvas {
        id: art
        readonly property int shape: mood.variant % 8
        readonly property real density: Math.max(1, app.unit * Screen.devicePixelRatio)
        width: Math.max(144, Math.round(mood.width * 1.2 * density))
        height: Math.max(164, Math.round(mood.height * density))
        x: -0.1 * mood.width
        transform: Scale {
            xScale: 1.2 * mood.width / art.width
            yScale: mood.height / art.height
        }
        antialiasing: true
        onShapeChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        function symbol(g) {
            g.beginPath()
            switch (shape) {
            case 0: // Sunrise
                for (var ray = 0; ray < 9; ++ray) {
                    var a = Math.PI * ray / 8
                    var r = ray % 2 ? 20 : 27
                    g.lineTo(-Math.cos(a - 0.18) * 14, 8 - Math.sin(a - 0.18) * 14)
                    g.lineTo(-Math.cos(a) * r, 8 - Math.sin(a) * r)
                }
                g.lineTo(24, 11)
                g.lineTo(-25, 11)
                g.closePath()
                g.moveTo(-19, 15)
                g.quadraticCurveTo(0, 25, 18, 15)
                break
            case 1: // Lightning
                g.moveTo(6, -26)
                g.lineTo(-24, 5)
                g.quadraticCurveTo(-27, 9, -18, 8)
                g.lineTo(-6, 6)
                g.lineTo(-13, 26)
                g.lineTo(21, -6)
                g.quadraticCurveTo(25, -10, 17, -9)
                g.lineTo(6, -7)
                g.lineTo(17, -26)
                break
            case 2: // Raindrop
                g.moveTo(7, -25)
                g.bezierCurveTo(7, -12, 21, -5, 18, 9)
                g.bezierCurveTo(15, 30, -19, 28, -19, 8)
                g.quadraticCurveTo(-21, -5, 7, -25)
                break
            case 3: // Bloom
                g.rotate(0.25)
                g.moveTo(9, -5)
                for (var petal = 0; petal < 6; ++petal) {
                    g.bezierCurveTo(30, -16, 30, 16, 9, 5)
                    g.rotate(Math.PI / 3)
                }
                g.rotate(-0.25)
                break
            case 4: // Heart
                g.moveTo(0, -11)
                g.bezierCurveTo(-12, -32, -40, -7, -15, 11)
                g.lineTo(-1, 23)
                g.bezierCurveTo(45, -9, 11, -34, 0, -11)
                break
            case 5: // Record
                g.arc(0, 0, 23, 0, Math.PI * 2)
                g.moveTo(5, 0)
                g.arc(0, 0, 5, 0, -Math.PI * 2, true)
                break
            case 6: // Paper plane
                g.moveTo(-27, -2)
                g.lineTo(25, -23)
                g.lineTo(15, 20)
                g.lineTo(-6, 9)
                g.lineTo(13, -11)
                g.lineTo(-13, 4)
                break
            default: // Moon
                g.moveTo(7, -23)
                g.bezierCurveTo(-16, -24, -27, -3, -15, 14)
                g.bezierCurveTo(-6, 28, 15, 24, 22, 8)
                g.bezierCurveTo(4, 17, -10, -11, 7, -23)
            }
            g.closePath()
        }

        onPaint: {
            var g = getContext("2d")
            g.reset()
            g.scale(width / 144, height / 164)
            var hue = [0.984, 0.683, 0.539, 0.378, 0.928, 0.104, 0.474, 0.748][shape]
            function ink(tone, lightness, alpha) {
                return Qt.hsla((1 + hue + tone) % 1, 0.95, lightness, alpha)
            }

            // A translucent crest extends past the hit area so the colours flow together.
            var light = g.createRadialGradient(89, 39, 3, 89, 39, 113)
            light.addColorStop(0, ink(-0.034, 0.62, 1))
            light.addColorStop(0.35, ink(0, 0.45, 0.87))
            light.addColorStop(0.74, ink(0.016, 0.24, 0.56))
            light.addColorStop(1, ink(0.022, 0.1, 0))
            g.fillStyle = light
            g.beginPath()
            g.moveTo(0, 82)
            g.bezierCurveTo(36, 76, 83, -23, 136, 74)
            g.lineTo(144, 164)
            g.lineTo(0, 164)
            g.fill()
            var rim = g.createLinearGradient(25, 57, 134, 83)
            rim.addColorStop(0, ink(0, 0.6, 0))
            rim.addColorStop(0.55, ink(-0.02, 0.97, 0.82))
            rim.addColorStop(1, ink(0, 0.7, 0))
            g.strokeStyle = rim
            g.lineWidth = 1.2
            g.beginPath()
            g.moveTo(0, 82)
            g.bezierCurveTo(36, 76, 83, -23, 136, 74)
            g.stroke()
            g.globalCompositeOperation = "destination-in"
            var haze = g.createLinearGradient(0, 0, 144, 0)
            haze.addColorStop(0, "transparent")
            haze.addColorStop(0.4, "white")
            haze.addColorStop(0.8, "white")
            haze.addColorStop(1, "transparent")
            g.fillStyle = haze
            g.fillRect(0, 0, 144, 164)
            var fade = g.createLinearGradient(0, 36, 0, 136)
            fade.addColorStop(0, "white")
            fade.addColorStop(0.45, "#9affffff")
            fade.addColorStop(1, "transparent")
            g.fillStyle = fade
            g.fillRect(0, 0, 144, 164)
            g.globalCompositeOperation = "source-over"

            g.translate(72, 34)
            var glow = g.createRadialGradient(0, 0, 2, 0, 0, 34)
            glow.addColorStop(0, ink(-0.03, 0.64, 0.82))
            glow.addColorStop(0.62, ink(-0.02, 0.6, 0.2))
            glow.addColorStop(1, ink(0, 0.56, 0))
            g.fillStyle = glow
            g.fillRect(-34, -34, 68, 68)
            g.rotate(-0.12)
            g.lineJoin = "round"
            var body = g.createLinearGradient(-18, -21, 17, 18)
            body.addColorStop(0, ink(-0.08, 0.89, 1))
            body.addColorStop(0.32, ink(-0.03, 0.69, 1))
            body.addColorStop(0.63, ink(0.015, 0.54, 1))
            body.addColorStop(1, ink(-0.025, 0.78, 1))
            g.translate(0.8, 2.3)
            symbol(g)
            g.fillStyle = ink(0.04, 0.32, 1)
            g.fill()
            g.translate(-0.8, -2.3)
            symbol(g)
            g.fillStyle = body
            g.fill()
            g.lineWidth = 1
            g.strokeStyle = ink(-0.02, 0.94, 0.76)
            g.stroke()
        }
    }

    Text {
        anchors.top: parent.top
        anchors.topMargin: Math.round(mood.height * 0.43)
        anchors.horizontalCenter: parent.horizontalCenter
        width: mood.width - 6
        color: "white"
        font.pixelSize: Math.min(15, Math.round(mood.width * 0.12))
        font.weight: Font.Medium
        font.letterSpacing: -0.25
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        maximumLineCount: 3
        elide: Text.ElideRight
        text: mood.label
    }
}
