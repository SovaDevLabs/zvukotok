import QtQuick 2.15
import QtQuick.Controls 2.15

Item {
    id: page
    property string initial
    property int category: 0
    readonly property string query: field.text.trim()
    readonly property bool playlistLink: /^(https:\/\/)?music\.yandex\.(ru|com|by|kz)\/(users|playlists)\//i.test(query)
    function run() {
        if (query.length) results.open(playlistLink ? "playlistInfo" :
            ["searchTracks", "searchArtists", "searchAlbums", "searchPlaylists"][category], query)
    }
    StackView.onActivated: if (!initial) field.forceActiveFocus()
    Component.onCompleted: {
        field.text = initial
        if (!initial) field.forceActiveFocus()
    }
    Feed { id: results }
    Timer { id: delay; interval: 310; onTriggered: page.run() }
    onQueryChanged: {
        if (results) {
            results.clear()
            delay.restart()
        }
    }
    Tool { y: 8; icon: "back"; label: "Назад"; onClicked: app.back() }
    TextField {
        id: field
        x: 48; y: 10; width: parent.width - 64; height: 44
        placeholderText: "Треки, артисты, плейлисты"
        placeholderTextColor: "#88ffffff"
        color: "white"; selectionColor: "#80666666"
        font.pixelSize: 16; leftPadding: 16; rightPadding: 42
        selectByMouse: true
        maximumLength: 512
        inputMethodHints: Qt.ImhNoPredictiveText
        background: Rectangle { radius: 22; color: "#1f1f1f" }
        onAccepted: {
            if (page.query) {
                if (!page.playlistLink) library.search(page.query)
                delay.stop(); page.run()
            }
            Qt.inputMethod.hide()
        }
        Tool { visible: !!field.text; icon: "close"; label: "Очистить"; iconSize: 18
            anchors.right: parent.right; height: parent.height; onClicked: field.clear() }
    }
    ListView {
        id: categories
        x: 6; y: 65; width: parent.width - 12; height: 46
        orientation: ListView.Horizontal; clip: true
        model: ["Треки", "Артисты", "Альбомы", "Плейлисты"]
        delegate: Pill {
            fontSize: 14; width: categories.width * [0.2,0.24,0.26,0.3][index]
            text: modelData; selected: index === page.category; flat: true; height: 36
            onClicked: {
                page.category = index; categories.currentIndex = index
                delay.stop(); page.run(); Qt.inputMethod.hide()
            }
        }
    }
    TrackList {
        y: categories.y + categories.height; width: parent.width; height: parent.height - y
        visible: !!page.query && !delay.running
        origin: "Поиск"; feed: results; model: results.items
        emptyText: "Ничего не найдено"
        onDraggingChanged: if (dragging) Qt.inputMethod.hide()
        onActivated: {
            Qt.inputMethod.hide()
            if (!page.playlistLink) library.search(page.query)
        }
    }
    ListView {
        y: categories.y + categories.height; width: parent.width; height: parent.height - y
        clip: true; visible: !page.query
        model: library.queries
        header: Txt {
            x: 18; height: 54
            text: library.queries.length ? "Искали недавно" : "Можно вставить ссылку на плейлист"
            color: "#aaffffff"; size: 15
        }
        delegate: Entry {
            record: ({title: modelData}); artSize: 36; symbol: "history"; width: page.width
            onChosen: { field.text = modelData; Qt.inputMethod.hide() }
        }
        footer: Pill { x: 16; visible: library.queries.length > 0; text: "Очистить историю"; onClicked: library.clearSearches() }
    }
}
