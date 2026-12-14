import QtQuick 2.15

Item {
    id: page
    property var entry
    property string kind
    readonly property bool cloud: kind === "cloudPlaylist" || kind === "cloudLikes"
    readonly property bool remote: !cloud && ["likes", "history", "deviceHistory", "local", "queue", "device"].indexOf(kind) < 0
    readonly property bool playable: kind !== "artistAlbums" && kind !== "concerts"
    function items() {
        if (kind === "device") return deviceMusic.items
        if (kind === "likes") return library.likes
        if (kind === "history") return app.history
        if (kind === "deviceHistory") return library.history
        if (kind === "cloudLikes") return session.likes.items
        if (kind === "cloudPlaylist") return privateSongs.items
        if (kind === "local") return library.songs(entry.id)
        if (kind === "queue") return deck.tracks
        return results.items
    }
    AccountFeed {
        id: privateSongs
        owner: session
        method: "playlist"
        key: page.entry.id || ""
        Component.onCompleted: if (page.kind === "cloudPlaylist") ensure()
    }
    Connections {
        target: session
        function onChangedPlaylist(id) { if (page.kind === "cloudPlaylist" && id === page.entry.id) privateSongs.refresh() }
    }
    Feed {
        id: results
        onReceived: if (!results.page) Qt.callLater(list.positionViewAtBeginning)
        Component.onCompleted: if (page.remote) open(page.kind, page.entry.id)
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: page.entry.miniPlayer || "#343329" }
            GradientStop { position: 0.75; color: "#000000" }
        }
        opacity: 0.75
    }
    Bar {
        id: bar
        title: ({deviceHistory:"На устройстве", cloudLikes:"Коллекция", cloudPlaylist:"Плейлист", device: "На устройстве", artist: "Исполнитель", album: "Альбом", playlist: "Плейлист", local: "Плейлист", similar: "Похожие треки",
                    artistAlbums: "Альбомы", concerts: "Концерты", chart: "Чарт", likes: "На устройстве", history: session.signedIn ? "В этом сеансе" : "На устройстве", queue: "Очередь"})[page.kind] || ""
    }
    TrackList {
        id: list; width: parent.width; y: bar.height; height: parent.height - y
        origin: page.entry.title
        feed: page.kind === "cloudLikes" ? session.likes : page.kind === "cloudPlaylist" ? privateSongs : page.remote ? results : null
        model: page.items()
        playlistId: (page.kind === "local" || (page.kind === "cloudPlaylist" && page.entry.owned)) ? page.entry.id : ""
        queue: page.kind === "queue"
        accountList: page.cloud
        numbered: page.kind === "chart"
        emptyText: page.kind === "concerts" ? "Пока нет объявленных концертов" : "Пока пусто"
        Component.onCompleted: if (queue && deck.index > 2) positionViewAtIndex(deck.index, ListView.Center)
        header: Column {
            width: list.width
            spacing: 12
            Item {
                width: parent.width; height: page.entry.cover ? Math.min(196, width * 0.47) : 0
                Art {
                    visible: !!page.entry.cover; width: parent.height; height: width
                    radius: page.kind === "artist" ? width / 2 : 12
                    anchors.centerIn: parent; url: page.entry.cover || ""
                }
            }
            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width - 40; wrapMode: Text.Wrap
                maximumLineCount: 3
                horizontalAlignment: Text.AlignHCenter
                text: page.entry.title; strong: true; size: 26
            }
            Txt {
                visible: !!text
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width - 40; horizontalAlignment: Text.AlignHCenter
                color: "#99ffffff"; text: page.entry.subtitle || ""; size: 14
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: page.kind === "artist"; spacing: 6
                Pill { text: "Альбомы"; onClicked: app.detail(page.entry, "artistAlbums") }
                Pill { text: "Концерты"; onClicked: app.detail(page.entry, "concerts") }
            }
            Pill {
                visible: page.kind === "device"
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Добавить из файлов"
                onClicked: importer.active = true
            }
            Row {
                visible: page.playable && !list.queue && (page.kind !== "device" || list.count > 0)
                enabled: list.count > 0
                opacity: enabled ? 1 : 0.4
                anchors.horizontalCenter: parent.horizontalCenter; spacing: 10
                Pill {
                    text: "Слушать"; width: 144; height: 48; primary: true
                    onClicked: { deck.shuffle = false; list.play(0) }
                }
                Tool {
                    icon: "shuffle"; label: "Перемешать"; fill: "#20ffffff"
                    onClicked: { deck.shuffle = true; list.play(Math.floor(Math.random() * list.count)) }
                }
            }
            Item { width: 1; height: 2 }
        }
    }
}
