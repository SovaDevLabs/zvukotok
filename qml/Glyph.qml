import QtQuick 2.12

Canvas {
    id: icon
    property string name
    property color color: "white"
    implicitWidth: 24
    implicitHeight: 24
    antialiasing: true

    onNameChanged: requestPaint()
    onColorChanged: requestPaint()

    onPaint: {
        var g = getContext("2d")
        g.reset()
        var size = Math.min(width, height)
        if (!size) return
        g.translate((width - size) / 2, (height - size) / 2)
        g.scale(size / 24, size / 24)
        g.strokeStyle = icon.color
        g.fillStyle = icon.color
        g.lineWidth = 2
        g.lineJoin = "round"
        g.lineCap = "round"

        function line(points, solid) {
            g.beginPath()
            g.moveTo(points[0], points[1])
            for (var i = 2; i < points.length; i += 2)
                g.lineTo(points[i], points[i+1])
            if (solid) {
                g.closePath()
                g.fill()
            } else {
                g.stroke()
            }
        }

        function disc(x, y, r, solid) {
            g.beginPath()
            g.arc(x, y, r, 0, 2 * Math.PI)
            if (solid) g.fill()
            else g.stroke()
        }

        function heart(solid) {
            g.beginPath()
            g.moveTo(12, 21)
            g.bezierCurveTo(10, 18, 2, 14, 2, 8.5)
            g.bezierCurveTo(2, 2.25, 10, 1, 12, 7.5)
            g.bezierCurveTo(14, 1, 22, 2.25, 22, 8.5)
            g.bezierCurveTo(22, 14, 14, 18, 12, 21)
            g.closePath()
            if (solid) g.fill()
            else g.stroke()
        }

        switch (icon.name) {
        case "wave":
            line([0,10, 10,9, 3,4, 12,7, 8,0, 15,6, 14,0, 17,6,
                  20,2, 19,8, 24,7, 20,11, 24,14, 19,13, 23,19,
                  17,15, 18,22, 15,16, 11,24, 12,15, 2,21, 10,12], true)
            break
        case "discover":
            disc(5.5, 16, 4)
            line([9.5,16, 9.5,2])
            line([14,2, 17,2, 22,8, 22,21, 14,21, 14,2])
            break
        case "ticket":
            g.beginPath()
            g.moveTo(4, 15)
            g.lineTo(4, 21)
            g.lineTo(9, 21)
            g.bezierCurveTo(10, 17, 14, 17, 15, 21)
            g.lineTo(20, 21)
            g.lineTo(20, 3)
            g.lineTo(15, 3)
            g.bezierCurveTo(14, 7, 10, 7, 9, 3)
            g.lineTo(4, 3)
            g.quadraticCurveTo(3, 11, 11, 11)
            g.stroke()
            break
        case "library":
            g.beginPath()
            g.moveTo(2, 15)
            g.bezierCurveTo(2, 23, 7, 22, 12, 22)
            g.bezierCurveTo(17, 22, 22, 23, 22, 15)
            g.stroke()
            g.translate(2.4, -1.2)
            g.scale(0.8, 0.85)
            g.lineWidth = 2.5
            heart(false)
            break
        case "search":
            disc(10.5, 10, 7.5)
            g.beginPath()
            g.moveTo(15.5, 15.5)
            g.quadraticCurveTo(17, 20, 21, 21)
            g.stroke()
            break
        case "user":
            disc(12, 7, 4.5)
            g.beginPath()
            g.moveTo(3.5, 21)
            g.bezierCurveTo(4, 12, 20, 12, 20.5, 21)
            g.stroke()
            break
        case "back":
            line([10,5, 3,12, 10,19])
            line([4,12, 21,12])
            break
        case "down":
            line([4,8, 12,16, 20,8])
            break
        case "chevron":
            line([9,5, 16,12, 9,19])
            break
        case "more":
            for (var dot = 5; dot <= 19; dot += 7) disc(12, dot, 1.8, true)
            break
        case "play":
            line([6,3, 20,12, 6,21], true)
            break
        case "pause":
            g.fillRect(6, 4, 4, 16)
            g.fillRect(14, 4, 4, 16)
            break
        case "prev":
        case "next":
            if (icon.name === "prev") {
                g.translate(24, 0)
                g.scale(-1, 1)
            }
            line([4,4, 16,12, 4,20], true)
            g.fillRect(17, 4, 3, 16)
            break
        case "heart":
        case "liked":
            heart(icon.name === "liked")
            break
        case "shuffle":
            g.beginPath()
            g.moveTo(2.5, 5)
            g.bezierCurveTo(10, 5, 12, 19, 21, 19)
            g.moveTo(2.5, 19)
            g.quadraticCurveTo(5, 19, 8, 15)
            g.moveTo(12.5, 9)
            g.quadraticCurveTo(16, 5, 21, 5)
            g.stroke()
            line([18,2, 21,5, 18,8])
            line([18,16, 21,19, 18,22])
            break
        case "repeat":
            for (var side = 0; side < 2; ++side) {
                g.beginPath()
                g.moveTo(3, 18)
                g.lineTo(3, 12)
                g.quadraticCurveTo(3, 6, 9, 6)
                g.lineTo(16, 6)
                g.stroke()
                line([13,3, 16,6, 13,9])
                g.translate(24, 24)
                g.rotate(Math.PI)
            }
            break
        case "queue":
        case "list":
            var bullets = icon.name === "queue"
            for (var y = 5; y <= 19; y += 7) {
                if (bullets) disc(3, y, 1.5, true)
                line([bullets ? 8 : 3,y, 21,y])
            }
            break
        case "clock":
            disc(12, 14, 8)
            line([9,2, 15,2])
            line([12,2, 12,6])
            line([12,10, 12,14])
            line([18,8, 20,6])
            break
        case "plus":
            line([4,12, 20,12])
            line([12,4, 12,20])
            break
        case "check":
            line([3,12, 10,19, 21,5])
            break
        case "close":
            line([5,5, 19,19])
            line([19,5, 5,19])
            break
        case "note":
            disc(7, 17, 4, true)
            line([10,17, 10,5])
            line([9,4, 20,2, 20,7, 9,9], true)
            break
        case "album":
            disc(12, 12, 9)
            disc(12, 12, 1.6, true)
            g.beginPath()
            g.arc(12, 12, 5.5, -1.15, -0.3)
            g.moveTo(6.7, 13.6)
            g.arc(12, 12, 5.5, 2.85, 2, true)
            g.stroke()
            break
        case "artist":
            disc(15.5, 8.5, 5.8)
            line([10,10, 2,19, 5,22, 14,14])
            line([12,5, 19,12])
            break
        case "link":
            line([5,19, 19,5])
            line([6,5, 19,5, 19,18])
            break
        case "history":
            g.beginPath()
            g.arc(12.5, 12, 8.5, Math.PI, 2.1, false)
            g.stroke()
            line([1.5,9, 4,12, 7,9])
            line([12.5,7, 12.5,12, 16,15])
            break
        case "spark":
            g.beginPath()
            g.moveTo(12, 1)
            g.quadraticCurveTo(13, 11, 23, 12)
            g.quadraticCurveTo(13, 13, 12, 23)
            g.quadraticCurveTo(11, 13, 1, 12)
            g.quadraticCurveTo(11, 11, 12, 1)
            g.fill()
            break
        case "radio":
            disc(12, 12, 2, true)
            for (var radius = 5.5; radius <= 10; radius += 4.5) {
                g.beginPath()
                g.arc(12, 12, radius, 2.4, 7)
                g.stroke()
            }
        }
    }
}
