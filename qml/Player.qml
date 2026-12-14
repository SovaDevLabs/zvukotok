import QtQuick 2.15
import QtQuick.Controls 2.15
import QtGraphicalEffects 1.15

Rectangle {
    id: full
    property bool open: false
    readonly property var song: deck.current || ({})
    readonly property int inset: Math.min(32, Math.round(width * 0.065))
    readonly property real side: Math.max(100, Math.min(width - inset * 2, height - 346))
    readonly property real extra: Math.max(0, height - 346 - side)
    readonly property color tone: song.miniPlayer || "#51535b"
    width: parent.width; height: parent.height
    y: open ? 0 : height
    visible: open || y < height
    Behavior on y { NumberAnimation { duration: 210; easing.type: Easing.OutCubic } }
    color: "#101010"

    Rectangle {
        anchors.fill: parent
        color: full.tone
        Behavior on color { ColorAnimation { duration: 200 } }
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#72000000" }
            GradientStop { position: 0.45; color: "#9b000000" }
            GradientStop { position: 0.81; color: "#e0080808" }
            GradientStop { position: 1; color: "#ff0b0b0b" }
        }
    }
    MouseArea { anchors.fill: parent }

    Item {
        width: parent.width; height: 56
        Tool {
            x: 8; anchors.verticalCenter: parent.verticalCenter
            icon: "down"; label: "Свернуть"
            onClicked: full.open = false
        }
        Column {
            anchors.centerIn: parent; width: parent.width - 120
            spacing: 1
            Txt {
                width: parent.width
                text: "Сейчас играет"
                color: "#b3ffffff"; size: 12
                horizontalAlignment: Text.AlignHCenter
            }
            Txt {
                width: parent.width
                text: deck.origin || "Очередь"
                color: "white"; size: 15; font.weight: Font.DemiBold
                horizontalAlignment: Text.AlignHCenter
            }
        }
        Tool {
            x: parent.width - 56; anchors.verticalCenter: parent.verticalCenter
            icon: "queue"; label: "Очередь"
            onClicked: app.local("queue", "Очередь")
        }
    }

    MouseArea {
        id: swipe
        width: parent.width
        y: 64 + Math.round(full.extra * 0.18)
        height: full.side
        property real startX
        property real startY
        property real horizontal: 0
        property real vertical: 0
        Behavior on horizontal { enabled: !swipe.pressed; NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
        Behavior on vertical { enabled: !swipe.pressed; NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

        onPressed: { startX = mouse.x; startY = mouse.y }
        onPositionChanged: {
            var dx = mouse.x - startX, dy = mouse.y - startY
            horizontal = Math.abs(dx) > Math.abs(dy) ? dx * 0.38 : 0
            vertical = Math.abs(dx) < dy ? dy * 0.4 : 0
        }
        onReleased: {
            var dx = mouse.x - startX, dy = mouse.y - startY
            if (dy > 64 && dy > Math.abs(dx)) full.open = false
            else if (Math.abs(dx) > 48 && Math.abs(dx) > Math.abs(dy)) deck.step(dx < 0 ? 1 : -1)
            horizontal = vertical = 0
        }
        onCanceled: horizontal = vertical = 0

        Item {
            width: parent.height; height: width
            x: (parent.width - width) / 2 + swipe.horizontal
            y: swipe.vertical
            scale: 1 - Math.min(0.13, (swipe.vertical + Math.abs(swipe.horizontal)) / 500)
            RectangularGlow {
                anchors.fill: parent
                anchors.topMargin: 8; anchors.bottomMargin: -8
                visible: GraphicsInfo.api !== GraphicsInfo.Software && full.visible
                glowRadius: 16; cornerRadius: 30; spread: 0.09
                color: "#48000000"
            }
            Art {
                anchors.fill: parent
                url: full.visible ? full.song.cover || "" : ""
                pixels: 600; radius: 16
            }
        }
    }
    Item {
        id: info
        x: full.inset; width: parent.width - 2 * x; height: 56
        y: swipe.y + swipe.height + 16 + Math.round(full.extra * 0.13)
        Column {
            width: parent.width - 40; spacing: 3
            anchors.verticalCenter: parent.verticalCenter
            Txt {
                width: parent.width; text: full.song.title || ""
                size: 22; strong: true; color: "white"
            }
            Txt {
                width: parent.width; text: full.song.subtitle || ""
                size: 16; color: "#b3ffffff"
            }
        }
        MouseArea {
            anchors.fill: parent
            enabled: !!full.song.artistId
            onClicked: app.detail({
                title: (full.song.subtitle || "").split(", ")[0],
                type: "artist", id: full.song.artistId,
                cover: full.song.portrait, miniPlayer: full.song.miniPlayer
            })
        }
        Tool {
            x: parent.width - 36; y: 4
            icon: "more"; label: "Действия"
            onClicked: app.options(deck.current)
        }
    }

    MouseArea {
        id: scrub
        x: full.inset; width: parent.width - 2 * x; height: 52
        y: info.y + info.height + 2
        property real value: pressed && deck.duration ? Math.max(0, Math.min(1, mouseX / width)) : deck.progress
        onReleased: deck.seek(mouse.x / width)
        Rectangle {
            y: 18 - height / 2; width: parent.width; radius: height / 2
            height: scrub.pressed ? 7 : 4
            Behavior on height { NumberAnimation { duration: 90 } }
            color: "#40ffffff"
            Rectangle {
                width: parent.width * scrub.value; height: parent.height
                radius: parent.radius; color: "white"
            }
            Rectangle {
                x: parent.width * scrub.value - width / 2
                anchors.verticalCenter: parent.verticalCenter
                width: scrub.pressed ? 16 : 9; height: width; radius: width
                color: "white"
                Behavior on width { NumberAnimation { duration: 90 } }
            }
        }
        Txt { y: 28; text: app.time(scrub.value * deck.duration); size: 13; color: "#b3ffffff" }
        Txt {
            y: 28; anchors.horizontalCenter: parent.horizontalCenter
            text: "Фрагмент"; visible: deck.preview
            size: 13; color: "#b3ffffff"
        }
        Txt {
            y: 28; anchors.right: parent.right
            text: deck.preview && !deck.duration ? "–:––" : app.time(deck.duration || full.song.durationMs || 0)
            size: 13; color: "#b3ffffff"
        }
    }

    Row {
        id: buttons
        x: Math.max(8, full.inset - 12); width: parent.width - 2 * x
        height: 72
        y: scrub.y + scrub.height + 10 + Math.round(full.extra * 0.22)
        spacing: (width - 280) / 4
        Tool {
            width: 48; height: parent.height
            icon: "shuffle"; label: "Перемешать"
            tint: deck.shuffle ? app.yellow : "white"
            onClicked: deck.shuffle = !deck.shuffle
        }
        Tool {
            width: 56; height: parent.height
            icon: "prev"; iconSize: 34; label: "Назад"; tint: "white"
            onClicked: deck.step(-1)
        }
        Tool {
            width: 72; height: width
            icon: deck.resolving ? "" : deck.playing ? "pause" : "play"
            iconSize: 38
            label: deck.resolving ? "Отменить" : deck.playing ? "Пауза" : "Слушать"
            tint: "#101010"; fill: "white"
            onClicked: deck.toggle()
            BusyIndicator { anchors.centerIn: parent; running: full.visible && deck.resolving; width: 44; height: width }
        }
        Tool {
            width: 56; height: parent.height
            icon: "next"; iconSize: 34; label: "Дальше"; tint: "white"
            onClicked: deck.step(1)
        }
        Tool {
            property bool liked: app.hasLike(deck.current)
            width: 48; height: parent.height
            icon: liked ? "liked" : "heart"; iconSize: 26
            label: liked ? "Убрать из любимых" : "Мне нравится"
            tint: liked ? "#f84c35" : "white"
            onClicked: app.like(deck.current)
        }
    }

    Row {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 14 + Math.round(full.extra * 0.15)
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Math.min(62, full.width * 0.14)
        Tool {
            icon: "repeat"; label: "Повтор"; tint: deck.repeat ? app.yellow : "#b3ffffff"
            onClicked: {
                deck.repeat = (deck.repeat + 1) % 3
                app.notify(["Повтор выключен", "Повтор очереди", "Повтор трека"][deck.repeat])
            }
            Txt { visible: deck.repeat === 2; text: "1"; anchors.centerIn: parent; size: 10; color: app.yellow }
        }
        Tool {
            icon: "plus"; label: "В плейлист"
            tint: "#b3ffffff"; onClicked: actions.show("add", deck.current)
        }
        Tool {
            icon: "clock"; label: "Таймер сна"
            tint: deck.sleepMinutes ? app.yellow : "#b3ffffff"
            onClicked: actions.show("sleep")
        }
    }
}
