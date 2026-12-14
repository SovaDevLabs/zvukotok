import QtQuick 2.12

Item {
    id: wave
    property bool playing: false
    property color accent: "#f40371"
    clip: true

    // Keep the soft artwork at a fixed resolution. Only its transform moves.
    Canvas {
        id: backdrop
        width: 240
        height: 300
        smooth: true
        transform: Scale {
            xScale: wave.width / backdrop.width
            yScale: wave.height / backdrop.height
        }
        transformOrigin: Item.Center
        property color tint: wave.accent
        onTintChanged: requestPaint()

        function hue(offset, lightness, alpha) {
            var h = (tint.hslHue + offset + 1) % 1
            return Qt.hsla(h, tint.hslSaturation, lightness, alpha)
        }

        onPaint: {
            var g = getContext("2d")
            g.reset()
            var base = g.createLinearGradient(0, 0, 0, height)
            base.addColorStop(0, hue(0.015, 0.32, 1))
            base.addColorStop(0.26, tint)
            base.addColorStop(0.54, hue(-0.02, 0.26, 1))
            base.addColorStop(0.80, hue(0.015, 0.055, 1))
            base.addColorStop(1, "#000000")
            g.fillStyle = base
            g.fillRect(0, 0, width, height)

            function glow(x, y, radius, offset, lightness, alpha) {
                var gradient = g.createRadialGradient(x, y, 0, x, y, radius)
                gradient.addColorStop(0, hue(offset, lightness, alpha))
                gradient.addColorStop(1, hue(offset, lightness, 0))
                g.fillStyle = gradient
                g.fillRect(0, 0, width, height)
            }
            glow(42, 72, 131, -0.084, 0.52, 0.85)
            glow(163, 30, 106, 0.032, 0.55, 0.72)
            glow(242, 116, 95, 0.024, 0.56, 0.76)
            glow(84, 146, 78, 0, 0.54, 0.56)

            g.lineCap = "round"
            // Several translucent contours give the bands soft edges.
            function ribbon(x, y, a, b, c, d, e, f) {
                g.beginPath()
                g.moveTo(x, y)
                g.bezierCurveTo(a, b, c, d, e, f)
                for (var i = 16; i > 0; --i) {
                    g.strokeStyle = hue(-0.034, 0.84, 0.011)
                    g.lineWidth = i * i * 0.2
                    g.stroke()
                }
            }
            ribbon(-10, 98, 58, 64, 82, 16, 177, 105)
            ribbon(245, 58, 166, 35, 202, 177, 40, 182)
            ribbon(-4, 179, 32, 96, 182, 38, 265, 172)
            ribbon(46, 209, 98, 107, 238, 193, 223, -10)
        }
    }

    SequentialAnimation {
        running: wave.visible && wave.playing && Qt.application.state === Qt.ApplicationActive
                 && wave.GraphicsInfo.api !== GraphicsInfo.Software
        loops: Animation.Infinite
        NumberAnimation { target: backdrop; property: "scale"; from: 1; to: 1.12; duration: 5400; easing.type: Easing.InOutSine }
        NumberAnimation { target: backdrop; property: "scale"; from: 1.12; to: 1; duration: 5400; easing.type: Easing.InOutSine }
    }
}
