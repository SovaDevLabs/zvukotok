import QtQuick 2.15
import QtQuick.Window 2.15

Item {
    id: icon
    property string name
    property color color: "white"
    property bool selected: false
    implicitWidth: 24
    implicitHeight: 24

    // The main frame scales all logical units independently of the display DPR.
    readonly property real density: app.unit * Screen.devicePixelRatio
    readonly property int pixels: Math.min(512, Math.round(Math.min(width, height) * density))

    Image {
        anchors.centerIn: parent
        width: icon.pixels / icon.density
        height: width
        smooth: false
        source: icon.name && icon.pixels > 0
                ? "image://glyph/" + icon.pixels + "/" + icon.color.toString().slice(1)
                  + (icon.selected ? "/1/" : "/0/") + icon.name
                : ""
    }
}
