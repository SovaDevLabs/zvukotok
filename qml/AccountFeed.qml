import QtQuick 2.15

Item {
    id: feed
    visible: false
    property var owner
    property string method
    property string key
    property bool busy: false
    property bool more: false
    property bool loaded: false
    property var items: []
    property var ids: []
    property int page: 0
    property int serial: 0
    property string failure
    property bool restricted: false
    signal received()
    function clear() {
        ++serial
        items = []
        ids = []
        page = 0
        more = false
        busy = false
        loaded = false
        failure = ""
        restricted = false
    }
    function refresh() {
        clear()
        retry()
    }
    function ensure() { if (!loaded && !failure && !busy) retry() }
    function nextPage() {
        if (more && !busy && !failure) retry()
    }
    function retry() {
        if (!owner || !owner.signedIn || busy) return
        busy = true
        failure = ""
        var seq = ++serial
        var methodName = method
        var args = []
        if (method === "playlist") args = [key, page]
        if (method === "likes") {
            if (page) {
                methodName = "liked_tracks"
                args = [ids.slice(page * 50, (page + 1) * 50)]
            } else args = [0]
        }
        owner.request(methodName, args, function(result) {
            if (!feed || seq !== feed.serial) return
            restricted = !result.ok && result.error === "restricted"
            if (result.ok) {
                if (result.ids) ids = result.ids.slice()
                items = page ? items.concat(result.items.slice()) : result.items.slice()
                ++page
                loaded = true
                more = method === "likes" ? page * 50 < ids.length : !!result.more
            } else failure = owner.message(result.error)
            busy = false
            if (result.ok) received()
        })
    }
}
