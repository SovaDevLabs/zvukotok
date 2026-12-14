import QtQuick 2.15

MouseArea {
    id: control
    property string icon
    property string label
    property color tint: "#e6ffffff"
    property color fill: "transparent"
    property int iconSize: 24
    implicitWidth: 48
    implicitHeight: 48
    opacity: !enabled ? 0.4 : pressed ? 0.65 : 1
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: clicked(null)
    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: control.fill
    }
    Glyph {
        name: control.icon
        color: control.tint
        width: control.iconSize
        height: width
        anchors.centerIn: parent
    }
}
