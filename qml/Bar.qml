import QtQuick 2.15

Item {
    id: bar
    property string title
    property bool back: true
    property bool search: true
    height: 56
    width: parent.width
    Tool {
        x: 4; y: 4; icon: bar.back ? "back" : "user"; label: bar.back ? "Назад" : "Профиль"
        onClicked: if (bar.back) app.back(); else app.profile()
    }
    Txt {
        anchors.centerIn: parent
        text: bar.title
        size: 17; width: parent.width - 108
        horizontalAlignment: Text.AlignHCenter
    }
    Tool {
        visible: bar.search
        x: parent.width - width - 4; y: 4; icon: "search"; label: "Поиск"
        onClicked: app.search()
    }
}
