import QtQuick 2.15
import QtQuick.Controls 2.15

Rectangle {
    id: full
    property bool open: false
    property var song: deck.current || ({})
    width: parent.width; height: parent.height
    y: open ? 0 : height
    visible: open || y < height
    Behavior on y { NumberAnimation { duration: 205; easing.type: Easing.OutCubic } }
    color: "#141414"
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.darker(full.song.miniPlayer || "#383838", 1.32) }
            GradientStop { position: 1; color: "#111111" }
        }
    }
    MouseArea { anchors.fill: parent }
    Item {
        width: parent.width; height: 64
        Tool { x: 6; y: 8; icon: "down"; label: "Свернуть"; onClicked: full.open = false }
        Column {
            anchors.centerIn: parent; width: parent.width - 120
            Txt { width: parent.width; text: "Сейчас играет"; color: "#99ffffff"; size: 13; horizontalAlignment: Text.AlignHCenter }
            Txt { width: parent.width; text: deck.origin; size: 15; horizontalAlignment: Text.AlignHCenter }
        }
        Tool { x: parent.width - 54; y: 8; icon: "queue"; label: "Очередь"; onClicked: app.local("queue", "Очередь") }
    }
    Art {
        id: art
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(full.width - 58, full.height * 0.435); height: width
        y: 72 + Math.max(0, full.height - 775) * 0.14
        url: full.visible ? full.song.cover || "" : ""
        pixels: 600; radius: 12
        MouseArea {
            anchors.fill: parent
            property real sx; property real sy
            onPressed: { sx = mouse.x; sy = mouse.y }
            onReleased: {
                var dx = mouse.x - sx, dy = mouse.y - sy
                if (dy > 64 && dy > Math.abs(dx)) full.open = false
                else if (Math.abs(dx) > 52) deck.step(dx < 0 ? 1 : -1)
            }
        }
    }
    Item {
        id: info; x: 24; width: parent.width - 48; height: 56; y: art.y + art.height + 16
        Column {
            width: parent.width - 40; spacing: 4; anchors.verticalCenter: parent.verticalCenter
            Txt { text: full.song.title || ""; strong: true; size: 20; width: parent.width }
            Txt { text: full.song.subtitle || ""; color: "#afffffff"; size: 16; width: parent.width }
        }
        MouseArea {
            anchors.fill: parent
            onClicked: if (full.song.artistId) app.detail({title:full.song.subtitle, type:"artist", id:full.song.artistId})
        }
        Tool { x: parent.width - 36; y: 4; icon: "more"; label: "Действия"; onClicked: app.options(deck.current) }
    }
    MouseArea {
        id: scrub
        x: 24; y: info.y + info.height; width: parent.width - 48; height: 50
        property real value: pressed ? Math.max(0, Math.min(1, mouseX / width)) : deck.progress
        onReleased: deck.seek(mouse.x / width)
        Rectangle {
            id: line
            y: 17; width: parent.width; radius: 2; height: 4
            color: "#40ffffff"
            Rectangle { width: parent.width * scrub.value; height: 4; radius: 2; color: "white" }
            Rectangle { x: parent.width * scrub.value - width / 2; anchors.verticalCenter: parent.verticalCenter; width: scrub.pressed ? 15 : 10; height: width; radius: width; color: "white" }
        }
        Txt { y: 27; text: app.time(scrub.value * deck.duration); size: 13; color: "#b3ffffff" }
        Txt { y: 27; anchors.right: parent.right; text: app.time(deck.duration || full.song.durationMs || 0); size: 13; color: "#b3ffffff" }
    }
    Row {
        id: buttons
        x: 12; width: parent.width - 24; height: 68
        y: scrub.y + 55 + Math.max(0, full.height - scrub.y - 224) * 0.4
        spacing: (width - 276) / 4
        Tool {
            width: 48; height: 68; icon: "shuffle"; label: "Перемешать"
            tint: deck.shuffle ? app.yellow : "white"; onClicked: deck.shuffle = !deck.shuffle
        }
        Tool { width: 56; height: 68; icon: "prev"; iconSize: 32; label: "Назад"; onClicked: deck.step(-1) }
        Tool {
            width: 68; height: 68; icon: deck.resolving ? "" : deck.playing ? "pause" : "play"
            iconSize: 32; label: deck.playing ? "Пауза" : "Слушать"; tint: "#151515"; fill: "white"
            onClicked: deck.toggle()
            BusyIndicator { anchors.centerIn: parent; running: deck.resolving; width: 48; height: 48 }
        }
        Tool { width: 56; height: 68; icon: "next"; iconSize: 32; label: "Дальше"; onClicked: deck.step(1) }
        Tool {
            property bool liked: library.has(deck.current)
            width: 48; height: 68; icon: liked ? "liked" : "heart"; label: "Мне нравится"
            tint: liked ? "#f84c35" : "white"; onClicked: app.like(deck.current)
        }
    }
    Pill {
        anchors.horizontalCenter: parent.horizontalCenter
        y: buttons.y + buttons.height + Math.max(3, (full.height - buttons.y - 68 - 110) * 0.35)
        visible: !full.song.localUrl
        text: deck.preview ? "Фрагмент  ·  Слушать целиком  ↗" : "Открыть в Яндекс Музыке  ↗"
        fontSize: 14; onClicked: app.full(deck.current)
    }
    Row {
        anchors.bottom: parent.bottom; anchors.bottomMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter; spacing: 48
        Tool {
            icon: "repeat"; label: "Повтор"; tint: deck.repeat ? app.yellow : "#b3ffffff"
            onClicked: {
                deck.repeat = (deck.repeat + 1) % 3
                app.notify(["Повтор выключен", "Повтор очереди", "Повтор трека"][deck.repeat])
            }
            Txt { visible: deck.repeat === 2; text: "1"; anchors.centerIn: parent; size: 10; color: app.yellow }
        }
        Tool { icon: "plus"; label: "В плейлист"; onClicked: actions.show("add", deck.current) }
        Tool { icon: "clock"; label: "Таймер сна"; tint: deck.sleepMinutes ? app.yellow : "#b3ffffff"; onClicked: actions.show("sleep") }
    }
}
