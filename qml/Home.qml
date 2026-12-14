import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Window 2.15
import QtGraphicalEffects 1.15

Item {
    id: home
    readonly property var song: deck.current || ({})
    readonly property real buttonSize: Math.min(56, Math.max(48, Math.round(width * 0.145)))
    readonly property real globe: Math.min(width * 0.309, height * 0.215, 136)
    readonly property bool fromWave: session.signedIn && deck.sourceKind === "wave"
    readonly property string artist: (song.subtitle || "Звукоток").split(", ")[0]
    readonly property real density: Math.max(1, app.unit * Screen.devicePixelRatio)

    Wave {
        width: parent.width
        height: controls.y + controls.height + 94
        accent: home.song.accent || "#f40371"
        position: home.visible && !player.open && !web.active ? deck.position : 0
    }

    Item {
        id: bar
        width: parent.width; height: 56
        ProfileTool { x: 8; y: 4 }
        MouseArea {
            anchors.centerIn: parent
            width: parent.width - 120; height: parent.height
            opacity: pressed ? 0.65 : 1
            onClicked: actions.show("mix")
            Accessible.role: Accessible.Button
            Accessible.name: sourceTitle.text + ". Выбрать музыку"
            Accessible.onPressAction: actions.show("mix")

            Row {
                anchors.centerIn: parent
                spacing: 5
                Txt {
                    id: sourceTitle
                    width: Math.min(implicitWidth, bar.width - 144)
                    text: deck.origin || "Что включить"
                    size: 20; strong: true
                    color: home.fromWave ? app.yellow : "white"
                }
                Glyph {
                    name: "down"; width: 16; height: width
                    color: sourceTitle.color
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: 1
                }
            }
        }
        Tool { x: parent.width - 56; y: 4; icon: "search"; label: "Поиск"; onClicked: app.search() }
    }

    MouseArea {
        id: stage
        visible: !!deck.current
        y: bar.height
        width: parent.width; height: Math.max(100, controls.y - y - 14)
        property real startX
        property real startY
        property real offset: 0
        Behavior on offset {
            enabled: !stage.pressed
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }
        onPressed: { startX = mouse.x; startY = mouse.y }
        onPositionChanged: {
            var dx = mouse.x - startX
            offset = Math.abs(dx) > Math.abs(mouse.y - startY) ? dx * 0.4 : 0
        }
        onReleased: {
            var dx = mouse.x - startX, dy = mouse.y - startY
            if (Math.abs(dx) > 46 && Math.abs(dx) > Math.abs(dy)) deck.step(dx < 0 ? 1 : -1)
            else if (dy < -48 || (Math.abs(dx) < 12 && Math.abs(dy) < 12)) app.showPlayer()
            offset = 0
        }
        onCanceled: offset = 0
        Accessible.role: Accessible.Button
        Accessible.name: home.artist + ". Открыть плеер"
        Accessible.onPressAction: app.showPlayer()

        Txt {
            width: parent.width - 28; height: parent.height * 0.265
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: stage.offset * 0.4
            text: home.artist; color: "#ebffffff"
            horizontalAlignment: Text.AlignHCenter
            fontSizeMode: Text.Fit; minimumPixelSize: 22
            size: 88; strong: true; font.weight: Font.Black; font.letterSpacing: -1.6
        }
        Image {
            id: portrait
            asynchronous: true
            source: home.song.portrait || ""
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: stage.offset * 0.75
            width: parent.width; height: parent.height * 0.9
            anchors.bottom: parent.bottom
            sourceSize: Qt.size(600, 600)
            fillMode: Image.PreserveAspectFit
            verticalAlignment: Image.AlignBottom
            layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software && status === Image.Ready
            layer.textureSize: Qt.size(Math.ceil(width * home.density), Math.ceil(height * home.density))
            layer.effect: OpacityMask {
                maskSource: Rectangle {
                    width: portrait.width; height: portrait.height
                    gradient: Gradient {
                        GradientStop { position: 0.72; color: "black" }
                        GradientStop { position: 1; color: "transparent" }
                    }
                }
            }
        }
        Item {
            readonly property bool cutout: !!home.song.portrait && portrait.status !== Image.Error
            width: cutout ? Math.min(stage.width * 0.25, stage.height * 0.36) :
                            Math.min(stage.width * 0.68, stage.height * 0.69)
            height: width
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: stage.offset
            RectangularGlow {
                anchors.fill: parent
                anchors.topMargin: 5; anchors.bottomMargin: -5
                visible: GraphicsInfo.api !== GraphicsInfo.Software
                glowRadius: 12; cornerRadius: album.radius + 12
                color: "#58000000"
            }
            Art {
                id: album
                anchors.fill: parent
                radius: Math.min(16, parent.width * 0.095)
                url: home.song.cover || ""
                pixels: parent.cutout && home.density <= 2 ? 200 : 400
            }
        }
    }

    Status {
        visible: !deck.current
        y: stage.y + (stage.height - height) / 2; width: parent.width
        busy: chart.busy || session.waveBusy
        error: chart.failure; empty: "В чарте пока нет треков"
        onRetry: chart.retry()
    }

    Row {
        id: controls
        visible: !!deck.current
        anchors.horizontalCenter: parent.horizontalCenter
        y: carousel.y - home.buttonSize - (waveButton.visible ? 57 : 28)
        spacing: 6
        Tool {
            width: home.buttonSize; height: width
            fill: "#33ffffff"
            icon: deck.resolving ? "" : deck.playing ? "pause" : "play"
            iconSize: 30; tint: "white"
            label: deck.resolving ? "Отменить" : deck.playing ? "Пауза" : "Слушать"
            onClicked: deck.toggle()
            BusyIndicator { anchors.centerIn: parent; width: 32; height: width; running: home.visible && deck.resolving }
        }
        Rectangle {
            width: Math.min(home.width * 0.57, home.width - home.buttonSize * 2 - 48)
            height: home.buttonSize; radius: height / 2
            color: drag.pressed && !drag.seeking ? "#4dffffff" : "#33ffffff"
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: drag.seeking ? drag.fraction : deck.progress; color: "#30ffffff" }
                    GradientStop { position: Math.min(1, (drag.seeking ? drag.fraction : deck.progress) + 0.002); color: "transparent" }
                }
            }
            Column {
                anchors.centerIn: parent; width: parent.width - 20
                spacing: 1
                Txt {
                    width: parent.width
                    text: drag.seeking ? app.time(drag.fraction * deck.duration) : home.song.title || ""
                    horizontalAlignment: Text.AlignHCenter
                    strong: true; size: 16; color: "white"
                }
                Txt {
                    visible: !drag.seeking && !!text
                    width: parent.width
                    text: deck.preview ? "Фрагмент" : (home.song.subtitle || "").indexOf(", ") >= 0 ? home.song.subtitle : ""
                    horizontalAlignment: Text.AlignHCenter
                    size: 12; color: "#b3ffffff"
                }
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
                Accessible.role: Accessible.Button
                Accessible.name: (home.song.title || "") + ". Открыть плеер"
                Accessible.onPressAction: app.showPlayer()
            }
        }
        Tool {
            width: home.buttonSize; height: width; fill: "#33ffffff"
            property bool liked: app.hasLike(deck.current)
            icon: liked ? "liked" : "heart"; tint: liked ? "#f84c35" : "white"
            label: liked ? "Убрать из любимых" : "Мне нравится"
            onClicked: app.like(deck.current)
        }
    }

    MouseArea {
        id: waveButton
        anchors.horizontalCenter: parent.horizontalCenter
        y: carousel.y - height - 4
        width: 184; height: 48
        visible: !home.fromWave
        enabled: !session.waveBusy || !session.waveAutoplay
        opacity: pressed ? 0.62 : 1
        onClicked: app.wave()
        Accessible.role: Accessible.Button
        Accessible.name: session.signedIn ? "Включить Мою волну" : "Войти для Моей волны"
        Accessible.onPressAction: clicked(null)
        Row {
            anchors.centerIn: parent; spacing: 7
            visible: !session.waveBusy || !session.waveAutoplay
            Glyph { name: "wave"; width: 20; height: width; color: app.yellow }
            Txt {
                text: "Моя волна"; size: 15; strong: true; color: app.yellow
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        BusyIndicator { running: home.visible && session.waveBusy && session.waveAutoplay; width: 26; height: width; anchors.centerIn: parent }
    }

    Feed {
        id: moodFeed
        onReceived: if (items.length) app.detail(items[0]); else app.search(key)
        onFailureChanged: if (failure) app.notify(failure)
    }
    ListView {
        id: carousel
        width: parent.width; height: home.globe * 1.42
        anchors.bottom: parent.bottom
        orientation: ListView.Horizontal
        snapMode: ListView.SnapToItem
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: (width - home.globe) / 2
        preferredHighlightEnd: (width + home.globe) / 2
        highlightMoveDuration: 210
        currentIndex: 2
        model: [
            {title: "Просто\nотдохнуть", query: "Чилл", shape: 7},
            {title: "Проснуться,\nпотянуться", query: "Утро", shape: 0},
            {title: "Добавить\nэнергии", query: "Заряд энергии", shape: 1},
            {title: "Прожить эту\nгрусть", query: "Грустные песни", shape: 2},
            {title: "Выйти на\nпрогулку", query: "Музыка для прогулки", shape: 3},
            {title: "Свидание на 10\nиз 10", query: "Свидание", shape: 4},
            {title: "Хочется инди", query: "Инди", shape: 5},
            {title: "В путь", query: "В дороге", shape: 6}
        ]
        delegate: MouseArea {
            width: home.globe; height: carousel.height
            readonly property real distance: Math.min(1, Math.abs(x - carousel.contentX - carousel.preferredHighlightBegin) / width)
            Mood {
                width: parent.width; height: width * 1.26
                y: parent.distance * home.globe * 0.16
                scale: parent.pressed ? 0.94 : 1
                Behavior on scale { NumberAnimation { duration: 95 } }
                variant: modelData.shape
                label: modelData.title
            }
            Accessible.role: Accessible.Button
            Accessible.name: modelData.title.replace("\n", " ")
            Accessible.onPressAction: clicked(null)
            onClicked: {
                carousel.currentIndex = index
                moodFeed.open("searchPlaylists", modelData.query)
            }
        }
    }
}
