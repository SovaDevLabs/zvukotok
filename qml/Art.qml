import QtQuick 2.15
import QtGraphicalEffects 1.15

Rectangle {
    id: root
    property string url
    property string symbol: "note"
    property int pixels: width < 90 ? 100 : 400
    color: "#222222"
    radius: 8
    Glyph {
        name: root.symbol; width: Math.min(42, parent.width * 0.52); height: width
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
        layer.enabled: root.radius > 0 && GraphicsInfo.api !== GraphicsInfo.Software && status === Image.Ready
        layer.effect: OpacityMask {
            maskSource: Rectangle { width: root.width; height: root.height; radius: root.radius }
        }
    }
}
