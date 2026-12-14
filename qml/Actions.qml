import QtQuick 2.15
import QtQuick.Controls 2.15

Item {
    id: sheet
    property string mode: ""
    property var song: null
    property string playlist: ""
    anchors.fill: parent
    visible: !!mode

    function show(kind, track, listId) {
        song = track || null
        playlist = listId || ""
        mode = kind
        if (mode === "new") { input.clear(); input.forceActiveFocus() }
        scroll.contentY = 0
    }
    function hide() { Qt.inputMethod.hide(); mode = "" }
    function rows() {
        var t = song || {}
        if (mode === "mix") return [
            ["heart", "По моим лайкам", function() { app.startMix(true, true) }],
            ["history", "По истории", function() { app.startMix(false, true) }],
            ["list", "Чарт", function() {
                radio.clear()
                if (chart.items.length) deck.setQueue(chart.items, 0, "Чарт", true)
                else chart.retry()
            }],
            ["wave", "Моя волна в Яндекс Музыке", function() { app.account(app.musicUrl) }]
        ]
        if (mode === "profile") return [
            ["user", "Войти с Яндекс ID", function() { app.account(app.loginUrl) }],
            ["wave", "Моя волна в Яндекс Музыке", function() { app.account(app.musicUrl) }],
            ["library", "Коллекция аккаунта", function() { app.account(app.musicUrl + "collection") }]
        ]
        if (mode === "sleep") return [-1, 5, 15, 30, 45, 60, 0].map(function(n) {
            var title = n === -1 ? "В конце трека" : n ? n + " мин" : "Выключить"
            return [deck.sleepMinutes === n ? "check" : "clock", title, function() { deck.sleep(n); app.notify(title) }]
        })
        if (mode === "add") return [
            ["plus", "Новый плейлист", function() { sheet.show("new", t) }]
        ].concat(library.lists.map(function(list) {
            return ["list", list.title, function() { library.change(list.id, t, false); app.notify("Добавлено в «" + list.title + "»") }]
        }))
        if (mode !== "track") return []
        var items = [
            ["heart", library.has(t) ? "Убрать из любимых" : "Мне нравится", function() { app.like(t) }],
            ["plus", "Добавить в плейлист", function() { sheet.show("add", t) }],
            ["next", "Играть следующим", function() { deck.append(t, true); app.notify("Трек будет следующим") }],
            ["queue", "В конец очереди", function() { deck.append(t, false); app.notify("Добавлено в очередь") }]
        ]
        if (!t.localUrl) items.push(["radio", "Похожие треки", function() { app.detail(t, "similar") }])
        if (playlist) items.push(["close", "Убрать из плейлиста", function() { library.change(sheet.playlist, t, true) }])
        if (t.artistId) items.push(["artist", "К исполнителю", function() {
            app.detail({id:t.artistId, title:t.subtitle.split(", ")[0], type:"artist", cover:t.portrait, miniPlayer:t.miniPlayer})
        }])
        if (t.albumId) items.push(["album", "К альбому", function() {
            app.detail({id:t.albumId, title:t.albumTitle || t.title, subtitle:t.subtitle, type:"album", cover:t.cover, miniPlayer:t.miniPlayer})
        }])
        if (!t.localUrl) items.push(["link", "Открыть в Яндекс Музыке", function() { app.full(t) }])
        return items
    }
    function save() {
        if (!input.text.trim()) return
        library.create(input.text, song)
        hide()
        app.notify("Плейлист создан")
    }
    Rectangle { anchors.fill: parent; color: "#99000000"; MouseArea { anchors.fill: parent; onClicked: sheet.hide() } }
    Rectangle {
        id: panel
        width: parent.width; radius: 22
        height: Math.min(parent.height * 0.86, body.height + 32) + 22
        y: Math.max(0, parent.height - height + 22 - (sheet.mode === "new" && Qt.inputMethod.visible ? Qt.inputMethod.keyboardRectangle.height / app.unit : 0))
        color: "#191919"
        MouseArea { anchors.fill: parent }
        Rectangle { y: 8; width: 40; height: 4; radius: 2; anchors.horizontalCenter: parent.horizontalCenter; color: "#40ffffff" }
        Flickable {
            id: scroll
            width: parent.width; y: 18; height: parent.height - 50; contentHeight: body.height
            boundsBehavior: Flickable.StopAtBounds; clip: true
            Column {
                id: body; width: parent.width
                Txt {
                    x: 20; width: parent.width - 40; height: 56; strong: true; size: 21
                    text: ({mix:"Что включить", profile:"Яндекс Музыка", sleep:"Таймер сна", add:"Добавить в плейлист", new:"Новый плейлист"})[sheet.mode] || (sheet.song ? sheet.song.title : "")
                }
                Repeater {
                    model: sheet.rows()
                    MouseArea {
                        width: body.width; height: 52
                        opacity: pressed ? 0.6 : 1
                        Glyph { x: 20; anchors.verticalCenter: parent.verticalCenter; name: modelData[0]; color: name === "check" ? app.yellow : "#cccccc" }
                        Txt { x: 60; width: parent.width - x - 16; height: parent.height; text: modelData[1] }
                        onClicked: {
                            var action = sheet.rows()[index][2]
                            sheet.hide()
                            action()
                        }
                    }
                }
                Txt {
                    x: 20; width: parent.width - 40; visible: sheet.mode === "profile"
                    color: "#99ffffff"; size: 14; wrapMode: Text.Wrap
                    text: "Вход, личная коллекция и полные треки откроются на сайте Яндекса внутри приложения. В нативном плеере доступны фрагменты. Лайки и плейлисты сохраняются на этом устройстве."
                }
                Column {
                    visible: sheet.mode === "new"; width: parent.width - 40; x: 20; spacing: 16
                    TextField {
                        id: input
                        width: parent.width; height: 48; placeholderText: "Название"; maximumLength: 80
                        leftPadding: 16; font.pixelSize: 16; color: "white"; placeholderTextColor: "#99ffffff"
                        background: Rectangle { radius: 12; color: "#333333" }
                        onAccepted: sheet.save()
                    }
                    Pill { text: "Создать"; primary: true; enabled: !!input.text.trim(); height: 48; width: parent.width; onClicked: sheet.save() }
                }
            }
        }
    }
}
