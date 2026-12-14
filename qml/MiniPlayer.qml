import QtQuick 2.15

Rectangle {
    id: mini
    property var track: deck.current || ({})
    radius: 12
    color: Qt.darker(track.miniPlayer || "#454545", 1.65)
    Art { x: 8; y: 8; width: 44; height: width; radius: 6; url: mini.visible ? mini.track.cover || "" : "" }
    Column {
        x: 64; width: parent.width - x - 96; spacing: 2
        anchors.verticalCenter: parent.verticalCenter
        Txt { text: mini.track.title || ""; size: 15; width: parent.width }
        Txt { text: (deck.preview ? "Фрагмент · " : "") + (mini.track.subtitle || ""); color: "#b3ffffff"; size: 13; width: parent.width }
    }
    Rectangle { x: 10; width: (parent.width - 20) * deck.progress; height: 2; y: parent.height - 2; color: "#ccffffff" }
    MouseArea {
        anchors.fill: parent
        property real touchX
        onPressed: touchX = mouse.x
        onReleased: {
            if (Math.abs(mouse.x - touchX) > 46) deck.step(mouse.x < touchX ? 1 : -1)
            else app.showPlayer()
        }
    }
    Tool {
        x: parent.width - 96; y: 6; label: "Мне нравится"
        property bool liked: library.has(deck.current)
        icon: liked ? "liked" : "heart"; tint: liked ? "#f84c35" : "white"
        onClicked: app.like(deck.current)
    }
    Tool {
        x: parent.width - 48; y: 6; icon: deck.resolving ? "close" : deck.playing ? "pause" : "play"
        label: deck.playing ? "Пауза" : "Слушать"; onClicked: deck.toggle()
    }
}
