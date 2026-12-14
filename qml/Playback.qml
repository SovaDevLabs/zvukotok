import QtQuick 2.15
import QtMultimedia 5.15

Item {
    id: deck
    visible: false
    property var tracks: []
    property int index: -1
    property string origin: ""
    property string sourceKind: ""
    property bool accountBlocked: false
    property var tail: null
    signal moreRequested(var cursor)
    function extend(cursor, items, more) {
        if (cursor !== tail) return
        if (items.length) tracks = tracks.concat(items)
        cursor.busy = false
        ++cursor.page
        if (!more || !items.length) tail = null
    }
    function checkTail() {
        if (tail && !tail.busy && tracks.length - index <= 5) {
            tail.busy = true
            moreRequested(tail)
        }
    }
    property bool reporting: false
    property int heard: 0
    property int previousPosition: 0
    signal waveEvent(string eventType, string trackId, real seconds)
    function waveEnd(finished) {
        if (!reporting) return
        reporting = false
        if (current) waveEvent(finished ? "finish" : "skip", current.id, heard / 1000)
    }
    function accountPosition(ms) {
        if (reporting) {
            var elapsed = ms - previousPosition
            if (elapsed > 0 && elapsed < 1800) heard += elapsed
        }
        previousPosition = ms
    }
    readonly property var current: tracks[index] || null
    readonly property bool playing: audio.playbackState === Audio.PlayingState
    property bool loaded: false
    readonly property int position: loaded ? audio.position : 0
    property int duration: 0
    readonly property real progress: duration > 0 ? Math.min(1, position / duration) : 0
    property bool waitingForBuffer: false
    property bool preview: false
    property bool resolving: false
    property bool shuffle: false
    property int repeat: 0
    property int generation: 0
    property int sleepMinutes: 0
    property string error: ""
    signal started(var track)
    signal problem(string description)

    function setQueue(items, at, title, autoplay, kind, cursor) {
        if (!items.length || !items[at]) return
        reset()
        tracks = items.slice()
        index = at
        origin = title
        sourceKind = kind || ""
        tail = cursor || null
        if (autoplay) start()
    }
    function append(track, next) {
        var copy = tracks.slice()
        copy.splice(next ? index + 1 : copy.length, 0, track)
        tracks = copy
        if (index < 0) index = 0
    }
    function reset() {
        waveEnd(false)
        ++generation
        waitingForBuffer = false
        resolving = false
        loaded = false
        duration = 0
        audio.stop()
        preview = false
        error = ""
    }
    function fail(message) {
        waitingForBuffer = false
        resolving = false
        error = message
        problem(message)
    }
    function start() {
        if (!current) return
        if (accountBlocked && !current.localUrl) { problem("Завершается выход из аккаунта"); return }
        if (loaded && !error) {
            audio.play()
            return
        }
        error = ""
        resolving = true
        if (current.localUrl) {
            load({source: current.localUrl, preview: false})
            return
        }
        if (backend.item && backend.item.ready) resolve()
        else backend.active = true
    }
    function resolve() {
        if (!resolving || !current) return
        var token = ++generation
        backend.item.lookup(current.id, function(info) {
            if (token === generation) load(info)
        })
    }
    function load(info) {
        if (!info || !info.source) {
            fail("Яндекс Музыка не предоставила аудио для этого трека.")
            return
        }
        preview = info.preview
        loaded = true
        if (audio.source.toString() === info.source) {
            resolving = false
            audio.seek(0)
            audio.play()
        } else {
            waitingForBuffer = true
            audio.source = info.source
        }
    }
    function playBuffered() {
        if (!waitingForBuffer) return
        waitingForBuffer = false
        resolving = false
        audio.play()
    }
    function pause() {
        waitingForBuffer = false
        if (resolving) {
            ++generation
            resolving = false
        }
        if (loaded) audio.pause()
    }
    function toggle() {
        if (playing || resolving) pause()
        else start()
    }
    function seek(fraction) {
        if (duration > 0 && audio.seekable)
            audio.seek(Math.round(Math.min(1, Math.max(0, fraction)) * duration))
    }
    function select(at) {
        if (!tracks[at]) return
        reset()
        index = at
        start()
    }
    function step(delta, automatic) {
        if (!current) return
        if (automatic) waveEnd(true)
        if (automatic && sleepMinutes === -1) {
            sleepMinutes = 0
            reset()
            return
        }
        if (automatic && repeat === 2) { select(index); return }
        var n = tracks.length
        if (shuffle && n > 1 && delta > 0)
            delta = 1 + Math.floor(Math.random() * (n - 1))
        if (automatic && !repeat && !shuffle && index + delta >= n) {
            reset()
            return
        }
        select((index + n + delta) % n)
    }
    function sleep(minutes) {
        timer.stop()
        sleepMinutes = minutes
        if (minutes > 0) timer.restart()
    }
    Timer {
        id: timer
        interval: Math.max(1, deck.sleepMinutes) * 60000
        onTriggered: { deck.pause(); deck.sleepMinutes = 0 }
    }
    Loader {
        id: backend
        active: false
        asynchronous: true
        source: "Resolver.qml"
        onStatusChanged: if (status === Loader.Error) {
            active = false
            if (deck.resolving) deck.fail("Не удалось загрузить аудиомодуль.")
        }
        onLoaded: if (item.ready) deck.resolve()
    }
    Connections {
        target: backend.item
        function onReadyChanged() { if (backend.item.ready) deck.resolve() }
        function onFailed() {
            backend.active = false
            if (deck.resolving) deck.fail("Не удалось получить аудио.")
        }
    }
    // Media Hub initially pauses a new URL while it fills the network buffer.
    // Backends that do not report buffer progress still need a play request.
    Timer {
        running: deck.waitingForBuffer
        interval: 2200
        onTriggered: deck.playBuffered()
    }
    Audio {
        id: audio
        autoPlay: false
        notifyInterval: 250
        onBufferProgressChanged: if (bufferProgress >= 1) deck.playBuffered()
        onDurationChanged: if (deck.loaded && duration > 0) deck.duration = duration
        onPositionChanged: if (deck.reporting) deck.accountPosition(position)
        onPlaying: {
            if (!deck.loaded) return
            if (deck.sourceKind === "wave" && deck.current && !deck.reporting) {
                deck.heard = 0
                deck.previousPosition = Math.max(0, position)
                deck.reporting = true
                deck.waveEvent("start", deck.current.id, 0)
            }
            if (duration > 0) deck.duration = duration
            if (deck.current) deck.started(deck.current)
            deck.checkTail()
            prepareNext.restart()
        }
        onStatusChanged: {
            if (status === Audio.EndOfMedia && deck.loaded && deck.current) advance.restart()
        }
        onError: if (error !== Audio.NoError && deck.loaded)
                     deck.fail("Ошибка воспроизведения. Попробуйте ещё раз.")
    }
    Timer {
        id: advance
        interval: 1
        onTriggered: if (audio.status === Audio.EndOfMedia) deck.step(1, true)
    }
    Timer {
        id: prepareNext
        interval: 3000
        onTriggered: {
            var next = deck.tracks[deck.index + 1]
            if (!deck.playing || deck.shuffle || deck.repeat === 2 || !next || next.localUrl) return
            if (backend.item && backend.item.ready) backend.item.lookup(next.id, function() {})
        }
    }
}
