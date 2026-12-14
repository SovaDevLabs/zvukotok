import QtQuick 2.15
import QtQuick.Controls 2.15

Item {
    id: home
    readonly property var song: deck.current || ({})
    readonly property real buttonSize: Math.min(56, width * 0.14)
    readonly property real globe: Math.min(width * 0.306, height * 0.205)
    readonly property real base: height - globe * 1.57 - 58 - buttonSize
    readonly property string artist: (song.subtitle || "Звукоток").split(", ")[0]

    Wave {
        width: parent.width
        height: controls.y + controls.height + 100
        accent: home.song.accent || "#f40371"
        position: home.visible && !player.open && !web.active ? deck.position : 0
    }
    Item {
        width: parent.width; height: 56
        Tool { x: 6; y: 4; icon: "user"; label: "Профиль"; onClicked: app.profile() }
        Txt { anchors.centerIn: parent; text: "Моя волна"; size: 19; strong: true; color: app.yellow }
        MouseArea {
            anchors.centerIn: parent; width: 160; height: parent.height
            onClicked: actions.show("mix")
        }
        Tool { x: parent.width - 54; y: 4; icon: "search"; label: "Поиск"; onClicked: app.search() }
    }

    Item {
        visible: !!deck.current
        y: 56; width: parent.width; height: home.base - y - 12
        Txt {
            id: name
            width: parent.width - 24; height: parent.height * 0.28
            anchors.horizontalCenter: parent.horizontalCenter
            text: home.artist; color: "#d9ffffff"
            horizontalAlignment: Text.AlignHCenter
            fontSizeMode: Text.Fit; minimumPixelSize: 24
            size: 86; strong: true; font.weight: Font.Black; font.letterSpacing: -2
        }
        Image {
            id: portrait
            asynchronous: true; source: home.song.portrait || ""
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.09
            width: parent.width
            height: parent.height * 0.90
            sourceSize: Qt.size(600,600)
            fillMode: Image.PreserveAspectFit
            verticalAlignment: Image.AlignBottom
        }
        Art {
            width: portrait.status === Image.Ready ? Math.min(parent.width * 0.24, parent.height * 0.36) : Math.min(parent.width, parent.height) * 0.68
            height: width; radius: width * 0.08
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            url: home.song.cover || ""
        }
        MouseArea {
            anchors.fill: parent
            property real startX
            property real startY
            onPressed: { startX = mouse.x; startY = mouse.y }
            onReleased: {
                var dx = mouse.x - startX, dy = mouse.y - startY
                if (Math.abs(dx) > 46) deck.step(dx < 0 ? 1 : -1)
                else if (dy < -55 || Math.abs(dy) < 12) app.showPlayer()
            }
        }
    }
    Status {
        visible: !deck.current; anchors.centerIn: parent; width: parent.width
        busy: chart.busy; error: chart.failure; empty: "В чарте пока нет треков"
        onRetry: chart.retry()
    }
    Row {
        id: controls
        visible: !!deck.current
        x: (parent.width - width) / 2
        y: home.base
        spacing: 5
        Tool {
            width: home.buttonSize; height: width
            fill: "#20ffffff"
            icon: deck.resolving ? "" : deck.playing ? "pause" : "play"
            label: deck.playing ? "Пауза" : "Слушать"
            onClicked: deck.toggle()
            BusyIndicator { anchors.centerIn: parent; width: 34; height: width; running: deck.resolving }
        }
        Rectangle {
            width: home.width * 0.50; height: home.buttonSize; radius: height / 2
            color: "#20ffffff"
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: drag.seeking ? drag.fraction : deck.progress; color: "#21ffffff" }
                    GradientStop { position: Math.min(1, (drag.seeking ? drag.fraction : deck.progress) + 0.002); color: "transparent" }
                }
            }
            Txt {
                width: parent.width - 18; anchors.centerIn: parent
                text: drag.seeking ? app.time(drag.fraction * deck.duration) : home.song.title || ""
                horizontalAlignment: Text.AlignHCenter; strong: true; size: 16
            }
            MouseArea {
                id: drag
                anchors.fill: parent
                property bool seeking: false
                property real fraction: Math.min(1, Math.max(0, mouseX / width))
                property real first
                onPressed: first = mouse.x
                onPositionChanged: if (Math.abs(mouse.x - first) > 9 && deck.duration > 0) seeking = true
                onPressAndHold: if (deck.duration > 0) seeking = true
                onReleased: {
                    if (seeking) deck.seek(fraction)
                    else app.showPlayer()
                    seeking = false
                }
                onCanceled: seeking = false
            }
        }
        Tool {
            width: home.buttonSize; height: width; fill: "#20ffffff"
            property bool liked: library.has(deck.current)
            icon: liked ? "liked" : "heart"; tint: liked ? "#f84c35" : "#e6ffffff"
            label: "Мне нравится"; onClicked: app.like(deck.current)
        }
    }
    Pill {
        anchors.horizontalCenter: parent.horizontalCenter
        y: home.base + home.buttonSize + 10
        text: home.song.localUrl ? "Музыка на устройстве" : deck.preview ? "Фрагмент  ·  Слушать целиком  ↗" : deck.current ? deck.origin + "  ·  Открыть в Яндекс Музыке  ↗" : "Войти с Яндекс ID"
        fontSize: 13; flat: true; width: parent.width - 24
        onClicked: if (home.song.localUrl) app.local("device", "Свои треки"); else if (deck.current) app.full(deck.current); else app.account(app.loginUrl)
    }

    Feed {
        id: moodFeed
        onReceived: if (items.length) app.detail(items[0]); else app.search(key)
        onFailureChanged: if (failure) app.notify(failure)
    }
    ListView {
        id: carousel
        width: parent.width; height: home.globe * 1.57
        anchors.bottom: parent.bottom
        orientation: ListView.Horizontal
        snapMode: ListView.SnapToItem
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: (width - home.globe) / 2
        preferredHighlightEnd: (width + home.globe) / 2
        highlightMoveDuration: 210
        currentIndex: 2
        model: ["Просто\nотдохнуть", "Проснуться,\nпотянуться", "Добавить\nэнергии", "Прожить эту\nгрусть", "Ворваться\nв весну", "Свидание на 10\nиз 10", "Хочется инди", "В путь"]
        delegate: MouseArea {
            width: home.globe; height: carousel.height
            Mood {
                width: parent.width; height: width * 1.36
                y: Math.min(1, Math.abs(index - carousel.currentIndex)) * home.globe * 0.18
                variant: (index + 5) % 6
                label: modelData
                Behavior on y { NumberAnimation { duration: 150 } }
            }
            onClicked: {
                carousel.currentIndex = index
                moodFeed.open("searchPlaylists", ["чилл", "Утро", "Заряд энергии", "Грустные песни", "Весеннее настроение", "Свидание", "Инди", "В дороге"][index])
            }
        }
    }
}
