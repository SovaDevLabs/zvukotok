import QtQuick 2.15

Item {
    id: feed
    visible: false
    property int handle: -1
    readonly property bool busy: handle > 0
    property string failure
    property var items: []
    property string kind
    property string key
    property int page: 0
    property bool more: false
    signal received()
    function clear() {
        if (busy) catalog.cancel(handle)
        handle = -1
        page = 0
        items = []
        failure = ""
        more = false
    }
    function open(type, id) {
        clear()
        kind = type
        key = id || ""
        handle = catalog.request(kind, key, page)
    }
    function retry() {
        if (!busy && kind) {
            failure = ""
            handle = catalog.request(kind, key, page)
        }
    }
    function nextPage() {
        if (more && !busy && !failure) { ++page; retry() }
    }
    Component.onDestruction: if (busy) catalog.cancel(handle)
    Connections {
        target: catalog
        function onFinished(id, rows, hasMore) {
            if (id !== feed.handle) return
            feed.handle = -1
            feed.items = feed.page ? feed.items.concat(rows.slice()) : rows.slice()
            feed.more = hasMore && rows.length > 0
            feed.received()
        }
        function onFailed(id, message, status) {
            if (id !== feed.handle) return
            feed.handle = -1
            feed.failure = message
        }
    }
}
