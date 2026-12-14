import QtQuick 2.15
import QtTest 1.2
import "../../qml" as App

TestCase {
    id: suite
    name: "Account"
    property var calls: []
    QtObject {
        id: transport
        property bool ready: true
        function send(method, args, reply) { suite.calls.push({method:method, args:args, reply:reply}) }
    }
    App.Session { id: session; bridge: transport }
    SignalSpy { id: wave; target: session; signalName: "waveReady" }
    SignalSpy { id: warnings; target: session; signalName: "warning" }

    function call(name) {
        var next = calls.shift()
        verify(!!next)
        compare(next.method, name)
        return next
    }
    function init() {
        if (session.signedIn) session.logout(true)
        calls = []
        wave.clear()
        warnings.clear()
        session.activate({uid: "12", name: "Имя", plus:true})
        verify(session.signedIn && session.plus)
    }
    function test_staleReply() {
        var pending = call("account.likes")
        session.remember({id:"1"})
        session.logout(true)
        call("signin.logout")
        pending.reply({ok:true, ids:["9"], items:[{id:"9"}]})
        compare(session.likes.items.length, 0)
        compare(session.history.length, 0)
        verify(!session.signedIn && !session.plus)
    }
    function test_likeRequiresSuccess() {
        call("account.likes").reply({ok:true, ids:[], items:[]})
        var song = {id:"5"}
        session.toggle(song)
        session.toggle(song)
        compare(calls.length, 1)
        call("account.like").reply({ok:false, error:"network"})
        verify(!session.has(song))
        session.toggle(song)
        call("account.like").reply({ok:true})
        verify(session.has(song))
        compare(session.likes.items.length, 1)
        session.toggle(song)
        call("account.like").reply({ok:true})
        verify(!session.has(song))
    }
    function test_restrictedCollectionKeepsIdentity() {
        call("account.likes").reply({ok:false, error:"restricted"})
        verify(session.signedIn)
        compare(session.likes.failure, session.message("restricted"))
        session.wave("", true)
        call("account.wave").reply({ok:false, error:"restricted"})
        compare(warnings.count, 1)
        verify(session.signedIn && !session.waveBusy)
        compare(calls.length, 0)
    }
    function test_restrictedBackgroundWaveIsQuiet() {
        call("account.likes").reply({ok:true, ids:[], items:[]})
        session.wave("", false)
        call("account.wave").reply({ok:false, error:"restricted"})
        compare(warnings.count, 0)
        verify(session.signedIn && !session.waveBusy)
    }
    function test_pages() {
        var ids = []
        for (var n = 0; n < 52; ++n) ids.push(String(n))
        call("account.likes").reply({ok:true, ids:ids, items:ids.slice(0, 50).map(function(id){ return {id:id} })})
        verify(session.likes.more && session.has({id:"51"}))
        session.likes.nextPage()
        session.likes.nextPage()
        var pending = call("account.liked_tracks")
        compare(pending.args[0].join(","), "50,51")
        pending.reply({ok:true, items:[{id:"50"}, {id:"51"}]})
        compare(session.likes.items.length, 52)
        verify(!session.likes.more)
        compare(calls.length, 0)
    }
    function test_playWhileWaveLoads() {
        call("account.likes").reply({ok:true, ids:[], items:[]})
        session.wave("", false)
        session.wave("", true)
        compare(calls.length, 1)
        call("account.wave").reply({ok:true, items:[{id:"5"}]})
        compare(wave.count, 1)
        compare(wave.signalArguments[0][2], true)
    }
    function test_cancelledWave() {
        call("account.likes").reply({ok:true, ids:[], items:[]})
        session.wave("", true)
        session.stopWave()
        call("account.wave").reply({ok:true, items:[{id:"3"}]})
        compare(wave.count, 0)
        session.wave("4", true)
        var pending = call("account.wave")
        compare(pending.args[0], "4")
        pending.reply({ok:true, items:[{id:"5"}]})
        compare(wave.count, 1)
        compare(wave.signalArguments[0][1], true)
        verify(!session.waveBusy)
    }
    function test_feedbackCannotLogOut() {
        call("account.likes").reply({ok:true, ids:[], items:[]})
        session.request("feedback", ["start", "3", 0])
        call("account.feedback").reply({ok:false, error:"auth"})
        verify(session.signedIn)
        session.likes.refresh()
        call("account.likes").reply({ok:false, error:"auth"})
        verify(!session.signedIn)
        call("account.logout")
        compare(warnings.count, 1)
    }
    function test_createAndPopulate() {
        call("account.likes").reply({ok:true, ids:[], items:[]})
        session.createList("Утро", {id:"4", albumId:"2"})
        call("account.create_playlist").reply({ok:true, item:{id:"12:9"}})
        var change = call("account.change_playlist")
        compare(change.args.join(","), "12:9,4,2,false")
        change.reply({ok:true})
        call("account.playlists").reply({ok:true, items:[{id:"12:9"}]})
        compare(session.playlists.items[0].id, "12:9")
    }
}
