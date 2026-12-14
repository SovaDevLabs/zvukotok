import QtQuick 2.15

MouseArea {
    id: control
    property string icon
    property string label
    property bool selected: false
    property color tint: "#e6ffffff"
    property color fill: "transparent"
    property int iconSize: 24
    implicitWidth: 48
    implicitHeight: 48
    opacity: !enabled ? 0.4 : pressed && containsMouse ? 0.6 : 1
    Behavior on opacity { NumberAnimation { duration: control.pressed ? 40 : 110 } }
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.selected: selected
    Accessible.onPressAction: clicked(null)
    Rectangle {
        anchors.fill: parent
        visible: control.fill.a > 0
        antialiasing: true
        radius: height / 2
        color: control.fill
    }
    Glyph {
        name: control.icon
        selected: control.selected
        color: control.tint
        width: control.iconSize
        height: width
        anchors.centerIn: parent
    }
}
