import QtQuick 2.15

Item {
    id: wave
    property int position: 0
    property color accent: "#f40371"
    clip: true

    // Paint once per cover. The scene graph moves this texture on playback updates.
    Item {
        anchors.fill: parent
        scale: wave.GraphicsInfo.api === GraphicsInfo.Software ? 1 :
               1 + 0.028 * (1 - Math.cos(wave.position * Math.PI / 12000))
        Canvas {
            id: backdrop
            width: 256
            height: 324
            smooth: true
            transform: Scale {
                xScale: wave.width / backdrop.width
                yScale: wave.height / backdrop.height
            }
            property color tint: wave.accent
            onTintChanged: requestPaint()

            function hue(offset, lightness, alpha) {
                var neutral = tint.hslSaturation < 0.12
                var h = ((neutral ? 0.64 : tint.hslHue) + offset + 1) % 1
                return Qt.hsla(h, neutral ? 0.28 : Math.max(0.55, tint.hslSaturation), lightness, alpha)
            }

            onPaint: {
                var g = getContext("2d")
                g.reset()
                var base = g.createLinearGradient(0, 0, 0, height)
                base.addColorStop(0, hue(0.012, 0.19, 1))
                base.addColorStop(0.35, hue(0, 0.39, 1))
                base.addColorStop(0.73, hue(-0.018, 0.125, 1))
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
                glow(18, 110, 150, -0.105, 0.53, 0.93)
                glow(186, 72, 131, 0.046, 0.55, 0.9)
                glow(239, 157, 90, 0.09, 0.55, 0.73)
                glow(100, 147, 92, -0.04, 0.51, 0.56)

                // Vary both thickness and light along each sweep.
                function sweep(x, y, a, b, c, d, e, f, angle) {
                    var band = g.createLinearGradient(x, y, e, f)
                    band.addColorStop(0, hue(angle, 0.75, 0.014))
                    band.addColorStop(0.33, hue(angle, 0.78, 0.045))
                    band.addColorStop(0.63, hue(angle, 0.74, 0.012))
                    band.addColorStop(1, hue(angle, 0.79, 0.033))
                    g.strokeStyle = band
                    for (var i = 14; i > 0; --i) {
                        g.beginPath()
                        g.moveTo(x, y)
                        g.bezierCurveTo(a, b + i * 1.4, c, d - i * 1.1, e, f)
                        g.lineWidth = i * i * 0.21
                        g.stroke()
                    }
                }
                sweep(-28, 137, 68, 61, 123, 32, 269, 159, -0.065)
                sweep(280, 99, 215, 15, 134, 194, -12, 176, 0.064)
                sweep(-20, 220, 111, 102, 158, 111, 272, 169, -0.04)

                var shadow = g.createLinearGradient(0, 166, 0, height)
                shadow.addColorStop(0, "transparent")
                shadow.addColorStop(0.6, "#66000000")
                shadow.addColorStop(1, "#000000")
                g.fillStyle = shadow
                g.fillRect(0, 166, width, height - 166)
            }
        }
    }
}
