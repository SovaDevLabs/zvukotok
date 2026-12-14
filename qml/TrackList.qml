import QtQuick 2.15

ListView {
    id: view
    property string origin
    property var feed: null
    property string playlistId
    property bool numbered: false
    property bool queue: false
    property string emptyText: "Здесь пока нет треков"
    signal activated()
    clip: true
    reuseItems: true
    cacheBuffer: 150
    boundsBehavior: Flickable.DragOverBounds
    onContentYChanged: if (feed && contentY + height > contentHeight - 200) feed.nextPage()
    function play(at) {
        if (queue) deck.select(at)
        else deck.setQueue(model, at, origin, true)
        activated()
    }
    delegate: Entry {
        width: view.width
        record: modelData
        hasMenu: record.type === "track"
        active: hasMenu && !!deck.current && deck.current.id === record.id
        prefix: view.numbered ? String(index + 1) : ""
        artSize: hasMenu ? 48 : 58
        onChosen: {
            if (hasMenu) view.play(index)
            else if (record.type === "concert") app.account(record.url)
            else app.detail(record)
        }
        onOptions: app.options(record, view.playlistId)
    }
    footer: Item {
        width: view.width
        height: footerStatus.visible ? Math.max(100, footerStatus.implicitHeight + 40) : 12
        Status {
            id: footerStatus
            anchors.centerIn: parent
            width: parent.width
            busy: !!view.feed && view.feed.busy
            error: view.feed ? view.feed.failure : ""
            visible: !view.count || busy || !!error
            empty: view.emptyText
            onRetry: if (view.feed) view.feed.retry()
        }
    }
}
