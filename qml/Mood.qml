import QtQuick 2.12

Item {
    id: mood
    property int variant: 0
    property string label
    implicitWidth: 120
    implicitHeight: width * 1.36

    Canvas {
        id: art
        width: 240
        height: 328
        smooth: true
        antialiasing: true
        transform: Scale {
            xScale: mood.width / art.width
            yScale: mood.height / art.height
        }
        property int shape: mood.variant % 6
        onShapeChanged: requestPaint()

        function symbol(g) {
            g.beginPath()
            switch (shape) {
            case 0:
                g.moveTo(34, 3)
                g.lineTo(51, 5)
                g.lineTo(58, 27)
                g.lineTo(58, 6)
                g.lineTo(77, 3)
                g.lineTo(68, 28)
                g.lineTo(83, 16)
                g.lineTo(75, 35)
                g.lineTo(82, 35)
                g.lineTo(82, 46)
                g.lineTo(35, 46)
                g.lineTo(35, 35)
                g.lineTo(43, 35)
                g.lineTo(34, 17)
                g.lineTo(51, 30)
                break
            case 1:
                g.moveTo(33, 5)
                g.lineTo(52, 16)
                g.lineTo(43, 2)
                g.lineTo(53, 2)
                g.lineTo(61, 16)
                g.bezierCurveTo(61, -2, 79, -4, 74, 16)
                g.lineTo(84, 3)
                g.lineTo(84, 15)
                g.lineTo(77, 22)
                g.bezierCurveTo(91, 40, 77, 58, 69, 37)
                g.lineTo(65, 47)
                g.lineTo(50, 47)
                g.lineTo(57, 34)
                g.lineTo(45, 47)
                g.lineTo(39, 47)
                g.lineTo(51, 34)
                g.bezierCurveTo(30, 43, 27, 24, 45, 21)
                g.lineTo(33, 18)
                break
            case 2:
                g.moveTo(34, 2)
                g.bezierCurveTo(44, 21, 64, 13, 74, 2)
                g.lineTo(84, 2)
                g.quadraticCurveTo(78, 13, 85, 17)
                g.bezierCurveTo(89, 49, 77, 48, 76, 33)
                g.quadraticCurveTo(74, 15, 65, 46)
                g.lineTo(50, 46)
                g.lineTo(57, 27)
                g.lineTo(41, 46)
                g.lineTo(49, 24)
                g.lineTo(34, 37)
                break
            case 3:
                g.moveTo(36, 5)
                g.quadraticCurveTo(56, -2, 70, 9)
                g.quadraticCurveTo(73, 0, 83, 3)
                g.lineTo(75, 15)
                g.quadraticCurveTo(85, 27, 76, 47)
                g.quadraticCurveTo(63, 39, 52, 46)
                g.lineTo(57, 39)
                g.quadraticCurveTo(43, 45, 36, 30)
                g.lineTo(50, 25)
                g.quadraticCurveTo(32, 24, 36, 5)
                break
            case 4:
                g.moveTo(35, 3)
                g.lineTo(65, 5)
                g.lineTo(53, 23)
                g.bezierCurveTo(58, 26, 84, -20, 81, 18)
                g.lineTo(81, 34)
                g.quadraticCurveTo(56, 32, 60, 47)
                g.quadraticCurveTo(32, 26, 35, 3)
                break
            default:
                g.moveTo(35, 10)
                g.quadraticCurveTo(53, -5, 58, 11)
                g.bezierCurveTo(78, -8, 84, 11, 67, 19)
                g.bezierCurveTo(88, 14, 89, 46, 67, 43)
                g.lineTo(69, 47)
                g.lineTo(51, 47)
                g.lineTo(48, 34)
                g.lineTo(36, 47)
                g.lineTo(41, 20)
                g.lineTo(35, 24)
            }
            g.closePath()
        }

        onPaint: {
            var g = getContext("2d")
            g.reset()
            g.scale(2, 2)
            var hue = [0.964, 0.673, 0.526, 0.054, 0.913, 0.451][shape]
            function ink(lightness, alpha) {
                return Qt.hsla(hue, 0.94, lightness, alpha)
            }

            var bloom = g.createRadialGradient(99, 32, 0, 99, 32, 126)
            bloom.addColorStop(0, ink(0.61, 1))
            bloom.addColorStop(0.33, ink(0.46, 0.85))
            bloom.addColorStop(0.74, ink(0.26, 0.35))
            bloom.addColorStop(1, ink(0, 0))
            g.fillStyle = bloom
            g.beginPath()
            g.moveTo(0, 75)
            g.bezierCurveTo(34, 14, 120, -6, 120, 81)
            g.lineTo(120, 164)
            g.lineTo(0, 164)
            g.fill()

            var rim = g.createLinearGradient(51, 16, 120, 84)
            rim.addColorStop(0, ink(0.92, 0))
            rim.addColorStop(0.55, ink(0.95, 0.78))
            rim.addColorStop(1, ink(0.9, 0))
            g.strokeStyle = rim
            g.lineWidth = 1.2
            g.beginPath()
            g.moveTo(0, 75)
            g.bezierCurveTo(34, 14, 120, -6, 120, 81)
            g.stroke()

            g.globalCompositeOperation = "destination-in"
            var haze = g.createLinearGradient(0, 0, 120, 0)
            haze.addColorStop(0, ink(0, 0))
            haze.addColorStop(0.39, ink(0, 1))
            haze.addColorStop(0.92, ink(0, 1))
            haze.addColorStop(1, ink(0, 0.58))
            g.fillStyle = haze
            g.fillRect(0, 0, 120, 164)
            var fade = g.createLinearGradient(0, 42, 0, 136)
            fade.addColorStop(0, ink(0, 1))
            fade.addColorStop(1, ink(0, 0))
            g.fillStyle = fade
            g.fillRect(0, 0, 120, 164)
            g.globalCompositeOperation = "source-over"

            g.translate(0, 5)
            symbol(g)
            g.lineJoin = "round"
            var gleam = g.createLinearGradient(33, 0, 81, 48)
            gleam.addColorStop(0, ink(0.56, 1))
            gleam.addColorStop(0.54, ink(0.62, 1))
            gleam.addColorStop(1, ink(0.47, 1))
            g.shadowBlur = 7
            g.shadowOffsetX = -2
            g.shadowColor = ink(0.47, 0.75)
            g.fillStyle = gleam
            g.fill()
            g.strokeStyle = ink(0.88, 0.76)
            g.lineWidth = 0.8
            g.stroke()
        }
    }

    Text {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: mood.height * 0.03
        width: mood.width * 0.96
        color: "white"
        font.pixelSize: Math.round(mood.width * 0.122)
        font.weight: Font.Medium
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        maximumLineCount: 3
        elide: Text.ElideRight
        text: mood.label
    }
}
