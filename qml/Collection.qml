import QtQuick 2.15

Item {
    id: collection
    Bar { id: bar; title: "Коллекция"; back: false }
    ListView {
        width: parent.width; y: bar.height; height: parent.height - y; clip: true
        model: library.lists
        header: Column {
            width: collection.width
            Entry {
                width: parent.width; record: ({title:"Яндекс Музыка", subtitle:"Вход и коллекция аккаунта"})
                symbol: "user"; onChosen: app.profile()
            }
            Txt { x: 16; height: 56; strong: true; size: 23; text: "На устройстве" }
            Entry {
                width: parent.width; artSize: 64; symbol: "liked"
                record: ({title:"Мне нравится", cover:library.likes.length ? library.likes[0].cover : "", subtitle:"Треков • " + library.likes.length})
                onChosen: app.local("likes", record.title)
            }
            Entry {
                width: parent.width; artSize: 64; symbol: "history"
                record: ({title:"История", cover:library.history.length ? library.history[0].cover : "", subtitle:"Треков • " + library.history.length})
                onChosen: app.local("history", record.title)
            }
            Entry {
                width: parent.width; artSize: 64; symbol: "note"
                record: ({title:"Свои треки", subtitle:deviceMusic.items.length ? "Треков • " + deviceMusic.items.length : "Импорт из файлов"})
                onChosen: app.local("device", record.title)
            }
            Txt { x: 16; height: 56; strong: true; size: 23; text: "Плейлисты" }
            Entry {
                width: parent.width; artSize: 64; symbol: "plus"; record: ({title: "Новый плейлист"})
                onChosen: actions.show("new")
            }
            Entry {
                width: parent.width; artSize: 64; symbol: "link"; record: ({title: "Открыть по ссылке"})
                onChosen: app.search()
            }
        }
        delegate: Entry {
            width: collection.width; artSize: 64; symbol: "list"
            record: ({title:modelData.title, cover:modelData.items.length ? modelData.items[0].cover : "", subtitle:"Треков • " + modelData.items.length})
            onChosen: app.local("local", modelData.title, modelData.id)
        }
    }
}
