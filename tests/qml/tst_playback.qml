import QtQuick 2.15
import QtTest 1.2
import "../../qml" as App

TestCase {
    id: suite
    name: "Playback"
    property var requests: []
    readonly property var songs: [{id: "1"}, {id: "2"}, {id: "3"}]
    App.Playback { id: deck }
    SignalSpy { id: problems; target: deck; signalName: "problem" }

    Component {
        id: fakeResolver
        Item {
            property bool ready: true
            signal failed()
            function lookup(trackId, done) {
                suite.requests.push({id: trackId, reply: done})
            }
        }
    }

    function initTestCase() {
        // Replace the inactive resolver before any track can trigger a real lookup.
        var loader = null
        for (var i = 0; i < deck.children.length; ++i) {
            var item = deck.children[i]
            if (item.sourceComponent !== undefined && String(item.source).endsWith("Resolver.qml"))
                loader = item
        }
        verify(loader !== null)
        verify(!loader.active)
        loader.asynchronous = false
        loader.sourceComponent = fakeResolver
        loader.active = true
        verify(loader.item && loader.item.ready)
    }

    function init() {
        deck.reset()
        deck.tracks = []
        deck.index = -1
        deck.origin = ""
        deck.sourceKind = ""
        deck.tail = null
        deck.accountBlocked = false
        deck.shuffle = false
        deck.repeat = 0
        deck.sleep(0)
        requests = []
        problems.clear()
    }

    function test_emptyQueue() {
        deck.start()
        deck.step(1, false)
        deck.seek(0.5)
        compare(deck.current, null)
        compare(deck.index, -1)
        compare(deck.progress, 0)
        compare(requests.length, 0)
        verify(!deck.playing && !deck.resolving)
        deck.append(songs[0], true)
        compare(deck.index, 0)
        compare(deck.current.id, "1")
    }

    function test_queueChanges() {
        var input = songs.slice()
        deck.setQueue(input, 1, "Чарт", false)
        input.pop()
        deck.append({id: "4"}, true)
        deck.append({id: "5"}, false)
        deck.setQueue([], 0, "Пусто", true)
        deck.setQueue(songs, 99, "Ошибка", true)
        deck.select(-1)
        compare(deck.origin, "Чарт")
        compare(deck.current.id, "2")
        compare(deck.tracks.map(function(t) { return t.id }).join(","), "1,2,4,3,5")
        compare(requests.length, 0)
    }

    function test_manualNavigationWraps() {
        deck.setQueue(songs, 0, "Альбом", false)
        deck.step(-1, false)
        compare(deck.current.id, "3")
        deck.step(1, false)
        compare(deck.current.id, "1")
        compare(requests.length, 2)
    }

    function test_endOfQueue() {
        deck.setQueue(songs, 2, "Альбом", false)
        deck.step(1, true)
        compare(deck.index, 2)
        verify(!deck.resolving)
        compare(requests.length, 0)
        deck.repeat = 1
        deck.step(1, true)
        compare(deck.index, 0)
        compare(requests[0].id, "1")
    }

    function test_repeatOne() {
        deck.setQueue(songs, 1, "Альбом", false)
        deck.repeat = 2
        deck.step(1, true)
        compare(requests[0].id, "2")
        deck.step(1, false)
        compare(requests[1].id, "3")
    }

    function test_shuffleSkipsCurrent() {
        deck.setQueue(songs, 0, "Альбом", false)
        deck.shuffle = true
        for (var i = 0; i < 10; ++i) {
            var before = deck.index
            deck.step(1, true)
            verify(deck.index !== before)
            verify(deck.index >= 0 && deck.index < deck.tracks.length)
        }
    }

    function test_sleepAfterTrack() {
        deck.setQueue(songs, 1, "Альбом", false)
        deck.repeat = 2
        deck.sleep(15)
        compare(deck.sleepMinutes, 15)
        deck.sleep(-1)
        deck.step(1, true)
        compare(deck.sleepMinutes, 0)
        compare(deck.index, 1)
        compare(requests.length, 0)
    }

    function test_cancelledLookup() {
        deck.setQueue(songs, 0, "Альбом", true)
        verify(deck.resolving)
        deck.toggle()
        verify(!deck.resolving)
        requests[0].reply({})
        compare(problems.count, 0)
        compare(deck.error, "")
    }

    function test_lateReplyAfterSkip() {
        deck.setQueue(songs, 0, "Альбом", true)
        deck.select(2)
        compare(requests.length, 2)
        requests[0].reply(null)
        verify(deck.resolving)
        compare(problems.count, 0)
        requests[1].reply({})
        verify(!deck.resolving)
        compare(problems.count, 1)
        verify(deck.error.length > 0)
        compare(problems.signalArguments[0][0], deck.error)
        deck.toggle()
        compare(requests[2].id, "3")
        compare(deck.error, "")
        verify(deck.resolving)
    }

    SignalSpy { id: more; target: deck; signalName: "moreRequested" }
    SignalSpy { id: feedback; target: deck; signalName: "waveEvent" }
    function test_continuationBelongsToQueue() {
        var cursor = {page:1}
        deck.setQueue(songs, 0, "Плейлист", false, "collection", cursor)
        more.clear()
        deck.checkTail()
        deck.checkTail()
        compare(more.count, 1)
        deck.extend(more.signalArguments[0][0], [{id:"4"}], true)
        compare(deck.tracks.length, 4)
        compare(cursor.page, 2)
        deck.setQueue(songs, 0, "Чарт", false)
        deck.extend(cursor, [{id:"5"}], false)
        compare(deck.tracks.length, 3)
    }
    function test_noRequestDuringLogout() {
        deck.accountBlocked = true
        deck.setQueue(songs, 1, "Треки", true)
        compare(requests.length, 0)
        compare(problems.count, 1)
    }
    function test_waveSecondsIgnoreSeekAndReportOnce() {
        deck.setQueue(songs, 0, "Моя волна", false, "wave")
        feedback.clear()
        deck.reporting = true
        deck.previousPosition = 0
        deck.heard = 0
        deck.accountPosition(750)
        deck.accountPosition(32000)
        deck.accountPosition(32250)
        deck.step(1, true)
        compare(feedback.count, 1)
        compare(Array.prototype.join.call(feedback.signalArguments[0], ","), "finish,1,1")
        deck.reporting = true
        deck.step(1, false)
        compare(feedback.count, 2)
        compare(feedback.signalArguments[1][0], "skip")
    }
}
