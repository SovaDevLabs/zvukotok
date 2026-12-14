import QtQuick 2.15

Item {
    id: bar
    property string title
    property bool back: true
    property bool search: true
    height: 56
    width: parent.width
    ProfileTool {
        visible: !bar.back
        x: 8; anchors.verticalCenter: parent.verticalCenter
    }
    Tool {
        visible: bar.back
        x: 8; anchors.verticalCenter: parent.verticalCenter
        icon: "back"; label: "Назад"
        onClicked: app.back()
    }
    Txt {
        anchors.centerIn: parent
        text: bar.title
        size: 18; strong: true; width: parent.width - 112
        horizontalAlignment: Text.AlignHCenter
    }
    Tool {
        visible: bar.search
        x: parent.width - width - 8; anchors.verticalCenter: parent.verticalCenter
        icon: "search"; label: "Поиск"
        onClicked: app.search()
    }
}
