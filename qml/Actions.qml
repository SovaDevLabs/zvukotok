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
        if (mode === "new" || mode === "newCloud") { input.clear(); input.forceActiveFocus() }
        if (mode === "add" && session.signedIn && !song.localUrl) session.playlists.ensure()
        scroll.contentY = 0
    }
    function hide() { Qt.inputMethod.hide(); mode = "" }
    function rows() {
        var t = song || {}
        if (mode === "mix") return [
            ["wave", session.signedIn ? "Моя волна" : "Войти для Моей волны", function() { app.wave() }],
            ["heart", "По моим лайкам", function() { app.startMix(true, true) }],
            ["history", "По истории", function() { app.startMix(false, true) }],
            ["list", "Чарт", function() {
                session.stopWave()
                radio.clear()
                if (chart.items.length) deck.setQueue(chart.items, 0, "Чарт", true)
                else chart.retry()
            }]
        ]
        if (mode === "profile") return session.signedIn ? [
            ["wave", "Моя волна", function() { app.wave() }],
            ["library", "Коллекция", function() { app.gotoTab(3) }],
            ["close", "Выйти из аккаунта", function() { sheet.show("signout") }]
        ] : [
            ["user", "Войти с Яндекс ID", function() { login.open() }],
            ["library", "Музыка на устройстве", function() { app.gotoTab(3) }]
        ]
        if (mode === "signout" || mode === "forget") return [
            ["close", "Отмена", function() {}],
            ["check", "Выйти и забыть аккаунт", function() {
                login.close()
                session.logout(true)
            }]
        ]
        if (mode === "concert") return [
            ["ticket", t.subtitle || "Концерт", function() {}],
            ["link", "Билеты в Яндекс Афише", function() { Qt.openUrlExternally(t.url) }]
        ]
        if (mode === "sleep") return [-1, 5, 15, 30, 45, 60, 0].map(function(n) {
            var title = n === -1 ? "В конце трека" : n ? n + " мин" : "Выключить"
            return [deck.sleepMinutes === n ? "check" : "clock", title, function() { deck.sleep(n); app.notify(title) }]
        })
        if (mode === "add") {
            var choices = []
            if (session.signedIn && !session.playlists.restricted && !t.localUrl) {
                choices.push(["plus", "Новый плейлист в Яндекс Музыке", function() { sheet.show("newCloud", t) }])
                if (session.playlists.busy) choices.push(["clock", "Загрузка плейлистов…", function() {}])
                if (session.playlists.failure) choices.push(["list", "Обновить плейлисты", function() {
                    session.playlists.retry()
                    sheet.show("add", t)
                }])
                session.playlists.items.forEach(function(list) {
                    if (list.owned) choices.push(["list", list.title, function() { session.edit(list.id, t, false) }])
                })
            }
            choices.push(["plus", "Новый плейлист на устройстве", function() { sheet.show("new", t) }])
            return choices.concat(library.lists.map(function(list) {
                return ["list", list.title, function() { library.change(list.id, t, false); app.notify("Добавлено в «" + list.title + "»") }]
            }))
        }
        if (mode !== "track") return []
        var items = [
            ["heart", app.hasLike(t) ? "Убрать из любимых" : "Мне нравится", function() { app.like(t) }],
            ["plus", "Добавить в плейлист", function() { sheet.show("add", t) }],
            ["next", "Играть следующим", function() { deck.append(t, true); app.notify("Трек будет следующим") }],
            ["queue", "В конец очереди", function() { deck.append(t, false); app.notify("Добавлено в очередь") }]
        ]
        if (!t.localUrl) items.push(["radio", "Похожие треки", function() { app.detail(t, "similar") }])
        if (playlist) items.push(["close", "Убрать из плейлиста", function() {
            if (sheet.playlist.indexOf(":") > 0) session.edit(sheet.playlist, t, true)
            else library.change(sheet.playlist, t, true)
        }])
        if (t.artistId) items.push(["artist", "К исполнителю", function() {
            app.detail({id:t.artistId, title:t.subtitle.split(", ")[0], type:"artist", cover:t.portrait, miniPlayer:t.miniPlayer})
        }])
        if (t.albumId) items.push(["album", "К альбому", function() {
            app.detail({id:t.albumId, title:t.albumTitle || t.title, subtitle:t.subtitle, type:"album", cover:t.cover, miniPlayer:t.miniPlayer})
        }])
        return items
    }
    function save() {
        if (!input.text.trim()) return
        if (mode === "newCloud") session.createList(input.text, song)
        else { library.create(input.text, song); app.notify("Плейлист создан на устройстве") }
        hide()
    }
    Rectangle { anchors.fill: parent; color: "#99000000"; MouseArea { anchors.fill: parent; onClicked: sheet.hide() } }
    Rectangle {
        id: panel
        width: parent.width; radius: 22
        height: Math.min(parent.height * 0.86, body.height + 32) + 22
        y: Math.max(0, parent.height - height + 22 - ((sheet.mode === "new" || sheet.mode === "newCloud") && Qt.inputMethod.visible ? Qt.inputMethod.keyboardRectangle.height / app.unit : 0))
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
                    text: ({mix:"Что включить", profile:session.signedIn ? session.name : "Яндекс Музыка", forget:"Забыть аккаунт?", signout:"Выйти из аккаунта?", newCloud:"Новый плейлист в Музыке", sleep:"Таймер сна", add:"Добавить в плейлист", new:"Новый плейлист"})[sheet.mode] || (sheet.song ? sheet.song.title : "")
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
                    text: session.statusUnknown ? "Вход выполнен. Яндекс Музыка не сообщила статус подписки." :
                          session.signedIn ? (session.plus ? "Яндекс Плюс активен" : "Яндекс Плюс не подтверждён") :
                          "В гостевом режиме доступны фрагменты. Подключите аккаунт с подпиской для полных треков, коллекции и Моей волны."
                }
                Column {
                    visible: sheet.mode === "new" || sheet.mode === "newCloud"; width: parent.width - 40; x: 20; spacing: 16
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
