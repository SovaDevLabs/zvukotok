import QtQuick 2.15
import QtQuick.Controls 2.15

Rectangle {
    id: mini
    property var track: deck.current || ({})
    radius: 12
    color: Qt.tint(track.miniPlayer || "#454545", "#78000000")
    Behavior on color { ColorAnimation { duration: 180 } }

    Art {
        x: 8; width: 44; height: width; radius: 6
        anchors.verticalCenter: parent.verticalCenter
        url: mini.visible ? mini.track.cover || "" : ""
    }
    Column {
        x: 64; width: parent.width - x - 100
        spacing: 2
        anchors.verticalCenter: parent.verticalCenter
        Txt {
            text: mini.track.title || ""
            color: "white"; size: 15; font.weight: Font.DemiBold
            font.letterSpacing: -0.3; width: parent.width
        }
        Txt {
            text: (deck.preview ? "Фрагмент · " : "") + (mini.track.subtitle || "")
            color: "#b3ffffff"; size: 13; width: parent.width
        }
    }
    Rectangle {
        x: mini.radius; width: parent.width - 2 * x; height: 2
        anchors.bottom: parent.bottom
        radius: 1
        color: "#28ffffff"
        Rectangle {
            width: parent.width * deck.progress
            height: parent.height; radius: parent.radius
            color: "#ccffffff"
        }
    }
    MouseArea {
        anchors.fill: parent
        property real touchX
        property real touchY
        onPressed: { touchX = mouse.x; touchY = mouse.y }
        onReleased: {
            var dx = mouse.x - touchX, dy = mouse.y - touchY
            if (Math.abs(dx) > 46 && Math.abs(dx) > Math.abs(dy)) deck.step(dx < 0 ? 1 : -1)
            else if (dy < -32 || (Math.abs(dx) < 12 && Math.abs(dy) < 12)) app.showPlayer()
        }
        Accessible.role: Accessible.Button
        Accessible.name: "Открыть плеер"
        Accessible.onPressAction: app.showPlayer()
    }
    Tool {
        x: parent.width - 100; anchors.verticalCenter: parent.verticalCenter
        property bool liked: app.hasLike(deck.current)
        label: liked ? "Убрать из любимых" : "Мне нравится"
        icon: liked ? "liked" : "heart"; tint: liked ? "#f84c35" : "white"
        onClicked: app.like(deck.current)
    }
    Tool {
        x: parent.width - 52; anchors.verticalCenter: parent.verticalCenter
        icon: deck.resolving ? "" : deck.playing ? "pause" : "play"
        iconSize: 28
        tint: "white"
        label: deck.resolving ? "Отменить" : deck.playing ? "Пауза" : "Слушать"
        onClicked: deck.toggle()
        BusyIndicator { anchors.centerIn: parent; running: mini.visible && deck.resolving; width: 26; height: width }
    }
}
