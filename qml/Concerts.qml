import QtQuick 2.15

Item {
    id: page
    property var artists: {
        var seen = {}, list = []
        library.likes.concat(library.history, chart.items).forEach(function(t) {
            if (!t.artistId || seen[t.artistId]) return
            seen[t.artistId] = true
            list.push({id:t.artistId, title:t.subtitle.split(", ")[0]})
        })
        return list
    }
    property string chosen: ""
    function selectFirst() {
        if (!chosen && artists.length) {
            chosen = artists[0].id
            events.open("concerts", chosen)
        }
    }
    onArtistsChanged: if (events) selectFirst()
    Component.onCompleted: selectFirst()
    Feed { id: events }
    Bar { id: bar; title: "Концерты"; back: false }
    Txt { x: 16; y: bar.height; height: 48; text: "Афиша по артистам"; size: 23; strong: true }
    ListView {
        id: chips
        x: 16; y: 112; width: parent.width - 16; height: 52; clip: true
        orientation: ListView.Horizontal; spacing: 6
        model: page.artists
        delegate: Pill {
            text: modelData.title; selected: page.chosen === modelData.id
            primary: selected
            onClicked: { page.chosen = modelData.id; events.open("concerts", page.chosen) }
        }
    }
    ListView {
        y: chips.y + chips.height; width: parent.width; height: parent.height - y; clip: true
        model: events.items
        delegate: MouseArea {
            width: page.width; height: 112
            Art { x: 16; y: 8; width: 96; height: 96; url: modelData.cover; symbol: "ticket" }
            Column {
                x: 126; width: parent.width - x - 12; spacing: 5; anchors.verticalCenter: parent.verticalCenter
                Txt { text: modelData.title; strong: true; width: parent.width }
                Txt { text: modelData.subtitle; size: 14; width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; color: "#afffffff" }
                Txt { text: modelData.price || "Подробнее"; size: 14; color: app.yellow }
            }
            onClicked: app.account(modelData.url)
        }
        footer: Status {
            width: page.width; y: 32
            visible: !events.items.length
            busy: events.busy || chart.busy; error: events.failure || chart.failure
            empty: "У этого артиста пока нет объявленных концертов"
            onRetry: if (events.failure) events.retry(); else chart.retry()
        }
    }
}
