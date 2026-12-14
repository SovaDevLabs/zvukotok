import QtQuick 2.15
import QtQuick.Window 2.15
import QtQuick.Controls 2.15

Window {
    id: app
    width: 390; height: 800
    visible: true
    color: "black"
    title: "Звукоток"
    property real unit: Math.max(0.7, Math.min(width / 382, height / 646))
    property int tab: 0
    readonly property bool atHome: tab === 0 && pages.depth === 1
    readonly property bool mini: !atHome && !!deck.current
    readonly property var history: session.signedIn ? session.history : library.history
    readonly property var favourites: session.cloudLikes ? session.likes.items : library.likes
    readonly property color yellow: "#ffff00"

    function notify(message) {
        toastText.text = message
        toastTimer.restart()
    }
    function time(ms) {
        var seconds = Math.max(0, Math.floor(ms / 1000))
        return Math.floor(seconds / 60) + ":" + ("0" + seconds % 60).slice(-2)
    }
    function profile() { actions.show("profile") }
    function startMix(liked, autoplay) {
        var list = liked ? favourites : history
        var seed = mix.seed(list, radio.key) || mix.seed(list, "")
        if (!seed) {
            if (autoplay) notify(liked ? "Сначала отметьте трек из каталога" : "Сначала послушайте трек из каталога")
            return
        }
        session.stopWave()
        radio.title = liked ? "По моим лайкам" : "По истории"
        radio.autoplay = autoplay
        radio.continuation = false
        radio.open("similar", seed.id)
    }
    function wave() {
        if (!session.signedIn) { login.open(true); return }
        radio.clear()
        gotoTab(0)
        session.wave("", true)
    }
    function hasLike(t) {
        return t && session.cloudLikes && !t.localUrl ? session.has(t) : library.has(t)
    }
    function concert(record) {
        actions.show("concert", record)
    }
    function search(text) { pages.push(searchPage, {initial: text || ""}) }
    function detail(record, type) {
        player.open = false
        pages.push(songsPage, {entry: record, kind: type || record.type})
    }
    function local(type, title, id) { detail({title: title, id: id || ""}, type) }
    function showPlayer() { if (deck.current) player.open = true }
    function gotoTab(n) {
        Qt.inputMethod.hide()
        if (pages.depth > 1) pages.pop(null, StackView.Immediate)
        if (n !== tab) {
            tab = n
            pages.replace([homePage, discoverPage, concertsPage, collectionPage][tab], {}, StackView.Immediate)
        }
    }
    function back() {
        if (importer.active) {
            if (importer.item) importer.item.cancel()
        } else if (web.active) {
            if (web.item) web.item.goBack()
            else login.cancelWeb()
        } else if (actions.visible) actions.hide()
        else if (login.visible) login.close()
        else if (player.open) player.open = false
        else if (pages.depth > 1) { Qt.inputMethod.hide(); pages.pop() }
        else if (tab !== 0) gotoTab(0)
        else return false
        return true
    }
    function options(track, playlistId) { actions.show("track", track, playlistId) }
    function like(track) {
        if (session.cloudLikes && !track.localUrl) {
            session.toggle(track)
            return
        }
        library.toggle(track)
        notify(library.has(track) ? "Сохранено на устройстве" : "Убрано из любимых")
    }
    onClosing: close.accepted = !back()
    Shortcut { sequences: ["Escape", "Back"]; onActivated: app.back() }

    Loader {
        id: accountLoader
        active: false; asynchronous: true
        source: "AccountBridge.qml"
        onStatusChanged: if (status === Loader.Error) login.failed()
    }
    Session {
        id: session
        bridge: accountLoader.item
        onWarning: app.notify(text)
        onAuthenticated: {
            radio.clear()
            var resume = deck.current && !deck.current.localUrl && (deck.loaded || deck.resolving)
            var autoplay = deck.playing || deck.resolving
            if (login.resumeWave) {
                deck.reset()
                app.wave()
            } else if (resume) {
                deck.reset()
                if (autoplay) deck.start()
            } else if (!deck.current || (!deck.current.localUrl && !deck.playing)) {
                session.wave("", false)
            }
        }
        onEnded: {
            login.forget()
            radio.clear()
            player.open = false
            actions.hide()
            app.gotoTab(0)
            deck.reset()
            deck.tracks = []
            deck.index = -1
            deck.sourceKind = ""
            deck.tail = null
            deck.origin = ""
            if (chart.items.length) deck.setQueue(chart.items, 0, "Чарт", false)
        }
        onWaveReady: {
            if (continuing) {
                if (deck.sourceKind !== "wave") return
                var seen = {}
                deck.tracks.slice(-20).forEach(function(t) { seen[t.id] = true })
                var fresh = items.filter(function(t) { return !seen[t.id] })
                if (!fresh.length) return
                var skip = Math.min(deck.index, Math.max(0, deck.tracks.length + fresh.length - 80))
                deck.tracks = deck.tracks.slice(skip).concat(fresh)
                deck.index -= skip
            } else {
                if (!autoplay && (deck.playing || deck.resolving || (deck.current && deck.current.localUrl))) return
                deck.shuffle = false
                deck.repeat = 0
                deck.setQueue(items, 0, "Моя волна", autoplay, "wave")
            }
        }
    }

    Playback {
        id: deck
        accountBlocked: session.disconnecting
        onMoreRequested: {
            var liked = cursor.method === "likes"
            var first = cursor.page * 50
            var args = liked ? [cursor.ids.slice(first, first + 50)] : [cursor.key, cursor.page]
            session.request(liked ? "liked_tracks" : "playlist", args, function(result) {
                if (deck.tail !== cursor) return
                if (result.ok) {
                    var more = liked ? first + 50 < cursor.ids.length : result.more
                    deck.extend(cursor, result.items.slice(), more)
                } else {
                    cursor.busy = false
                    app.notify(session.message(result.error))
                }
            })
        }
        onStarted: {
            if (session.signedIn) session.remember(track)
            else library.remember(track)
            if (sourceKind === "wave") {
                if (tracks.length - index <= 3) session.wave(tracks[tracks.length - 1].id, true)
                return
            }
            session.stopWave()
            if (radio.busy && !radio.continuation) radio.clear()
            if (origin && origin === radio.title && tracks.length - index <= 4 && !radio.busy) {
                radio.continuation = true
                radio.open("similar", track.id)
            }
        }
        onWaveEvent: session.request("feedback", [eventType, trackId, seconds])
        onProblem: app.notify(description)
    }
    Library { id: library }
    Mix { id: mix }
    Feed {
        id: radio
        property string title
        property bool continuation: false
        property bool autoplay: false
        onFailureChanged: if (failure && autoplay && !continuation) app.notify(failure)
        onReceived: {
            if (continuation && deck.origin !== title) return
            if (!continuation && !autoplay && (deck.resolving || deck.playing || deck.origin !== "Чарт")) return
            var previous = continuation ? deck.tracks : app.history.slice(0, 10)
            var batch = mix.fresh(items, previous, key)
            if (!batch.length) {
                if (autoplay && !continuation) app.notify("Не нашлось новых похожих треков")
                return
            }
            if (continuation) {
                var skip = Math.min(deck.index, Math.max(0, previous.length + batch.length - 80))
                deck.tracks = previous.slice(skip).concat(batch)
                deck.index -= skip
            } else {
                deck.setQueue(batch, 0, title, autoplay)
            }
        }
    }
    Feed {
        id: chart
        Component.onCompleted: open("chart")
        onReceived: {
            if (!items.length || deck.current) return
            deck.setQueue(items, 0, "Чарт", false)
            if (!session.signedIn && library.likes.length && !radio.busy) app.startMix(true, false)
        }
    }
    Component { id: homePage; Home {} }
    Component { id: discoverPage; Discover {} }
    Component { id: concertsPage; Concerts {} }
    Component { id: collectionPage; Collection {} }
    Component { id: searchPage; Search {} }
    Component { id: songsPage; Songs {} }

    Rectangle {
        id: frame
        color: "#000000"
        width: Math.min(540, app.width / app.unit)
        height: app.height / app.unit
        anchors.centerIn: parent
        scale: app.unit
        StackView {
            id: pages
            width: parent.width; height: navigation.y - (app.mini ? 70 : 0)
            clip: true
            initialItem: homePage
            focus: true
            pushEnter: Transition { NumberAnimation { property: "x"; from: frame.width; to: 0; duration: 180; easing.type: Easing.OutCubic } }
            pushExit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 100 } }
            popEnter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 100 } }
            popExit: Transition { NumberAnimation { property: "x"; from: 0; to: frame.width; duration: 160; easing.type: Easing.OutCubic } }
        }
        MiniPlayer { visible: app.mini; x: 12; y: navigation.y - 66; width: parent.width - 24; height: 60 }
        Row {
            id: navigation
            anchors.bottom: parent.bottom
            height: 56; width: parent.width
            Repeater {
                model: ["wave", "discover", "ticket", "library"]
                Tool {
                    height: 56; width: navigation.width / 4
                    icon: modelData; label: ["Моя волна", "Что послушать", "Концерты", "Коллекция"][index]
                    selected: app.tab === index
                    iconSize: 26
                    tint: selected ? app.yellow : "#a3a3aa"
                    onClicked: app.gotoTab(index)
                }
            }
        }
        Player { id: player }
        SignIn { id: login }
        Actions { id: actions }
        Rectangle {
            visible: toastTimer.running
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - height - (app.mini && !player.open ? 138 : 72)
            width: Math.min(parent.width - 32, toastText.implicitWidth + 32)
            height: toastText.height + 24; radius: 16
            color: "#f2393939"
            Txt {
                id: toastText
                anchors.centerIn: parent; width: Math.min(implicitWidth, frame.width - 64)
                size: 14; wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
            }
            Timer { id: toastTimer; interval: 3100 }
        }
    }
    Loader {
        id: importer
        anchors.fill: parent; active: false
        source: "Importer.qml"
        onStatusChanged: if (status === Loader.Error) {
            active = false
            app.notify("Не удалось открыть Content Hub.")
        }
        Connections {
            target: importer.item
            function onClosed() { importer.active = false }
        }
    }
    Loader {
        id: web
        property string targetPage
        anchors.fill: parent; active: false
        source: "YandexView.qml"
        onLoaded: { item.unit = app.unit; item.openPage(targetPage); targetPage = "" }
        onStatusChanged: if (status === Loader.Error) {
            login.cancelWeb()
            app.notify("Не удалось открыть окно Яндекс ID.")
        }
        Connections {
            target: web.item
            function onDismissed() { login.cancelWeb() }
            function onAuthorized(address) { login.returned(address) }
        }
    }
}
