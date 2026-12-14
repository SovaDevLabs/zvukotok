import QtQuick 2.15
import QtTest 1.2
import Qt.labs.settings 1.1
import "../../qml" as App

TestCase {
    id: suite
    name: "Library"
    property var library
    property var identifiers
    Component { id: libraryFactory; App.Library {} }
    Component { id: settingsFactory; Settings { category: "library" } }

    function initTestCase() {
        identifiers = [Qt.application.organization, Qt.application.domain, Qt.application.name]
        Qt.application.organization = "zvukotok-tests"
        Qt.application.domain = "zvukotok.test"
        Qt.application.name = "library-tests"
    }

    function cleanupTestCase() {
        Qt.application.organization = identifiers[0]
        Qt.application.domain = identifiers[1]
        Qt.application.name = identifiers[2]
    }

    function init() {
        var storage = createTemporaryObject(settingsFactory, suite)
        var fields = ["favourites", "recent", "playlists", "searches"]
        fields.forEach(function(key) {
            storage.setValue(key, "[]")
        })
        storage.sync()
        library = createTemporaryObject(libraryFactory, suite)
        verify(library !== null)
    }

    function track(i) {
        return {id: String(i), title: "Трек " + i, subtitle: "Артист"}
    }

    function ids(tracks) {
        return tracks.map(function(item) { return item.id }).join(",")
    }

    function test_damagedData() {
        compare(library.read("not JSON").length, 0)
        compare(library.read("null").length, 0)
        compare(library.read('{"id":"7"}').length, 0)
        compare(library.read('[{"id":"7"}]')[0].id, "7")
    }

    function test_likesById() {
        library.toggle(null)
        verify(!library.has(null))
        library.toggle(track(1))
        library.toggle(track(2))
        verify(library.has({id: "1"}))
        compare(ids(library.likes), "2,1")
        library.toggle({id: "1", title: "Другое название"})
        verify(!library.has(track(1)))
        compare(ids(library.likes), "2")
    }

    function test_recentTracks() {
        for (var i = 0; i <= 100; ++i)
            library.remember(track(i))
        compare(library.history.length, 100)
        compare(library.history[99].id, "1")
        library.remember(track(1))
        compare(library.history.length, 100)
        compare(library.history[0].id, "1")
        compare(library.history[1].id, "100")
        compare(library.history[99].id, "2")
    }

    function test_queryHistory() {
        for (var i = 0; i <= 12; ++i)
            library.search("Поиск " + i)
        compare(library.queries.length, 12)
        compare(library.queries[11], "Поиск 1")
        library.search("Поиск 1")
        compare(library.queries[0], "Поиск 1")
        compare(library.queries[1], "Поиск 12")
        compare(library.queries[11], "Поиск 2")
        library.clearSearches()
        compare(library.queries.length, 0)
    }

    function test_playlistEditing() {
        library.create("  ", track(1))
        compare(library.lists.length, 0)
        library.create("  По дороге  ", track(1))
        var key = library.lists[0].id
        compare(library.lists[0].title, "По дороге")
        compare(ids(library.songs(key)), "1")
        library.change(key, track(2), false)
        library.change(key, track(2), false)
        library.change("unknown", track(3), false)
        compare(ids(library.songs(key)), "1,2")
        compare(library.songs("unknown").length, 0)
        library.change(key, track(1), true)
        compare(ids(library.songs(key)), "2")
    }

    function test_persistence() {
        library.toggle(track(1))
        library.remember(track(2))
        library.create("Избранное", track(3))
        library.search("Дождь")
        library.destroy()
        wait(0)
        var restored = createTemporaryObject(libraryFactory, suite)
        compare(ids(restored.likes), "1")
        compare(ids(restored.history), "2")
        compare(restored.lists[0].title, "Избранное")
        compare(ids(restored.lists[0].items), "3")
        compare(restored.queries[0], "Дождь")
    }
}
