import QtQuick 2.15
import Qt.labs.settings 1.1

Item {
    id: library
    visible: false
    property var likes: read(saved.favourites)
    property var history: read(saved.recent)
    property var lists: read(saved.playlists)
    property var queries: read(saved.searches)

    Settings {
        id: saved
        category: "library"
        property string favourites: "[]"
        property string recent: "[]"
        property string playlists: "[]"
        property string searches: "[]"
    }
    function read(data) {
        try {
            var list = JSON.parse(data)
            if (Array.isArray(list)) return list
        } catch (e) {}
        return []
    }
    function has(track) {
        return !!track && likes.some(function(x) { return x.id === track.id })
    }
    function without(items, track) {
        return items.filter(function(x) { return x.id !== track.id })
    }
    function toggle(track) {
        if (!track) return
        var copy = without(likes, track)
        if (copy.length === likes.length) copy.unshift(track)
        saved.favourites = JSON.stringify(copy)
    }
    function remember(track) {
        var copy = without(history, track)
        copy.unshift(track)
        saved.recent = JSON.stringify(copy.slice(0, 100))
    }
    function search(text) {
        var list = queries.filter(function(x) { return x !== text })
        list.unshift(text)
        saved.searches = JSON.stringify(list.slice(0, 12))
    }
    function clearSearches() { saved.searches = "[]" }
    function create(title, track) {
        if (!title.trim()) return
        var copy = lists.slice()
        var stamp = Date.now()
        while (copy.some(function(x) { return x.id === String(stamp) })) ++stamp
        copy.unshift({title: title.trim(), items: track ? [track] : [], id: String(stamp)})
        saved.playlists = JSON.stringify(copy)
    }
    function change(id, track, remove) {
        var copy = lists.slice()
        for (var i = 0; i < copy.length; ++i) {
            if (copy[i].id !== id) continue
            var songs = without(copy[i].items, track)
            if (!remove) songs.push(track)
            copy[i] = {id: id, title: copy[i].title, items: songs}
        }
        saved.playlists = JSON.stringify(copy)
    }
    function songs(id) {
        for (var i = 0; i < lists.length; ++i)
            if (lists[i].id === id) return lists[i].items
        return []
    }
}
