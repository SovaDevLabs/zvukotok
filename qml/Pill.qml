import QtQuick 2.15

Rectangle {
    id: root
    property alias text: caption.text
    property alias fontSize: caption.size
    property bool primary: false
    property bool selected: false
    property bool flat: false
    signal clicked()
    implicitHeight: 40
    implicitWidth: caption.implicitWidth + 32
    radius: height / 2
    color: primary ? "#ffff00" : selected ? "#26ffffff" : flat ? "transparent" : "#14ffffff"
    opacity: !enabled ? 0.45 : hit.pressed ? 0.7 : 1
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: clicked()
    Txt {
        id: caption
        width: parent.width - 16
        horizontalAlignment: Text.AlignHCenter
        anchors.centerIn: parent
        color: root.primary ? "#e6000000" : root.flat && !root.selected ? "#99ffffff" : "#f2f2f2"
        size: 15
        strong: root.primary
    }
    MouseArea { id: hit; anchors.fill: parent; onClicked: root.clicked() }
}
