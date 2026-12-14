import QtQuick 2.15
import QtTest 1.2
import "../../qml" as App

Item {
    id: app
    width: 380; height: 650
    readonly property real unit: 0.001
    readonly property color yellow: "#ffff00"
    readonly property var history: session.history
    readonly property var favourites: session.cloudLikes ? session.likes.items : library.likes
    QtObject {
        id: library
        property var history: []
        property var likes: [{id:"12"}]
        property var lists: [{id:"4", title:"Локальный", items:[]}]
    }
    QtObject { id: deviceMusic; property var items: [] }
    QtObject {
        id: transport
        property bool ready: true
        property var pending: ({})
        function send(method, args, reply) { pending[method] = reply }
    }
    App.Session { id: session; bridge: transport }
    App.Collection { id: collection; anchors.fill: parent }

    TestCase {
        name: "Collection"
        when: windowShown
        function test_loginWhileCollectionIsOpen() {
            verify(collection.local && !collection.feed)
            session.activate({uid:"42", statusUnknown:true})
            compare(collection.feed, session.playlists)
            verify(!collection.local && session.playlists.busy)
            transport.pending["account.playlists"]({ok:false, error:"restricted"})
            transport.pending["account.likes"]({ok:false, error:"restricted"})
            verify(session.signedIn && !session.cloudLikes && collection.denied)
            compare(app.favourites[0].id, "12")
            collection.selectSection(3)
            verify(collection.local && !collection.feed && !collection.denied)
            collection.selectSection(0)
            verify(collection.denied)
            collection.feed.retry()
            session.likes.retry()
            transport.pending["account.playlists"]({ok:true, items:[{id:"42:5", title:"Плейлист"}]})
            transport.pending["account.likes"]({ok:true, ids:["45"], items:[{id:"45"}]})
            verify(!collection.denied && session.cloudLikes)
            compare(app.favourites[0].id, "45")
            compare(collection.feed.items.length, 1)
            collection.selectSection(1)
            compare(collection.feed, session.albums)
            session.logout(true)
            transport.pending["signin.logout"]({ok:true})
            transport.pending["account.albums"]({ok:true, items:[{id:"88"}]})
            verify(collection.local && !collection.feed && !session.signedIn)
            compare(session.albums.items.length, 0)
            compare(app.favourites[0].id, "12")
        }
    }
}
