import QtQuick 2.15
import QtQuick.Window 2.15
import QtGraphicalEffects 1.15

Rectangle {
    id: root
    property string url
    property string symbol: "note"
    readonly property real density: Math.max(1, app.unit * Screen.devicePixelRatio)
    readonly property int edge: Math.ceil(Math.max(width, height) * density)
    property int pixels: edge <= 100 ? 100 : edge <= 200 ? 200 : edge <= 400 ? 400 : 600

    color: "#222222"
    radius: 8

    Glyph {
        name: root.symbol
        width: Math.min(42, parent.width * 0.52)
        height: width
        anchors.centerIn: parent
        color: "#99ffffff"
        visible: cover.status !== Image.Ready
    }
    Image {
        id: cover
        source: root.url.replace("/400x400", "/" + root.pixels + "x" + root.pixels)
        anchors.fill: parent
        sourceSize: Qt.size(root.pixels, root.pixels)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        // The entire UI scales with the display. Keep the rounded mask at panel resolution.
        layer.enabled: root.radius > 0 && GraphicsInfo.api !== GraphicsInfo.Software && status === Image.Ready
        layer.textureSize: Qt.size(Math.ceil(width * root.density), Math.ceil(height * root.density))
        layer.effect: OpacityMask {
            maskSource: Rectangle {
                width: Math.ceil(root.width * root.density)
                height: Math.ceil(root.height * root.density)
                radius: root.radius * root.density
                antialiasing: true
            }
        }
    }
    Rectangle {
        anchors.fill: parent
        visible: cover.status === Image.Ready
        color: "transparent"
        radius: root.radius
        border.color: "#14ffffff"
        border.width: 1 / root.density
        border.pixelAligned: false
    }
}
