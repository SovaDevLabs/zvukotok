import QtQuick 2.15

Item {
    id: collection
    property int section: 0
    readonly property var feed: session.signedIn && section < 3
                                ? [session.playlists, session.albums, session.artists][section] : null
    readonly property bool local: !feed
    readonly property bool denied: !!feed && feed.restricted
    function selectSection(index) {
        section = index
        chips.positionViewAtIndex(index, ListView.Contain)
    }
    function load() {
        if (feed) feed.ensure()
        view.positionViewAtBeginning()
    }
    onFeedChanged: if (view) load()
    Component.onCompleted: load()
    Bar { id: bar; title: "Коллекция"; back: false }
    ListView {
        id: chips
        visible: session.signedIn
        y: bar.height; width: parent.width; height: visible ? 50 : 0
        leftMargin: 16; rightMargin: 16; spacing: 7; clip: true
        orientation: ListView.Horizontal
        model: ["Плейлисты", "Альбомы", "Артисты", "На устройстве"]
        delegate: Pill {
            y: 4; height: 36; text: modelData; primary: index === collection.section
            onClicked: collection.selectSection(index)
        }
    }
    ListView {
        id: view
        width: parent.width; y: chips.y + chips.height; height: parent.height - y; clip: true
        model: collection.feed ? collection.feed.items : library.lists
        reuseItems: true; cacheBuffer: 150
        header: Column {
            width: collection.width
            spacing: 4
            Rectangle {
                width: parent.width - 32; x: 16; height: 72; radius: 18
                color: profile.pressed ? "#303033" : "#1d1d20"
                visible: !session.signedIn
                Glyph { name: "user"; x: 16; anchors.verticalCenter: parent.verticalCenter; color: app.yellow }
                Column {
                    x: 54; width: parent.width - 93; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Txt { width: parent.width; strong: true; text: "Войти с Яндекс ID" }
                    Txt { width: parent.width; color: "#acacb0"; size: 13; text: "Моя волна и коллекция Яндекса" }
                }
                Glyph { name: "chevron"; x: parent.width - 34; anchors.verticalCenter: parent.verticalCenter; color: "#a6a6a6" }
                MouseArea { id: profile; anchors.fill: parent; onClicked: login.open() }
            }
            Row {
                visible: collection.local || collection.section === 0
                x: 16; width: parent.width - 32; spacing: 10
                Repeater {
                    model: ["Мне нравится", "История"]
                    Rectangle {
                        width: (collection.width - 42) / 2; height: 120; radius: 16; clip: true
                        property bool cloud: !collection.local && session.cloudLikes && index === 0
                        property var songs: index === 1 ? (collection.local ? library.history : app.history) : cloud ? app.favourites : library.likes
                        gradient: Gradient {
                            GradientStop { position: 0; color: index ? "#234c6d" : "#8a294c" }
                            GradientStop { position: 1; color: index ? "#14212a" : "#33192a" }
                        }
                        Glyph {
                            name: index ? "history" : "liked"; width: 31; height: width
                            x: 14; y: 15; color: index ? "#bcdfff" : "#ff8099"
                        }
                        Column {
                            x: 14; y: 62; width: parent.width - 20; spacing: 3
                            Txt { width: parent.width; text: modelData; strong: true; size: 17 }
                            Txt {
                                color: "#beffffff"; size: 13
                                text: !index && !collection.local && session.likes.restricted ? "На устройстве" :
                                      cloud && session.likes.busy ? "Загрузка…" : cloud && session.likes.failure ? "Повторить" :
                                      "Треков · " + (cloud ? session.likes.ids.length : songs.length)
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (parent.cloud && session.likes.failure) session.likes.retry()
                                app.local(index ? (collection.local ? "deviceHistory" : "history") : parent.cloud ? "cloudLikes" : "likes", modelData)
                            }
                        }
                    }
                }
            }
            Entry {
                visible: collection.local
                width: parent.width; artSize: 52; symbol: "note"
                record: ({title:"Свои треки", subtitle:deviceMusic.items.length ? "Треков · " + deviceMusic.items.length : "Импорт из файлов"})
                onChosen: app.local("device", record.title)
            }
            Row {
                width: parent.width - 20; x: 16; height: 56
                Txt {
                    height: parent.height; strong: true; width: parent.width - 48; size: 23
                    text: collection.local ? "Мои плейлисты" : ["Плейлисты", "Альбомы", "Артисты"][collection.section]
                }
                Tool {
                    icon: collection.local ? "link" : "repeat"; iconSize: 20
                    label: collection.local ? "Открыть по ссылке" : "Обновить"
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: {
                        if (collection.local) app.search()
                        else {
                            collection.feed.refresh()
                            if (collection.section === 0) session.likes.refresh()
                        }
                    }
                }
            }
            Entry {
                visible: collection.local || (collection.section === 0 && !collection.denied)
                width: parent.width; artSize: 52; symbol: "plus"
                record: ({title:"Новый плейлист", subtitle:collection.local ? "На устройстве" : "Приватный · Яндекс Музыка"})
                onChosen: actions.show(collection.local ? "new" : "newCloud")
            }
        }
        delegate: Entry {
            width: collection.width; artSize: 56
            symbol: collection.local || collection.section === 0 ? "list" : collection.section === 1 ? "album" : "artist"
            record: modelData && modelData.items ? ({title:modelData.title, cover:modelData.items.length ? modelData.items[0].cover : "",
                      subtitle:"Треков · " + modelData.items.length}) : modelData
            onChosen: {
                if (collection.local) app.local("local", modelData.title, modelData.id)
                else app.detail(record, record.type === "playlist" ? "cloudPlaylist" : record.type)
            }
        }
        footer: Column {
            width: collection.width; spacing: 8
            Status {
                width: parent.width; visible: !collection.local && (busy || !!error || !view.count)
                busy: !!collection.feed && collection.feed.busy
                error: collection.denied ? "Яндекс не открыл приложению этот раздел коллекции." :
                       collection.feed ? collection.feed.failure : ""
                onRetry: if (collection.feed) collection.feed.retry()
            }
            Pill {
                visible: collection.denied
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Музыка на устройстве"
                primary: true
                onClicked: collection.selectSection(3)
            }
        }
    }
}
